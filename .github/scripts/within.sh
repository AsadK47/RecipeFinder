#!/usr/bin/env bash
# Usage: within.sh SECONDS LABEL -- COMMAND [ARGS...]
# Runs COMMAND and prints how long it took. If it is still running after SECONDS, stops it (and everything it
# started) and fails with exit 124 and a named ::error::. A job that hits its own timeout-minutes is killed with its
# log unsaved (Build & Test 49911258351: prepare ran 32 min, log 404), so each slow prepare stage gets a limit
# well inside the job's. Plain bash 3.2 (macOS /bin/bash).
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
  sleep 1
done
wait "$pid"
status=$?
echo "$label: $(( $(date +%s) - start ))s"
exit "$status"
