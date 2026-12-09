# Upstream Attribution & License Notice

**Larp Mac Launcher** is a derivative macOS native launcher built upon the open-source
**Virtual** project and tailored for `larp-mac` (`larpcity/larp` + VIne direct-Metal on Apple Silicon UMA).

## Upstream Base Project

- **Project**: `virtual-67/Virtual` (<https://github.com/virtual-67/Virtual>)
- **Upstream Version / Commit**: `v0.9.9` (`f29f9f225f9fb74e19d9d7a30bc80e3279c63591`)
- **Author / Copyright**: Copyright © 2026 Daniel Özdek (`@nyra-grz`)
- **License**: GNU Lesser General Public License v2.1 or later (`LGPL-2.1-or-later`), verbatim text preserved in `LICENSE`.

## Adapted Components from `virtual-67/Virtual`

The following components in this repository are directly derived and refactored from `virtual-67/Virtual`:

1. **SwiftPM + CommandLineTools `.app` Build Pipeline (`build-app.sh` & `Package.swift`)**:
   - CommandLineTools-only `swift build -c release` packaging without requiring full Xcode.app;
   - `xcrun vtool -set-build-version` SDK version stamping so macOS 26+ enables native Liquid Glass chrome while maintaining macOS 13+ compatibility.
2. **Apple HIG / Liquid Glass AppKit Design System (`Sources/LarpMacLauncher/DesignSystem.swift`)**:
   - Adapted from `app/Sources/Virtual/RoomViews.swift`: `Typo`, dynamic light/dark `NSColor` fills, `CanvasView`, `GlassChromeView` (`NSGlassEffectView` on macOS 26+ with `NSVisualEffectView` fallback), `CardView`, `HairlineView`, `GroupedList`, `formRow`, `statusLine`, `prominentButton`, `capsuleButton`, `TileButton`, `ToolRowButton`, `noticeView`, and `pin`.
3. **Non-Blocking File-Backed Process & Log Streaming (`Sources/LarpLauncherCore/ProcessRunner.swift`)**:
   - Adapted from `app/Sources/Virtual/Launcher.swift` (`ProgramOutput`, `DispatchSource.makeFileSystemObjectSource` live tailing, `wineserver -k` graceful cleanup, and POSIX-to-Wine `Z:\` path mapping).
4. **Windows PE Icon Extraction & Executable Validation (`Sources/LarpLauncherCore/WindowsPEInspector.swift`)**:
   - Adapted from `app/Sources/Virtual/WindowsIcon.swift` (`PEResources` / `RT_GROUP_ICON` / `RT_ICON` reader) and `app/Sources/Virtual/ExecutableRequirements.swift` (`PEImports` header & architecture inspection).
5. **Wine/Launch Diagnostics (`Sources/LarpLauncherCore/LarpDiagnostics.swift`)**:
   - Adapted from `app/Sources/Virtual/LaunchDiagnostics.swift` and extended for Apple Silicon UMA, VIne Metal overlay, and `larp` runtime health checks.

## License Compatibility

- `virtual-67/Virtual` is licensed under **LGPL-2.1-or-later**.
- `larpcity/larp` is licensed under **GPL-3.0-or-later** (invoked as an external process via `run-larp-metal.sh`, not statically linked).
- **Larp Mac Launcher** retains the `LGPL-2.1-or-later` license in `LICENSE` along with all upstream copyright notices.

## Compliance Boundary

This launcher does **not** include, link to, or download any copyrighted game assets, firmware, or unauthorized game files. Users must select their own legally owned local game directory and executable.
