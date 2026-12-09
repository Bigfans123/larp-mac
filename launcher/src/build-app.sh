#!/bin/zsh
# Build and package native arm64 LarpMacLauncher.app using CommandLineTools only (no Xcode.app required).
# Adapted from virtual-67/Virtual/build-app.sh (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek).
# All build artifacts and caches live under LARP_MAC_ROOT.
set -euo pipefail

source "${0:A:h:h:h}/env.sh"

export SWIFT_MODULECACHE_PATH="$LARP_MAC_ROOT/cache/swift-module-cache"
export CLANG_MODULE_CACHE_PATH="$LARP_MAC_ROOT/cache/clang-module-cache"
export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache/xdg"
export TMPDIR="$LARP_MAC_ROOT/tmp"
mkdir -p "$SWIFT_MODULECACHE_PATH" "$CLANG_MODULE_CACHE_PATH" "$XDG_CACHE_HOME" "$LARP_MAC_ROOT/cache/swiftpm" "$TMPDIR"

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
LAUNCHER_DIR="$(dirname "$SRC_DIR")"
APP_NAME="LarpMacLauncher"
BUNDLE="$LAUNCHER_DIR/$APP_NAME.app"
CONTENTS="$BUNDLE/Contents"
VERSION="1.0.0"
BUILD_NUMBER="1"

echo "==> Generating native macOS AppIcon.icns..."
swift "$SRC_DIR/generate-icon.swift" "$SRC_DIR/Resources/AppIcon.icns"

echo "==> Building $APP_NAME (release, arm64) with external-disk caches..."
cd "$SRC_DIR"
swift build \
  --cache-path "$LARP_MAC_ROOT/cache/swiftpm" \
  --scratch-path "$SRC_DIR/.build" \
  -c release \
  --product "$APP_NAME"

BIN="$SRC_DIR/.build/release/$APP_NAME"
[[ -x "$BIN" ]] || { print -u2 "Build failed: missing $BIN"; exit 1; }

echo "==> Assembling $BUNDLE..."
rm -rf "$BUNDLE"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$BIN" "$CONTENTS/MacOS/$APP_NAME"
cp "$SRC_DIR/Resources/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
cp "$SRC_DIR/LICENSE" "$CONTENTS/Resources/LICENSE"
cp "$SRC_DIR/UPSTREAM_NOTICE.md" "$CONTENTS/Resources/UPSTREAM_NOTICE.md"

# Stamp the real macOS SDK version onto the Mach-O binary (technique from virtual-67/Virtual)
# so macOS 26+ enables native Liquid Glass chrome while retaining LSMinimumSystemVersion 13.0.
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version 2>/dev/null || true)"
if [[ -n "$SDK_VERSION" ]] && xcrun --find vtool >/dev/null 2>&1; then
  echo "==> Stamping Mach-O SDK version ($SDK_VERSION) via vtool..."
  xcrun vtool -set-build-version macos 13.0 "$SDK_VERSION" -replace \
    -output "$CONTENTS/MacOS/$APP_NAME.sdk" "$CONTENTS/MacOS/$APP_NAME"
  mv "$CONTENTS/MacOS/$APP_NAME.sdk" "$CONTENTS/MacOS/$APP_NAME"
fi

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Larp Mac Launcher</string>
    <key>CFBundleDisplayName</key><string>Larp Mac Launcher</string>
    <key>CFBundleIdentifier</key><string>org.larpmac.launcher</string>
    <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
    <key>CFBundleLocalizations</key><array><string>zh_CN</string><string>en</string></array>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSHumanReadableCopyright</key><string>Larp Mac Launcher · Derived from virtual-67/Virtual (LGPL-2.1-or-later, © 2026 Daniel Özdek)</string>
</dict>
</plist>
PLIST

echo "==> Ad-hoc signing & verifying bundle..."
codesign --force --deep --sign - "$BUNDLE"
codesign --verify --deep --strict "$BUNDLE"

echo "==> Done: $BUNDLE"
file "$CONTENTS/MacOS/$APP_NAME"
ls -lh "$CONTENTS/MacOS/$APP_NAME"
