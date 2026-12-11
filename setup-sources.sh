#!/bin/zsh
# Fetches larp and VIne at the upstream commits this project is based on and
# applies patches/<name>/*.patch on top, into repos/<name>.
# An existing checkout is never touched.
set -euo pipefail
source "${0:A:h}/env.sh"

# name  url  upstream commit  branch  tree after all patches  patch that ends the benchmark baseline
SOURCES=(
  "larp https://github.com/larpcity/larp.git eb85fe362f24b4c7379e20e68ad657e33910d0b6 macos-uma 7d5fe1ac43b10a693b56bbaab350d081ccdbb512 0001"
  "VIne https://github.com/EleshVaishnav/VIne.git 3f075833971e4d3c0691432fceb29cb2339d43c9 larp-enhanced-barriers df09d52da6609984cd846898bda8cfeb582ffc9a 0002"
)

mkdir -p "$LARP_MAC_ROOT/repos"
for entry in $SOURCES; do
  read -r name url base branch tree baseline <<< "$entry"
  dir="$LARP_MAC_ROOT/repos/$name"
  if [[ -e "$dir" ]]; then
    print "repos/$name exists, leaving it alone"
    continue
  fi
  print "==> $name: cloning $url at ${base:0:7}"
  git clone --quiet --no-checkout "$url" "$dir"
  git -C "$dir" checkout --quiet -b "$branch" "$base"
  for p in "$LARP_MAC_ROOT"/patches/$name/*.patch; do
    git -C "$dir" -c user.name=larp-mac -c user.email=larp-mac@localhost -c commit.gpgsign=false \
      am --quiet --keep-cr --whitespace=nowarn "$p"
    [[ "${p:t}" == $baseline-* ]] && git -C "$dir" tag bench-baseline
  done
  got="$(git -C "$dir" rev-parse 'HEAD^{tree}')"
  [[ "$got" == "$tree" ]] || { print -u2 "error: $name: patched tree is $got, expected $tree"; exit 1; }
  print "==> $name: patched, tree verified"
done
