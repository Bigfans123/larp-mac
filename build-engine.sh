#!/bin/zsh
# Cross-builds larp.exe and VIne's Metal layer, and puts the latter into
# runtime/metal-overlay. Run after setup-sources.sh and before build-wine.sh.
# Needs toolchains/ and an unpacked larp v1.2.3 release in runtime/larp (README.md).
# Do not run it while a title is running: it replaces files in use.
set -euo pipefail
source "${0:A:h}/env.sh"

die() { print -u2 "error: $*"; exit 1; }
LARP="$LARP_MAC_ROOT/repos/larp"
VINE="$LARP_MAC_ROOT/repos/VIne"
OVERLAY="$LARP_MAC_ROOT/runtime/metal-overlay"
RELEASE_SHADERS="$LARP_MAC_ROOT/runtime/larp/Larp/bin/shader-replace"
WIN=x86_64-pc-windows-gnullvm
MAC=x86_64-apple-darwin

[[ -d "$LARP" && -d "$VINE" ]] || die "run setup-sources.sh first"
[[ -x "$LLVM_MINGW_HOME/bin/x86_64-w64-mingw32-clang" ]] || die "llvm-mingw is missing from $LLVM_MINGW_HOME"
[[ -x "$RUST_TOOLCHAIN_BIN/cargo" ]] || die "Rust 1.98.1 is missing from $RUSTUP_HOME"

export CC_x86_64_pc_windows_gnullvm="$LARP_MAC_ROOT/toolchains/gnullvm-cc.sh"
export CXX_x86_64_pc_windows_gnullvm="$LARP_MAC_ROOT/toolchains/gnullvm-cxx.sh"
export AR_x86_64_pc_windows_gnullvm="$LLVM_MINGW_HOME/bin/x86_64-w64-mingw32-ar"
export CARGO_TARGET_X86_64_PC_WINDOWS_GNULLVM_LINKER="$CC_x86_64_pc_windows_gnullvm"

# larp's build compiles its replacement shaders with dxc, which macOS lacks.
# The patches do not change them, so the release's compiled copies serve; they
# must be newer than their sources, or the build asks for dxc.
if [[ ! -d "$LARP/target/shader-replace" ]]; then
  [[ -d "$RELEASE_SHADERS" ]] || die "unpack the larp v1.2.3 release into runtime/larp first"
  mkdir -p "$LARP/target"
  cp -R "$RELEASE_SHADERS" "$LARP/target/shader-replace"
fi
find "$LARP/target/shader-replace" -type f -exec touch {} +

print "==> larp.exe"
( cd "$LARP" && RUSTFLAGS="-C link-arg=-luuid" cargo build --release --locked -p larp --target $WIN )

print "==> VIne Metal layer"
(
  cd "$VINE"
  cargo build --release --locked -p victory-d3d12 -p victory-dxgi -p victorymsc --target $WIN
  cargo build --release --locked -p victorymsc-unix --target $MAC
  sh tools/macos/build-victoryfx.sh "$VINE/target/victoryfx"
)

# With Wine in place, VIne's own script installs into the overlay, Wine and the prefix.
if [[ -x "$VINE/target/wine-cx/bin/winebuild" && -d "$OVERLAY" && -d "$WINEPREFIX/drive_c/windows/system32" ]]; then
  bash "$VINE/tools/macos/stage-metal-overlay.sh"
  exit 0
fi

# First build: fill the overlay; build-wine.sh installs from it.
mkdir -p "$OVERLAY/x86_64-windows" "$OVERLAY/x86_64-unix"
cp "$VINE/target/$WIN/release/victory_d3d12.dll" "$OVERLAY/d3d12.dll"
cp "$VINE/target/$WIN/release/victory_dxgi.dll" "$OVERLAY/dxgi.dll"
for d in "$OVERLAY" "$OVERLAY/x86_64-windows"; do
  cp "$VINE/target/$WIN/release/victorymsc.dll" "$VINE/target/victoryfx/x86_64-windows/victoryfx.dll" "$d/"
done
for d in "$OVERLAY" "$OVERLAY/x86_64-unix"; do
  cp "$VINE/target/$MAC/release/libvictorymsc_unix.dylib" "$d/victorymsc.so"
  cp "$VINE/target/victoryfx/x86_64-unix/victoryfx.so" "$d/victoryfx.so"
done
cp "$LLVM_MINGW_HOME"/x86_64-w64-mingw32/bin/{libunwind,libc++}.dll "$OVERLAY/"
print "==> Done. Next: build-wine.sh, then build-engine.sh once more to mark the overlay's DLLs as Wine builtins."
