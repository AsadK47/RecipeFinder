#!/usr/bin/env bash
# Usage: boot-simulator.sh  (needs SIM; HIT=true when the device came from the booted-simulator cache;
#   RESTART_FRESH=true restarts a device that did not, once its first boot is done, to strip the widgets it added;
#   BOOT_LIMIT / LAUNCHD_LIMIT / QUIET_LIMIT / BOOTSTATUS_LIMIT seconds override the 180 / 420 / 240 / 600 stage caps)
# Boots $SIM, boots out services the app never uses, and waits until it reports booted. Each stage is capped by
# within.sh so a stall fails as a named step. On success appends SIM_READY=true and SIM_CACHE_HIT to $GITHUB_ENV.
# Used by the prepare action (every test job) and build.yml's "Seed booted simulator" (main only).
set -eo pipefail
W=.github/scripts/within.sh
S=$(date +%s)
echo "SIM_CACHE_HIT=${HIT:-false}" >> "$GITHUB_ENV"

# Widgets, Health, News, Siri and push start at every boot and their logs keep diagnosticd busy; booting them out
# (the app uses none) leaves the simulator idle. bootout, not kill: killed services respawn on demand. Labels come from
# the simulator's own list (sim-labels.sh): main 50177552765 sat at load 390-460 for 11 min with jetpackassetd,
# promotedcontentd, maild and spotlightknowledged.updater at 20-81 % CPU each, none of them on the old guessed list.
# 50210946803 (2026-12-18, after that list): Test sat at load 200-375 for 10 min with locationd at 110-200 % (the app
# uses no location), geod, sharingd, identityservicesd, proactiveeventtrackerd, facetimemessagestored, corespeechd,
# sirittsd and findmylocated at 10-35 % each. With those out (50216784961): axassetsd 175-179 %, ScreenTimeSettingsAgent
# 45-54 %, xcodebuild never reached "Testing started" in 12 min. Job 155510717533 (f25df0ab, widgets already stripped):
# Test cut at 660 s with calaccessd (calendar access; the app uses no EventKit) at 287-291 %, load 244-324. Job
# 155541682953: bootstatus cut at 600 s, load 330-386, syncdefaultsd 113-135 %, homed 96 %, routined 50 % (no KV store,
# HomeKit or location in the app). Job 156008987885 (56ec5ad5, 2026-12-20): Test cut at 660 s, load 317, modelcatalogd
# 130-144 % (Apple Intelligence model catalogue). The app's import asks SystemLanguageModel for availability and falls
# back to manual review when unavailable; the UI shards' import tests run with it booted out.
# PosterBoard (wallpaper) starts 16 poster extensions at every boot. Without it the load at the end of "Host settle" was
# 9 to 24 in 6 boot-only jobs, against 77 to 324 with it (52034827633, 2026-12-27). It lowers the load; it does not save
# every host: UI shard 160920379783 still died in prepare. Counts: docs/DECISIONS.md "A boot without the wallpaper".
# Tried and dropped 2026-12-26: cloudd, managedassetsd, ind, financed and familycircled, busiest in 13 stalled jobs. With
# them out 6 of 14 jobs still died; the two that left a log were held by generativeexperiencesd, then by wallpaper extensions.
quiet() {
  local labels
  labels=$(xcrun simctl spawn "$SIM" launchctl list 2>/dev/null | .github/scripts/sim-labels.sh \
           chronod apsd healthd healthappd fitnessintelligenced fitcore fitnesscoachingd newsd suggestd \
           mediaanalysisd photoanalysisd siriactionsd siriinferenced siriknowledged assistantd triald \
           mobileassetd weatherd itunescloudd spotlightknowledged spotlightknowledged.updater corespotlightservice \
           searchd intelligenceplatformd knowledgeconstructiond biomed duetexpertd amsengagementd \
           jetpackassetd promotedcontentd maild rapportd \
           locationd geod sharingd identityservicesd proactiveeventtrackerd facetimemessagestored corespeechd \
           sirittsd findmylocated axassetsd ScreenTimeSettingsAgent calaccessd \
           syncdefaultsd homed routined modelcatalogd PosterBoard) || true
  echo "Quieting: $(echo $labels)"
  for L in $labels; do
    ( for D in user/foreground system; do
        xcrun simctl spawn "$SIM" launchctl disable "$D/$L"
        xcrun simctl spawn "$SIM" launchctl bootout "$D/$L"
      done ) >/dev/null 2>&1 &
  done
  wait
}
# One bootout never returned in UI shard 2 of 50567314245 (job 156031051308): "Quieting:" at 01:58:39, then silence to
# prepare's 22-min cap; the other 4 jobs quieted in 78-120 s. Cap it; a partly quieted device still boots and tests.
export -f quiet
quiet_capped() {
  $W "${QUIET_LIMIT:-240}" "Quiet services" -- bash -c quiet \
    || echo "::warning title=prepare::Quiet services cut at ${QUIET_LIMIT:-240}s; booting on with the rest quieted"
}

