#!/system/bin/sh
# ZERO OS - Phase 1 baseline benchmark (runs ON the phone via adb shell).
#
# Does NOT change any setting. It does:
#   - launch apps, press HOME, and force-stop the test apps for cold-start runs
#     (force-stop closes the app like swiping it away; unsaved drafts in those apps can be lost)
#   - read /proc/meminfo, PSI and the event log
#
# Usage (from the PC):
#   adb push zero_bench.sh /data/local/tmp/
#   adb shell sh /data/local/tmp/zero_bench.sh [runs] > bench_result.txt
#
# Packages tested: those below that are installed. Missing ones are skipped.

RUNS=${1:-5}
APPS="com.android.settings com.whatsapp org.telegram.messenger com.android.chrome com.google.android.youtube com.android.contacts com.android.dialer com.google.android.dialer"

# The stock camera app: resolve whatever handles the still-image intent.
CAM=$(cmd package resolve-activity --brief -a android.media.action.STILL_IMAGE_CAMERA 2>/dev/null | tail -n 1 | cut -d/ -f1)
case "$CAM" in ""|*" "*) ;; *) APPS="$APPS $CAM";; esac

launcher_of() {
  cmd package resolve-activity --brief -a android.intent.action.MAIN \
      -c android.intent.category.LAUNCHER "$1" 2>/dev/null | tail -n 1
}

snapshot() {
  echo "--- snapshot: $1  ($(date '+%H:%M:%S'))"
  grep -E 'MemTotal|MemFree|MemAvailable|^Cached|SwapTotal|SwapFree' /proc/meminfo
  for r in memory io cpu; do echo "psi $r: $(head -n 1 /proc/pressure/$r 2>/dev/null)"; done
}

echo "=== ZERO bench  $(date)  runs=$RUNS"
echo "build: $(getprop ro.build.display.id)"
echo "uptime: $(cat /proc/uptime)"
snapshot "start"

TESTED=""
for P in $APPS; do
  pm path "$P" >/dev/null 2>&1 || continue
  C=$(launcher_of "$P")
  case "$C" in */*) ;; *) echo "skip $P (no launcher activity)"; continue;; esac
  TESTED="$TESTED $P"

  echo "=== COLD $P ($C)"
  i=1
  while [ $i -le $RUNS ]; do
    am start -W -S -n "$C" 2>&1 | grep -E 'TotalTime|WaitTime|LaunchState'
    sleep 4; input keyevent KEYCODE_HOME; sleep 3
    i=$((i+1))
  done

  echo "=== WARM/HOT $P"
  i=1
  while [ $i -le $RUNS ]; do
    am start -W -n "$C" 2>&1 | grep -E 'TotalTime|WaitTime|LaunchState'
    sleep 3; input keyevent KEYCODE_HOME; sleep 2
    i=$((i+1))
  done
done
snapshot "after launch tests"

# App-switch survival: open every tested app once, then cycle through them again.
# On the PC we count am_proc_start events after MARK2: each one = an app that had
# to reload because it had been killed in the meantime.
echo "=== SWITCH TEST apps:$TESTED"
echo "MARK1 $(date '+%m-%d %H:%M:%S.000')"
for P in $TESTED; do am start -W -n "$(launcher_of "$P")" >/dev/null 2>&1; sleep 6; done
input keyevent KEYCODE_HOME; sleep 2
echo "MARK2 $(date '+%m-%d %H:%M:%S.000')"
for ROUND in 1 2; do
  for P in $TESTED; do am start -W -n "$(launcher_of "$P")" 2>&1 | grep -E 'LaunchState|TotalTime' | sed "s|^|$P round$ROUND |"; sleep 6; done
done
input keyevent KEYCODE_HOME
echo "MARK3 $(date '+%m-%d %H:%M:%S.000')"
snapshot "after switch test"

echo "=== EVENTS (proc starts / kills since start of bench)"
logcat -d -b events | grep -E 'am_proc_start|am_kill|killinfo|am_proc_died|am_anr' | tail -n 400
echo "=== END"
