#!/system/bin/sh
# ZERO OS - Phase 1 launch & app-switch benchmark (runs ON the phone)   v0.4
#
# MODES
#   sh zero_bench.sh --check     Only detects state and the test set; opens nothing.
#   sh zero_bench.sh [runs]      Runs the benchmark (default 5 runs per app).
#
# FAIL-CLOSED: before EVERY launch it must positively confirm all three:
#   1. screen awake    (dumpsys power: mWakefulness=Awake)
#   2. unlocked        (a "KeyguardShowing=false" field must be found, and no source
#                       may report keyguard showing or deviceLocked=1)
#   3. no SIM call     (dumpsys telephony.registry: every mCallState must be 0, and at
#                       least one must be readable)
#   If any check is negative OR cannot be read, it prints "ABORT: <reason>" and stops.
#   Limitation: internet calls (WhatsApp/Telegram voice) are not visible to these
#   checks. Don't start the benchmark during one. The benchmark never touches those
#   apps, so it can't end such a call.
#
# WHAT IT CHANGES (runtime state only, nothing persistent):
#   * Opens test apps and presses HOME between launches.
#   * Before each "process restart" launch it ends that app's background process with
#     "am kill". Unlike force-stop, the app is not put in the stopped state; alarms,
#     jobs and notifications stay intact.
# TEST APPS must pass ALL of: resolved from a system intent category; installed as a
#   SYSTEM package (pm list packages -s); not protected (launcher/home, System UI,
#   phone, shell, android); not on the deny list.
# NEVER: force-stop, clear data, change settings, wake the screen, or open personal or
#   communication apps.
#
# LAUNCH TYPES REPORTED
#   RESTART  The app's process was ended with am kill, then launched. The app starts
#            from scratch, but its code and resources are usually still in the RAM file
#            cache, so this is NOT a true cold start. True cold starts (empty cache)
#            need a reboot or root; we record "first launch after boot" separately later.
#   RESUME   Process still alive; Android reports WARM or HOT.
#   state=   Android's own LaunchState, printed as reported.

MODE=run
if [ "$1" = "--check" ]; then MODE=check; shift; fi
RUNS=${1:-5}
case "$RUNS" in ''|*[!0-9]*) RUNS=5;; esac
[ "$RUNS" -gt 10 ] && RUNS=10

DENY='whatsapp|telegram|dialer|telecom|incall|messag|mms|sms|clock|alarm|browser|chrome|mail|bank|wallet|pay'

resolve() { cmd package resolve-activity --brief "$@" 2>/dev/null | tail -n 1; }

SYSPKGS=$(pm list packages -s 2>/dev/null)
HOME_PKG=$(resolve -a android.intent.action.MAIN -c android.intent.category.HOME | cut -d/ -f1)
PROTECTED="android com.android.systemui com.android.phone com.android.shell com.android.settings.intelligence $HOME_PKG"
HAVE_PIDOF=0; command -v pidof >/dev/null 2>&1 && HAVE_PIDOF=1

# ---------------- state checks (each returns 0 only on positive confirmation) ----------------
REASON=""
check_awake() {
  w=$(dumpsys power 2>/dev/null | grep -oE 'mWakefulness=[A-Za-z]+' | head -n 1)
  EV_AWAKE="${w:-unreadable}"
  [ "$w" = "mWakefulness=Awake" ] && return 0
  REASON="screen not confirmed awake ($EV_AWAKE)"; return 1
}
check_unlocked() {
  kg=$( { dumpsys window 2>/dev/null; dumpsys activity activities 2>/dev/null; } \
        | grep -oE '[A-Za-z]*[Kk]eyguardShowing=(true|false)' | sort -u | tr '\n' ' ')
  tl=$(dumpsys trust 2>/dev/null | grep -oE 'deviceLocked=[01]' | sort -u | tr '\n' ' ')
  EV_LOCK="keyguard:[${kg:-none}] trust:[${tl:-none}]"
  case "$kg $tl" in *=true*|*deviceLocked=1*) REASON="phone is locked ($EV_LOCK)"; return 1;; esac
  case "$kg" in *=false*) return 0;; esac
  REASON="lock state could not be confirmed ($EV_LOCK)"; return 1
}
check_no_call() {
  cs=$(dumpsys telephony.registry 2>/dev/null | grep -oE 'mCallState=[0-9]+' | tr '\n' ' ')
  EV_CALL="telephony:[${cs:-unreadable}]"
  [ -z "$cs" ] && { REASON="call state unreadable ($EV_CALL)"; return 1; }
  for s in $cs; do [ "$s" = "mCallState=0" ] || { REASON="SIM call active or ringing ($EV_CALL)"; return 1; }; done
  return 0
}
guard() {
  check_awake && check_unlocked && check_no_call && return 0
  echo "ABORT: $REASON"
  exit 3
}

