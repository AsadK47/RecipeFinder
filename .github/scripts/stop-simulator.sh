#!/usr/bin/env bash
# Runs after a failed or cut test step: names the busiest host processes, SIGKILLs xcodebuild and the simulator
# (runtime daemons, app under test, test runner), then names them again — a fix attempt and a probe in one.
# Nightly 50213838324 (2026-12-18): UI shard 1 was cut mid-test by its step cap, then "Keep logs" took 2m44s,
# post-checkout 2m46s and Complete job ran into the 48-min job cap; shard 2, which failed a test and finished
# normally, spent 17 s on the same steps. SIGKILL, not `simctl shutdown`: on a wedged host a polite shutdown can take
# minutes. SIM_STOPPED keeps main from caching the killed device. Plain bash 3.2 (macOS /bin/bash).
set -u
echo "SIM_STOPPED=true" >> "${GITHUB_ENV:-/dev/null}"
busiest() {
  { if [ "$(uname)" = Darwin ]; then ps -Ao pcpu,rss,comm -r; else ps -Ao pcpu,rss,comm --sort=-pcpu; fi; } 2>/dev/null \
    | head -"$1" | sed 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/#\1 #'
}
top4() { busiest 5 | tail -4 | awk '{print $3"="$1"%"}' | tr '\n' ' '; }
# Annotations survive a lost log (50204036148).
echo "::notice title=stop simulator::before: $(top4)"
# One `ps` listing + kill by pid: three `pkill -f` scans hung past the step's 1-min cap at load 335
# (50226344715 attempt 2). The kills run in the background and get at most 40 s.
(
  # Listed before awk starts, so the filter never matches (and kills) itself; this script's ancestors are spared
  # (a local run killed the shell that started it, whose command line held "RuntimeRoot/").
  list=$(ps -Ao pid=,ppid=,command= 2>/dev/null)
  printf '%s\n' "$list" | SIM_ID="${SIM:-none}" ME="$$" awk '
    { parent[$1] = $2; line[$1] = $0; cmd[$1] = $3 }
    END {
      for (p = ENVIRON["ME"]; p != "" && p != "0" && !(p in spare); p = parent[p]) spare[p] = 1
      for (p in line) if (!(p in spare) && (cmd[p] ~ /\/xcodebuild$/ || index(line[p], "RuntimeRoot/") \
        || index(line[p], "launchd_sim") || index(line[p], ENVIRON["SIM_ID"]))) print p
    }' \
    | xargs kill -9 2>/dev/null
) &
killer=$!
waited=0
while kill -0 "$killer" 2>/dev/null && [ "$waited" -lt 40 ]; do sleep 1; waited=$((waited + 1)); done
kill -9 "$killer" 2>/dev/null || true
sleep 5
echo "::notice title=stop simulator::after ${waited}+5 s: $(top4)"
exit 0
