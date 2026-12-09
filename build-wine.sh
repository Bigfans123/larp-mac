#!/bin/zsh
# Builds CrossOver Wine + D3DMetal/libmetalirconverter + winemetal + victorymsc/victoryfx
# entirely under this folder (LARP_MAC_ROOT).
set -euo pipefail
source "${0:A:h}/env.sh"
export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache"
export WINEPREFIX="${WINEPREFIX:-$LARP_MAC_ROOT/runtime/wineprefix-larp}"

VINE="$LARP_MAC_ROOT/repos/VIne"
SHIM="$LARP_MAC_ROOT/toolchains/brew-shim"
SRC="$LARP_MAC_ROOT/tmp/host-tools-src"
JOBS="${VICTORY_JOBS:-$(sysctl -n hw.ncpu)}"

say() { print -P "%F{cyan}==>%f $*"; }
die() { print -P "%F{red}error:%f $*" >&2; exit 1; }

# 1. Build bison 3.8.2 & pkgconf locally (no Homebrew needed)
mkdir -p "$SHIM/opt/bison/bin" "$SHIM/opt/flex/bin" "$SHIM/bin" "$SRC"

if [[ ! -x "$SHIM/opt/bison/bin/bison" ]]; then
  say "building bison 3.8.2 on external drive"
  BISON_TAR="$SRC/bison-3.8.2.tar.xz"
  if [[ ! -f "$BISON_TAR" ]]; then
    curl -fsSL --retry 3 -o "$BISON_TAR.part" "https://ftpmirror.gnu.org/gnu/bison/bison-3.8.2.tar.xz"
    mv "$BISON_TAR.part" "$BISON_TAR"
  fi
  rm -rf "$SRC/bison-3.8.2"
  tar -xJf "$BISON_TAR" -C "$SRC"
  ( cd "$SRC/bison-3.8.2" && ./configure --prefix="$SHIM/opt/bison" --disable-nls > configure.log 2>&1 && make -j"$JOBS" > make.log 2>&1 && make install > install.log 2>&1 )
fi

if [[ ! -x "$SHIM/bin/pkg-config" ]]; then
  say "building pkgconf 2.3.0 on external drive"
  PKG_TAR="$SRC/pkgconf-2.3.0.tar.xz"
  if [[ ! -f "$PKG_TAR" ]]; then
    curl -fsSL --retry 3 -o "$PKG_TAR.part" "https://distfiles.ariadne.space/pkgconf/pkgconf-2.3.0.tar.xz"
    mv "$PKG_TAR.part" "$PKG_TAR"
  fi
  rm -rf "$SRC/pkgconf-2.3.0"
  tar -xJf "$PKG_TAR" -C "$SRC"
  ( cd "$SRC/pkgconf-2.3.0" && ./configure --prefix="$SHIM" > configure.log 2>&1 && make -j"$JOBS" > make.log 2>&1 && make install > install.log 2>&1 )
  ln -sfn "$SHIM/bin/pkgconf" "$SHIM/bin/pkg-config"
fi

# Link system flex (2.6.4) & external llvm-mingw into brew-shim
ln -sfn /usr/bin/flex "$SHIM/opt/flex/bin/flex"
ln -sfn "$SHIM/opt/bison/bin/bison" "$SHIM/bin/bison"
for tool in "$LLVM_MINGW_HOME"/bin/x86_64-w64-mingw32-*(N); do
  ln -sfn "$tool" "$SHIM/bin/${tool:t}"
done
for tool in lld lld-link ld.lld llvm-ar llvm-dlltool llvm-lib llvm-nm llvm-objcopy llvm-objdump llvm-ranlib llvm-readobj llvm-strip llvm-windres; do
  [[ -x "$LLVM_MINGW_HOME/bin/$tool" ]] && ln -sfn "$LLVM_MINGW_HOME/bin/$tool" "$SHIM/bin/$tool"
done

export HOMEBREW_PREFIX="$SHIM"
export BREW="$SHIM"

# 2. Point VIne's cache link at $LARP_MAC_ROOT/repos/VIne/target
ALIAS="$HOME/Library/Caches/victory-macos"
mkdir -p "$ALIAS" "$VINE/target"
ln -sfn "$VINE/target" "$ALIAS/target"
WINE_DIR="$VINE/target/wine-cx"

# 3. Build x86_64 Wine runtime deps (GMP, Nettle, GnuTLS, FreeType, SDL2)
say "building x86_64 deps for CrossOver Wine (first run ~8-10 min)"
cd "$VINE"
tools/macos/build-deps.sh "$ALIAS/target/deps-x86"

