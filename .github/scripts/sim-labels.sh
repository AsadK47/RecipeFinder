#!/usr/bin/env bash
# Usage: launchctl list | sim-labels.sh NAME...
# Prints the launchd label of each service NAME (the label's last dot-separated parts equal NAME, any prefix, e.g.
# maild → com.apple.email.maild). Labels differ by prefix across iOS versions, so boot-simulator.sh looks them up in
# the simulator's own list instead of guessing com.apple.NAME. Names with no label are listed on stderr.
set -eo pipefail
labels=$(awk 'NR > 1 && $3 !~ /:/ { print $3 }')
missing=()
for name in "$@"; do
  hit=$(printf '%s\n' "$labels" | awk -v n="$name" '$0 == n || substr($0, length($0) - length(n)) == "." n')
  if [ -n "$hit" ]; then printf '%s\n' "$hit"; else missing+=("$name"); fi
done
[ ${#missing[@]} -eq 0 ] || echo "No launchd label for: ${missing[*]}" >&2
exit 0
