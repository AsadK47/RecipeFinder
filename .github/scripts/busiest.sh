#!/usr/bin/env bash
# Usage: busiest.sh [--line] COUNT
# Prints a header and the COUNT busiest host processes; --line puts them on one line (name=CPU%) for an annotation.
# Basenames only: simulator paths are ~190 chars and the log cut them before the name (50140367523). "sim:" marks the
# simulator's own: cloudd, dasd and securityd run on the host too. Used by within.sh, boot-simulator.sh and
# stop-simulator.sh. Plain bash 3.2 and BSD sed (macOS).
set -u
line=false
if [ "$1" = --line ]; then line=true; shift; fi
table() {
  { if [ "$(uname)" = Darwin ]; then ps -Ao pcpu,rss,comm -r; else ps -Ao pcpu,rss,comm --sort=-pcpu; fi; } 2>/dev/null \
    | head -"$(( $1 + 1 ))" | sed -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/RuntimeRoot/.*/#\1 sim:#' \
      -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/CoreSimulator/Devices/.*/#\1 sim:#' \
      -e 's#^\( *[0-9.%A-Z]* *[0-9A-Z]*\) .*/#\1 #'
}
if [ "$line" = true ]; then
  table "$1" | awk 'NR > 1 {print $3"="$1"%"}' | tr '\n' ' '
else
  table "$1"
fi