# 4. Build CrossOver Wine 26.3.0 with VIne's patches
if [[ -x "$WINE_DIR/bin/wine" && -f "$WINE_DIR/.victory-patches" && "$(cat "$WINE_DIR/.victory-patches" 2>/dev/null)" == "$(tools/macos/build-crossover-wine.sh --stamp)" ]]; then
  say "CrossOver Wine already built and up to date"
else
  say "building CrossOver Wine 26.3.0 with VIne patches (first run ~25-35 min)"
  DEPS="$ALIAS/target/deps-x86" tools/macos/build-crossover-wine.sh
fi

# 5. Extract D3DMetal.framework (contains libmetalirconverter.dylib for victorymsc)
if [[ ! -d "$WINE_DIR/lib/external/D3DMetal.framework" ]]; then
  dmg="${GPTK_DMG:-}"
  if [[ -z "$dmg" ]]; then
    found=("$LARP_MAC_ROOT"/downloads/Game_Porting_Toolkit*.dmg(Nom) "$HOME"/Downloads/Game_Porting_Toolkit*.dmg(Nom))
    dmg="${found[1]:-}"
  fi
  if [[ -z "$dmg" || ! -f "$dmg" ]]; then
    print ""
    print -P "%F{yellow}CrossOver Wine 已编译完成，但缺少 Apple Game Porting Toolkit .dmg：%f"
    print "  1. 登录 https://developer.apple.com/download/all/?q=game%20porting%20toolkit"
    print "  2. 下载最新版 Game Porting Toolkit (4.0 beta 3+) .dmg"
    print "  3. 放到 $LARP_MAC_ROOT/downloads/ 后重新运行本脚本即可完成最后一步"
    exit 2
  fi
  say "extracting D3DMetal.framework from ${dmg:t}"
  outer="$(mktemp -d "$TMPDIR/gptk-outer.XXXXXX")"
  inner="$(mktemp -d "$TMPDIR/gptk-inner.XXXXXX")"
  cleanup() {
    hdiutil detach -quiet "$inner" 2>/dev/null || true
    hdiutil detach -quiet "$outer" 2>/dev/null || true
    rmdir "$inner" "$outer" 2>/dev/null || true
  }
  trap cleanup EXIT
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$outer" "$dmg"
  eval_dmg=("$outer"/Evaluation*.dmg(N))
  (( ${#eval_dmg} )) || die "no Evaluation*.dmg inside ${dmg:t}"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$inner" "$eval_dmg[1]"
  [[ -d "$inner/redist/lib/external/D3DMetal.framework" ]] || die "D3DMetal.framework missing inside ${dmg:t}"
  ditto "$inner/redist/lib/" "$WINE_DIR/lib/"
  cleanup
  trap - EXIT
fi

# 6. Install DXMT winemetal v0.80 + our built victorymsc & victoryfx into wine-cx
say "installing DXMT winemetal v0.80"
tools/macos/install-winemetal.sh "$WINE_DIR"

say "installing victorymsc & victoryfx builtins"
cp "$LARP_MAC_ROOT/runtime/metal-overlay/victorymsc.dll" "$WINE_DIR/lib/wine/x86_64-windows/victorymsc.dll"
"$WINE_DIR/bin/winebuild" --builtin "$WINE_DIR/lib/wine/x86_64-windows/victorymsc.dll"
cp "$LARP_MAC_ROOT/runtime/metal-overlay/victorymsc.so" "$WINE_DIR/lib/wine/x86_64-unix/victorymsc.so"

cp "$LARP_MAC_ROOT/runtime/metal-overlay/victoryfx.dll" "$WINE_DIR/lib/wine/x86_64-windows/victoryfx.dll"
"$WINE_DIR/bin/winebuild" --builtin "$WINE_DIR/lib/wine/x86_64-windows/victoryfx.dll"
cp "$LARP_MAC_ROOT/runtime/metal-overlay/victoryfx.so" "$WINE_DIR/lib/wine/x86_64-unix/victoryfx.so"

# Initialize Wine prefix on external drive
PREFIX="$LARP_MAC_ROOT/runtime/wineprefix-larp"
mkdir -p "$PREFIX"
WINEPREFIX="$PREFIX" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all "$WINE_DIR/bin/wine" wineboot -u

say "all Wine + Metal bridge components installed at $WINE_DIR"
