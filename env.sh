#!/bin/zsh
# Source this file (zsh or bash). All toolchains, caches, temp files, and Wine
# artifacts live under LARP_MAC_ROOT, which defaults to this file's own folder.
if [ -z "${LARP_MAC_ROOT:-}" ]; then
  if [ -n "${ZSH_VERSION:-}" ]; then
    eval 'LARP_MAC_ROOT="${${(%):-%x}:A:h}"'
  else
    LARP_MAC_ROOT="$(cd "$(dirname "${BASH_SOURCE:-$0}")" && pwd)"
  fi
fi
export LARP_MAC_ROOT
export RUSTUP_HOME="$LARP_MAC_ROOT/toolchains/rustup"
export CARGO_HOME="$LARP_MAC_ROOT/toolchains/cargo"
export RUST_TOOLCHAIN_BIN="$RUSTUP_HOME/toolchains/1.98.1-aarch64-apple-darwin/bin"
export LLVM_MINGW_HOME="$LARP_MAC_ROOT/toolchains/llvm-mingw"
export HOMEBREW_CACHE="$LARP_MAC_ROOT/cache/homebrew"
export HOMEBREW_TEMP="$LARP_MAC_ROOT/tmp"
export TMPDIR="$LARP_MAC_ROOT/tmp"
export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache"
export WINEPREFIX="${WINEPREFIX:-$LARP_MAC_ROOT/runtime/wineprefix-larp}"

if [ -f "$LARP_MAC_ROOT/cache/ca-bundle.pem" ]; then
  export CARGO_HTTP_CAINFO="$LARP_MAC_ROOT/cache/ca-bundle.pem"
fi

BREW_PREFIX="$(brew --prefix 2>/dev/null || echo /opt/homebrew)"
export PATH="$RUST_TOOLCHAIN_BIN:$CARGO_HOME/bin:$LLVM_MINGW_HOME/bin:$BREW_PREFIX/opt/bison/bin:$BREW_PREFIX/opt/flex/bin:$BREW_PREFIX/bin:$PATH"