# ---------------- test set ----------------
COMPONENTS=""
add() {
  label=$1; shift
  C=$(resolve "$@")
  case "$C" in */*) ;; *) echo "SKIP $label: no single handler (${C:-none})"; return;; esac
  P=${C%%/*}
  case " $PROTECTED " in *" $P "*) echo "SKIP $label: $P is protected"; return;; esac
  echo "$SYSPKGS" | grep -qx "package:$P" || { echo "SKIP $label: $P is NOT a system package"; return; }
  echo "$C" | grep -qiE "$DENY" && { echo "SKIP $label: $C matches deny list"; return; }
  case " $COMPONENTS " in *" $C "*) echo "SKIP $label: duplicate"; return;; esac
  COMPONENTS="$COMPONENTS $C"
  echo "OK   $label: $C (system package)"
}

echo "=== ZERO bench v0.4  mode=$MODE  $(date)"
echo "build: $(getprop ro.build.display.id)"
echo "uptime_s: $(cut -d' ' -f1 /proc/uptime)"
echo "home app (protected): ${HOME_PKG:-unknown}"
[ -n "$SYSPKGS" ] || { echo "ABORT: cannot read the system package list"; exit 5; }
add Settings   -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.android.settings
add Calculator -a android.intent.action.MAIN -c android.intent.category.APP_CALCULATOR
add Contacts   -a android.intent.action.MAIN -c android.intent.category.APP_CONTACTS
add Files      -a android.intent.action.MAIN -c android.intent.category.APP_FILES
add Camera     -a android.media.action.STILL_IMAGE_CAMERA
echo "test set:${COMPONENTS:- (empty)}"
echo "process check (pidof): $([ $HAVE_PIDOF = 1 ] && echo available || echo NOT available - restarts unverified)"

if [ "$MODE" = check ]; then
  F=0
  check_awake    && echo "CHECK awake:    PASS  $EV_AWAKE" || { echo "CHECK awake:    FAIL  $REASON"; F=1; }
  check_unlocked && echo "CHECK unlocked: PASS  $EV_LOCK"  || { echo "CHECK unlocked: FAIL  $REASON"; F=1; }
  check_no_call  && echo "CHECK no call:  PASS  $EV_CALL"  || { echo "CHECK no call:  FAIL  $REASON"; F=1; }
  [ -n "$COMPONENTS" ] || { echo "CHECK test set: FAIL  no eligible system apps"; F=1; }
  [ $F = 0 ] && echo "PRECHECK: PASS" || echo "PRECHECK: FAIL"
  exit $F
fi

[ -n "$COMPONENTS" ] || { echo "ABORT: no eligible system test apps"; exit 5; }

launch() {
  out=$(am start -W -n "$1" 2>&1)
  st=$(echo "$out" | sed -n 's/^LaunchState: //p' | head -n 1)
  tt=$(echo "$out" | sed -n 's/^TotalTime: //p' | head -n 1)
  wt=$(echo "$out" | sed -n 's/^WaitTime: //p' | head -n 1)
  echo "state=${st:-UNREPORTED} total_ms=${tt:-NA} wait_ms=${wt:-NA}"
  echo "$out" | grep -qE '^Error|Exception' && echo "  WARN am start: $(echo "$out" | grep -E '^Error|Exception' | head -n 1)"
}
snapshot() {
  echo "--- snapshot: $1 ($(date '+%H:%M:%S'))"
  grep -E '^(MemTotal|MemFree|MemAvailable|Cached|SwapTotal|SwapFree):' /proc/meminfo
  for r in memory io cpu; do
    if [ -r /proc/pressure/$r ]; then echo "psi $r: $(head -n 1 /proc/pressure/$r)"; else echo "psi $r: UNAVAILABLE (kernel interface missing)"; fi
  done
  echo "loadavg: $(cat /proc/loadavg)"
}

guard
input keyevent KEYCODE_HOME; sleep 3
snapshot "start"

for C in $COMPONENTS; do
  P=${C%%/*}
  echo "=== RESTART launches: $C  (process ended with am kill; file cache may be warm - not a true cold start)"
  i=1
  while [ $i -le $RUNS ]; do
    guard
    input keyevent KEYCODE_HOME; sleep 3
    am kill "$P"; sleep 2
    if [ $HAVE_PIDOF = 1 ]; then
      if pidof "$P" >/dev/null 2>&1; then pre="restart_failed_process_alive"; else pre="process_ended"; fi
    else pre="unverified"; fi
    guard
    echo "RESTART pkg=$P run=$i pre=$pre $(launch "$C")"
    sleep 4
    i=$((i+1))
  done
  input keyevent KEYCODE_HOME; sleep 2

  echo "=== RESUME launches: $C  (process alive)"
  i=1
  while [ $i -le $RUNS ]; do
    guard
    echo "RESUME pkg=$P run=$i $(launch "$C")"
    sleep 3; input keyevent KEYCODE_HOME; sleep 2
    i=$((i+1))
  done
done
snapshot "after launch tests"

echo "=== SWITCH TEST  (state=COLD in a round = process had ended and the app reloaded)"
for C in $COMPONENTS; do guard; am start -W -n "$C" >/dev/null 2>&1; sleep 6; done
for ROUND in 1 2; do
  for C in $COMPONENTS; do
    guard
    echo "SWITCH round=$ROUND pkg=${C%%/*} $(launch "$C")"
    sleep 6
  done
done
input keyevent KEYCODE_HOME
snapshot "after switch test"

echo "=== EVENTS (process starts / kills, read-only)"
logcat -d -b events | grep -E 'am_proc_start|am_kill|killinfo|am_proc_died|am_anr' | tail -n 400
echo "=== END"
