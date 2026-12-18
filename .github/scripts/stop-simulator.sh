#!/usr/bin/env bash
# Stops xcodebuild and the simulator after a failed or cut test step, so the log upload and the post-job steps get
# the CPU back. Nightly 50213838324 (2026-12-18): UI shard 1 failed, then post-checkout took 2m46s and Complete job
# 12m41s (green shard 4: 2 s and 11 s); shard 3's post-checkout took 10 min. SIGKILL, not `simctl shutdown`: on a
# wedged host a polite shutdown can take minutes. SIM_STOPPED keeps main from caching the killed device.
# Plain bash 3.2 (macOS /bin/bash).
set -u
echo "SIM_STOPPED=true" >> "${GITHUB_ENV:-/dev/null}"
echo "Load before: $(sysctl -n vm.loadavg 2>/dev/null)"
pkill -9 -x xcodebuild || true
pkill -9 -f 'RuntimeRoot/' || true   # every process inside the simulator runtime
pkill -9 -f launchd_sim || true
sleep 5
echo "Load after: $(sysctl -n vm.loadavg 2>/dev/null)"
exit 0
