#!/bin/bash
# Renders every example, and the interface in the dark theme; fails on any lint finding.
set -uo pipefail
home=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
fail=0
for fig in "$home"/examples/*/*.typ; do
  echo "== ${fig#$home/}"
  "$home/bin/rtlfig" "$fig" || fail=1
done
echo "== dark theme"
"$home/bin/rtlfig" --theme "$home/examples/dark-theme/theme.toml" \
  --out "$home/examples/dark-theme/interface" \
  "$home/examples/alink-interface/interface.typ" || fail=1
exit $fail
