# Larp Mac Launcher

Native Apple Silicon (`arm64`) macOS graphical launcher for [larp-mac](../../README.md) (`larpcity/larp` + VIne direct-Metal).

## Upstream Open-Source Base & License

- **Upstream Base**: [`virtual-67/Virtual`](https://github.com/virtual-67/Virtual) (`v0.9.9`, commit `f29f9f225f9fb74e19d9d7a30bc80e3279c63591`)
- **Copyright**: Copyright © 2026 Daniel Özdek (`@nyra-grz`)
- **License**: **GNU Lesser General Public License v2.1 or later (`LGPL-2.1-or-later`)** — see [`LICENSE`](LICENSE) and [`UPSTREAM_NOTICE.md`](UPSTREAM_NOTICE.md).

## Key Features

- **Bilingual Native macOS UI (`简体中文` / `English`)**: Zero-dependency Swift/AppKit interface built on `virtual-67/Virtual`'s Apple HIG & macOS 26+ Liquid Glass (`NSGlassEffectView`) design system with ultra-low idle RAM footprint for 16 GB UMA Macs.
- **Game & Build Management**:
  - Pick local legally owned game directory (`LARP_GAME_DIR`) and `.exe` with real Windows PE x64 validation and embedded `.exe` icon extraction;
  - Switch `Xbox Series S` (16 GB UMA default) vs `Xbox Series X`, and UMA-optimized build vs stock official `v1.2.3` (`--official`);
  - Persistent config saved in the project folder (`launcher/config.json`).
- **Apple Silicon (16 GB UMA) & Metal Tuning Panel**:
  - `LARP_UMA_INPLACE`, `LARP_UMA_RAM_HEADROOM_MB` slider, `LARP_FAULT_TRACKING`, `LARP_DESCRIPTOR_STRIPES`, `--stream-budget`;
  - `VICTORY_D3D12_WRITABLE_ALIAS`, `VICTORY_D3D12_COPY_ENCODERS`, `LARP_WINE_NO_SPARSE`, `LARP_AGILITY`;
  - 4 One-Click Presets (`16 GB / 1080p 推荐平衡`, `低显存安全模式（Series S）`, `性能剖析模式`, `官方原版 A/B 对照`).
- **Apple MetalFX Upscaling, Frame Generation & Custom Env**:
  - `LARP_UPSCALER` (`metalfx`, `metalfx-temporal`, `metalfx-spatial`, `fsr`, `dlss`, `dittosr`, `off`), `LARP_UPSCALER_SCALE`, `LARP_SHARPENING`;
  - `LARP_FRAME_GENERATOR` (`metalfx`, `mvfg`, `fsr`, `dlss`, `ditto`), `LARP_FRAME_GENERATION` (`off`/`2x`/`3x`/`4x`), `LARP_FG_HUDLESS`, `LARP_FG_PACE_MADE`;
  - Editable custom `KEY=VALUE` environment variable table + live shell command preview.
- **Live Console, Health Audit & `frame_report.py` Workbench**:
  - Non-blocking file-backed log streaming with semantic highlighting (UMA, MetalFX, Frame Timing, Warnings/Errors), filtering, graceful stop (`SIGTERM` + `wineserver -k`), and log export;
  - One-click `--version` & `config` execution, Metal Overlay & `victoryfx` binary integrity check, external drive capacity & cache inspection, and save-safe cache cleanup (strictly protects `runtime/larp-data`);
  - Visual integration for `repos/larp/tools/frame-report/frame_report.py` with automatic UTC timestamp detection, metric cards, and A/B JSON report diffing.

## Build & Verify (CommandLineTools Only — No Xcode Required)

```zsh
./launcher/src/build-app.sh
```

Run automated unit + integration tests from the repository root. The integration part replaces files in `runtime/larp-metal-bin`: set `LARP_SKIP_INTEGRATION=1` while a title is running or before Wine is built.

```zsh
source ./env.sh
export SWIFT_MODULECACHE_PATH="$LARP_MAC_ROOT/cache/swift-module-cache"
export CLANG_MODULE_CACHE_PATH="$LARP_MAC_ROOT/cache/clang-module-cache"
export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache/xdg"
cd "$LARP_MAC_ROOT/launcher/src"
swift run --cache-path "$LARP_MAC_ROOT/cache/swiftpm" --scratch-path "$PWD/.build" -c release LarpLauncherTests
```

Launch the `.app`:

```zsh
open "$LARP_MAC_ROOT/launcher/LarpMacLauncher.app"
```
