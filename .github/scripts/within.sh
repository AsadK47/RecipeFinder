#!/usr/bin/env bash
# Usage: within.sh SECONDS LABEL -- COMMAND [ARGS...]
# Runs COMMAND and prints how long it took. If it is still running after SECONDS, stops it (and everything it
# started) and fails with exit 124 and a named ::error::. A job that hits its own timeout-minutes is killed with its
# log unsaved (Build & Test 49911258351: prepare ran 32 min, log 404), so each slow prepare stage gets a limit
# well inside the job's. Every WITHIN_LOAD_EVERY seconds (default 60) it prints the busiest host processes, so a
# stall names what held the CPU: on image 20261216 git config took 20 s and xcodebuild 3 min to start (50128039373).
# Plain bash 3.2 (macOS /bin/bash).
set -u
if [ $# -lt 4 ] || [ "$3" != "--" ]; then
  echo "usage: within.sh SECONDS LABEL -- COMMAND [ARGS...]" >&2
  exit 2
fi
limit=$1
label=$2
shift 3

set -m   # the command gets its own process group, so a pipeline's children stop with it
start=$(date +%s)
every=${WITHIN_LOAD_EVERY:-60}
next=$every
half=$(( (limit + 1) / 2 ))
warned=false
busiest() {
  # Basenames only: simulator paths are ~190 chars and the log cut them before the name (50140367523). "sim:" marks
  # the simulator's own: cloudd, dasd and securityd run on the host too.
  { if [ "$(uname)" = Darwin ]; then ps -Ao pcpu,rss,comm -r; else ps -Ao pcpu,rss,comm --sort=-pcpu; fi; } 2>/dev/null \
    | head -"$1" | sed -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/RuntimeRoot/.*/#\1 sim:#' \
      -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/CoreSimulator/Devices/.*/#\1 sim:#' \
      -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/#\1 #'
}
load() { sysctl -n vm.loadavg 2>/dev/null || cat /proc/loadavg 2>/dev/null; }
"$@" &
pid=$!
while kill -0 "$pid" 2>/dev/null; do
  if [ $(( $(date +%s) - start )) -ge "$limit" ]; then
    echo "::error::$label still running after ${limit}s — stopped so this log is kept"
    kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
    sleep 3
    kill -KILL -- "-$pid" 2>/dev/null || true
    exit 124
  fi
  elapsed=$(( $(date +%s) - start ))
  # One annotation at half the limit: a wedged job loses its log but keeps its annotations (50204036148).
  if [ "$warned" = false ] && [ "$elapsed" -ge "$half" ]; then
    warned=true
    echo "::warning title=$label slow::$label at ${elapsed}s of ${limit}s, load $(load | tr -d '{}'); busiest: $(busiest 5 | tail -4 | awk '{print $3"="$1"%"}' | tr '\n' ' ')"
  fi
  if [ "$elapsed" -ge "$next" ]; then
    echo "$label busiest processes at ${elapsed}s (load $(load)):"
    busiest 9
    # ReportCrashService and aslmanager were busy too: name what keeps crashing.
    ls -t "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | head -5 | sed 's/^/  crash report: /'
    next=$(( elapsed + every ))
  fi
  sleep 1
done
wait "$pid"
status=$?
echo "$label: $(( $(date +%s) - start ))s"
exit "$status"
