#!/system/bin/sh
# ZERO OS - Phase 1 launch & app-switch benchmark (runs ON the phone)   v0.3
#
# WHAT IT CHANGES (runtime state only, nothing persistent):
#   * Opens a small set of SYSTEM apps and presses HOME between launches.
#   * Before each cold launch it ends that app's process with "am kill",
#     which only works on apps in the background. Unlike force-stop, "am kill"
#     does not put the app in the stopped state, so its alarms, jobs and
#     notifications stay intact. Android does the same thing under memory pressure.
#   * Wakes the screen with KEYCODE_WAKEUP if it turned off.
# WHAT IT NEVER DOES: force-stop, clear data, change settings, or touch
#   personal/communication apps. WhatsApp, Telegram, dialer, SMS, clock/alarms,
#   browser and anything matching the deny list are excluded, even if an
#   intent resolves to them.
# It stops at once if a phone call is active, or if the screen is locked/off
# and cannot be woken.

RUNS=${1:-5}
case "$RUNS" in ''|*[!0-9]*) RUNS=5;; esac

DENY='whatsapp|telegram|dialer|telecom|incall|messag|mms|sms|clock|alarm|browser|chrome|mail|bank|wallet|pay'

resolve() { cmd package resolve-activity --brief "$@" 2>/dev/null | tail -n 1; }

in_call() { dumpsys telephony.registry 2>/dev/null | grep -qE 'mCallState=[12]'; }
awake()   { dumpsys power | grep -q 'mWakefulness=Awake'; }
locked()  { dumpsys window 2>/dev/null | grep -qE 'mDreamingLockscreen=true|isStatusBarKeyguard=true|mShowingLockscreen=true'; }

guard() {
  if in_call; then echo "ABORT: phone call active"; input keyevent KEYCODE_HOME; exit 2; fi
  awake || input keyevent KEYCODE_WAKEUP
  sleep 1
  if ! awake; then echo "ABORT: screen is off"; exit 3; fi
  if locked; then echo "ABORT: phone is locked - unlock it and keep the screen on"; exit 4; fi
}

snapshot() {
  echo "--- snapshot: $1 ($(date '+%H:%M:%S'))"
  grep -E '^(MemTotal|MemFree|MemAvailable|Cached|SwapTotal|SwapFree):' /proc/meminfo
  for r in memory io cpu; do echo "psi $r: $(head -n 1 /proc/pressure/$r 2>/dev/null)"; done
  echo "loadavg: $(cat /proc/loadavg)"
}

# Test set: system apps only, chosen by Android intent categories so it works with itel's app names.
COMPONENTS=""
add() {
  C=$(resolve "$@")
  case "$C" in ""|*" "*|android/*) return;; esac
  echo "$C" | grep -qiE "$DENY" && { echo "excluded (deny list): $C"; return; }
  case " $COMPONENTS " in *" $C "*) return;; esac
  COMPONENTS="$COMPONENTS $C"
}
add -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.android.settings
add -a android.intent.action.MAIN -c android.intent.category.APP_CALCULATOR
add -a android.intent.action.MAIN -c android.intent.category.APP_CONTACTS
add -a android.intent.action.MAIN -c android.intent.category.APP_FILES
add -a android.media.action.STILL_IMAGE_CAMERA

echo "=== ZERO bench v0.3  $(date)  runs=$RUNS"
echo "build: $(getprop ro.build.display.id)"
echo "uptime_s: $(cut -d' ' -f1 /proc/uptime)"
echo "test set:$COMPONENTS"
[ -n "$COMPONENTS" ] || { echo "ABORT: no test apps resolved"; exit 5; }
guard
input keyevent KEYCODE_HOME; sleep 3
snapshot "start"

for C in $COMPONENTS; do
  P=${C%%/*}
  echo "=== COLD $C"
  i=1
  while [ $i -le $RUNS ]; do
    guard
    input keyevent KEYCODE_HOME; sleep 3
    am kill "$P"; sleep 2
    am start -W -n "$C" 2>&1 | grep -E 'LaunchState|TotalTime|WaitTime'
    sleep 4
    i=$((i+1))
  done
  input keyevent KEYCODE_HOME; sleep 2

  echo "=== WARM/HOT $C"
  i=1
  while [ $i -le $RUNS ]; do
    guard
    am start -W -n "$C" 2>&1 | grep -E 'LaunchState|TotalTime|WaitTime'
    sleep 3; input keyevent KEYCODE_HOME; sleep 2
    i=$((i+1))
  done
done
snapshot "after launch tests"

# App-switch survival: open each app once, then cycle through all of them twice.
# "LaunchState: COLD" during a round = that app's process ended in the meantime and it reloaded.
echo "=== SWITCH TEST"
for C in $COMPONENTS; do guard; am start -W -n "$C" >/dev/null 2>&1; sleep 6; done
for ROUND in 1 2; do
  for C in $COMPONENTS; do
    guard
    am start -W -n "$C" 2>&1 | grep -E 'LaunchState|TotalTime' | sed "s|^|round$ROUND $C |"
    sleep 6
  done
done
input keyevent KEYCODE_HOME
snapshot "after switch test"

echo "=== EVENTS (process starts / kills during the bench window, read-only)"
logcat -d -b events | grep -E 'am_proc_start|am_kill|killinfo|am_proc_died|am_anr' | tail -n 400
echo "=== END"