# The cached device's home screen and Today View carry widgets whose renderers peg the host (strip_sim_widgets.py).
export DEVICE_DIR="${SIM_DIR:-$HOME/Library/Developer/CoreSimulator/Devices/$SIM}"
boot() {
  python3 .github/scripts/strip_sim_widgets.py "$DEVICE_DIR" || true
  $W "${BOOT_LIMIT:-180}" "simctl boot" -- xcrun simctl boot "$SIM"
  $W "${LAUNCHD_LIMIT:-420}" "Simulator launchd" -- bash -c 'until xcrun simctl spawn "$SIM" launchctl list >/dev/null 2>&1; do sleep 2; done'
}
booted() { $W "${BOOTSTATUS_LIMIT:-600}" "Simulator bootstatus" -- bash -c 'xcrun simctl bootstatus "$SIM" -b >/dev/null'; }

boot
if [ "${HIT:-false}" != "true" ] && [ "${RESTART_FRESH:-false}" = "true" ]; then
  # A new device has no home screen to strip until its first boot writes one, widgets included: Screenshots
  # 51704202021 stripped 0, then WidgetRenderer_Default took 83-99 % at load 325-636 and `simctl status_bar` timed out.
  booted
  $W "${ICONS_LIMIT:-120}" "Home screen saved" -- bash -c 'until [ -s "$DEVICE_DIR/data/Library/SpringBoard/IconState.plist" ]; do sleep 2; done' \
    || echo "::warning title=prepare::No IconState.plist after the first boot; restarting without stripping widgets"
  $W "${SHUTDOWN_LIMIT:-300}" "simctl shutdown" -- xcrun simctl shutdown "$SIM"
  boot
  HIT=migrated   # the first boot's data migration is done, so it can be quieted while it boots, like a cached device
fi
if [ "${HIT:-false}" != "false" ]; then
  quiet_capped
  booted
else
  # Hypothesis (one sample so far): a first boot migrates data before it reports booted, and booting services out
  # mid-migration left bootstatus waiting past 600 s (job 154023602523, Xcode 27C47, the only uncached boot in 50
  # jobs). So a fresh device finishes booting first, then is quieted.
  booted
  quiet_capped
fi
# Tests start once the host settles: after a boot the load stayed 188-307 on 3 CPUs (50154896321) and xcodebuild took
# 3 min to start (50128039373). Waits up to SETTLE_LIMIT s for the 1-min load to drop under SETTLE_LOAD; never fails.
# A host still at SETTLE_BAD (13 stalled jobs of 2026-12-24 to 26 were at 230 to 441) names what holds the CPU, once, in an
# annotation, which outlives a lost log. Not under within.sh: its `ps` each minute took the stage from 305 to 829 s on
# the stalled UI shard 2 of 51984563567. One `ps` took 87 s there, so it gets BUSIEST_LIMIT (120) s, then the load alone.
# One notice keeps the load as it fell (seconds:load, every SETTLE_EVERY s): all 123 test jobs of 2026-12-24 to 26 waited the full 300 s,
# so SETTLE_LOAD is too low, and choosing another needs these curves beside the time the first test started.
settle=$(date +%s)
curve=
while :; do
  load=$(sysctl -n vm.loadavg 2>/dev/null | awk '{print int($2)}') || true
  waited=$(( $(date +%s) - settle ))
  curve="$curve $waited:${load:-unknown}"
  if [ -z "$load" ] || [ "$load" -lt "${SETTLE_LOAD:-8}" ] || [ "$waited" -ge "${SETTLE_LIMIT:-300}" ]; then
    echo "Host settle: ${waited}s, 1-min load ${load:-unknown}"
    echo "::notice title=Host settle::seconds:load$curve"
    if [ "${load:-0}" -ge "${SETTLE_BAD:-200}" ]; then
      top=$(mktemp)
      .github/scripts/busiest.sh --line 6 > "$top" 2>/dev/null &
      busiest=$!
      # By the clock, not by counting sleeps: at load 335 each `sleep 1` took 4 s and 120 of them 476 s (160803280786).
      deadline=$(( $(date +%s) + ${BUSIEST_LIMIT:-120} ))
      while kill -0 "$busiest" 2>/dev/null && [ "$(date +%s)" -lt "$deadline" ]; do sleep 1; done
      kill -9 "$busiest" 2>/dev/null || true
      echo "::warning title=Host settle::load $load after ${waited}s; busiest: $(cat "$top")"
    fi
    break
  fi
  sleep "${SETTLE_EVERY:-10}"
done
echo "SIM_READY=true" >> "$GITHUB_ENV"
echo "Simulator ready $(( $(date +%s) - S ))s after boot (cached device: ${HIT:-false})"
