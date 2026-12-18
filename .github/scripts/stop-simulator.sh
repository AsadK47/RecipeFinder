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
pkill -9 -x xcodebuild || true
[ -n "${SIM:-}" ] && { pkill -9 -f "$SIM" || true; }   # app and test runner live under Devices/<UDID>/
pkill -9 -f 'RuntimeRoot/' || true                     # simulator runtime daemons
pkill -9 -f launchd_sim || true
sleep 5
echo "::notice title=stop simulator::after 5 s: $(top4)"
exit 0
