#!/usr/bin/env bash
# Usage: clean-status-bar.sh  (needs SIM; TRY_LIMIT / TRY_PAUSE seconds override the 180 / 10 per try)
# Sets the simulator's status bar for screenshots: 9:41, full battery, full signal. It takes 2 s on a settled host, but
# a host still at load 220-448 after its boot left the call unanswered past a 2-min cap in 6 runs (2026-12-25 and 26,
# e.g. 51909763148), while 51885164286 got its answer in 45 s at load 273. So a try is cut at TRY_LIMIT and made
# again; within.sh names the busiest processes each minute. Fails if no try works: App Store frames need this clock.
set -u
TRIES=3
for try in $(seq "$TRIES"); do
  .github/scripts/within.sh "${TRY_LIMIT:-180}" "Status bar, try $try of $TRIES" -- \
    xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 \
      --cellularMode active --cellularBars 4 --wifiBars 3 && exit 0
  [ "$try" -lt "$TRIES" ] && sleep "${TRY_PAUSE:-10}"
done
echo "::error::Status bar not set after $TRIES tries"
exit 1
