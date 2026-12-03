#!/bin/bash
# Installs the tools into .tools/ of this repo and checks them by rendering an example.
# Usage: install.sh [--skill DIR]
#   --skill  also links this repo as a skill into DIR, e.g. ~/.claude/skills
# Needs curl, tar with xz, and python3 >= 3.6; inkscape is optional (better PNGs).
set -euo pipefail
home=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
version=0.15.1
arch=$(uname -m)-unknown-linux-musl
case $(uname -s) in
  Linux) ;;
  Darwin) arch=$(uname -m | sed 's/arm64/aarch64/')-apple-darwin ;;
  *) echo "unsupported OS; set RTLFIG_TYPST to a typst $version binary" >&2; exit 1 ;;
esac

if [[ ! -x $home/.tools/typst/typst ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/typst.tar.xz" \
    "https://github.com/typst/typst/releases/download/v$version/typst-$arch.tar.xz"
  tar -xJf "$tmp/typst.tar.xz" -C "$tmp"
  mkdir -p "$home/.tools/typst"
  mv "$tmp/typst-$arch/typst" "$home/.tools/typst/typst"
fi
"$home/.tools/typst/typst" --version

# The first render downloads CeTZ into .tools/cache
DPI=50 "$home/bin/rtlfig" --out "$home/.tools/check" "$home/examples/pipeline/pipeline.typ"
rm -f "$home/.tools/check".*
command -v inkscape > /dev/null || echo "no inkscape: PNGs come from typst, not from the SVG"

if [[ ${1:-} == --skill ]]; then
  mkdir -p "$2"
  ln -sfn "$home" "$2/rtl-figures"
  echo "skill linked as $2/rtl-figures"
fi
echo "installed; render with $home/bin/rtlfig fig.typ"
