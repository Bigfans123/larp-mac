# larp-mac

[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)

English | [简体中文](README.zh-CN.md)

Runs [larp](https://github.com/larpcity/larp) on Apple Silicon Macs. larp is a compatibility layer that
runs an Xbox Series title natively on Windows from files the user supplies. larp-mac pairs it with
[VIne](https://github.com/EleshVaishnav/VIne), a Direct3D 12-on-Metal layer, adds patches to both for
Macs with 16 GB of unified memory, and comes with a native macOS launcher.

**This repository contains no game files, code or assets**, and no keys or means of decrypting any. You
need your own lawfully obtained copy of the game. It is not affiliated with or endorsed by the game's
developer or publisher, Microsoft, Apple, or any project named below.

> **Status: experimental.** Developed and tested on one machine: Apple M6, 16 GB, macOS 27. It runs the
> title's world with hardware ray tracing, at about 16-19 fps rendered and 32-38 fps on screen with 2x frame generation. See [Performance](#performance).

<p align="center"><img src="docs/images/launcher-en.png" width="820" alt="The larp-mac launcher: game folder, console model, build and presets"></p>

---

## How This Relates to Other Projects

larp-mac is an independent, unofficial downstream of the projects below. It is not a release of any of
them: please report problems with larp-mac here, not to them.

| Project | What it is | What larp-mac does with it | License |
|---|---|---|---|
| **[larpcity/larp](https://github.com/larpcity/larp)** (LarpCity) | The compatibility layer itself | **Base.** v1.2.3 (`eb85fe3`) plus [12 patches](patches/larp) | GPL-3.0-or-later |
| **[EleshVaishnav/VIne](https://github.com/EleshVaishnav/VIne)** | Direct3D 12 on Metal, and the CrossOver Wine build | **Base.** Commit `3f07583` plus [9 patches](patches/VIne) | GPL-3.0 |
| **[skuza-oss/vodka](https://github.com/skuza-oss/vodka)** (VODKA) | Another downstream of larp, for Windows PCs | **Source of ported code.** Work from v0.5.4 is adapted in larp patch `0012` | GPL-3.0 |
| **[virtual-67/Virtual](https://github.com/virtual-67/Virtual)** | A native macOS launcher for Windows programs | **The launcher derives from it** (v0.9.9, `f29f9f2`); [details](launcher/src/UPSTREAM_NOTICE.md) | LGPL-2.1-or-later |

```text
  launcher (Swift, from Virtual)
      └─ run-larp-metal.sh
           └─ CrossOver Wine on Rosetta 2 (built by VIne's scripts)
                └─ larp.exe (larp + patches)
                     └─ d3d12.dll / dxgi.dll / victoryfx (VIne + patches)
                          └─ Metal, MetalFX, Metal ray tracing
```

**Not all of the patches are our own work.** Four of the larp patches bring in fixes and optimizations
that larp's contributors made after v1.2.3, and patch `0012` adapts CPU, audio and stability work from
VODKA. Both are listed with their authors in **[docs/upstream-ports.md](docs/upstream-ports.md)**. Code ported from elsewhere is under [Credits](#credits).

We keep patches rather than copies of the two source trees, so that what is changed here, and what is
upstream's, stays plain to see.

---

## What the Patches Add

**larp**
- Title memory used in place on unified memory, instead of a second copy for the GPU, and memory budgets for 16 GB Macs.
- MetalFX upscaling and 2x frame interpolation.
- Fixes for shader translation on Apple GPUs (mesh shader limits, denormals, image size queries) and for Wine's HLSL compiler.
- A stand-in for ray-traced ambient light when hardware ray tracing is off (ported from VIne).
- Concurrent DirectStorage reads that also work on Wine's `Z:` drive, and the [changes ported from upstream](docs/upstream-ports.md).
- From VODKA: shorter CPU paths for recording and submitting command lists, asynchronous audio work, a load-time replacement for an AMD-only instruction (CLZERO) that Rosetta would otherwise trap on, and live draw distance and crowd and traffic density settings for the known game build.

**VIne**
- The Direct3D 12 interfaces larp needs, including Enhanced Barriers.
- DXR 1.1 inline ray tracing on Metal's hardware ray tracing.
- MetalFX scalers and frame interpolation, hardware occlusion queries, and placed-heap aliasing.
- Fewer render passes and encoders, and lower memory use for pipeline archives.
- Two Wine patches: one for a race that let threads read zeroed memory while a file was being mapped, one for narrow system call arguments under clang 21.

---

## Building

You need an Apple Silicon Mac, Xcode Command Line Tools, Rosetta 2, and roughly 60 GB of free space.
Everything stays inside this folder, except a link VIne's build needs at `~/Library/Caches/victory-macos`.

> `setup-sources.sh` and the first `build-engine.sh` are tested from a fresh clone, with toolchains already
> installed. The Wine build and a full setup on a clean Mac have not been repeated since the scripts were reorganized.

**1. Sources.** Clones larp and VIne at the commits above, applies the patches, and verifies the result.

```zsh
git clone https://github.com/Bigfans123/larp-mac.git
cd larp-mac
./setup-sources.sh
```

**2. Toolchains**, under `toolchains/`:

- **[llvm-mingw](https://github.com/mstorsjo/llvm-mingw/releases)**: unpack a macOS build so that `toolchains/llvm-mingw/bin` exists. We use one with clang 23.1.7.
- **Rust 1.98.1**, with [rustup](https://rustup.rs) installed. `env.sh` points it at `toolchains/rustup`:

```zsh
source ./env.sh
rustup toolchain install 1.98.1 --profile minimal -t x86_64-pc-windows-gnullvm -t x86_64-apple-darwin
```

**3. Files to download yourself.** They are not ours to redistribute:

- **larp v1.2.3** from [larp's releases](https://github.com/larpcity/larp/releases): unpack it so that `runtime/larp/Larp/bin/larp.exe` exists. Its compiled replacement shaders are used, as the shader compiler has no macOS build here.
- **Game Porting Toolkit 4.0 beta 3 or newer** from [Apple](https://developer.apple.com/download/all/?q=game%20porting%20toolkit): put the `.dmg` in `downloads/`. Apple's license applies.

**4. Build.**

```zsh
./build-engine.sh             # larp.exe and the Metal layer
./build-wine.sh               # CrossOver Wine; 30-45 minutes the first time
./build-engine.sh             # again, to install the Metal layer into Wine
./launcher/src/build-app.sh   # the launcher
```

---

## Running

Open `launcher/LarpMacLauncher.app`, choose your game folder and executable, and start with the
16 GB preset. Or from a terminal:

```zsh
./run-larp-metal.sh --version
./run-larp-metal.sh run 'Z:\path\to\your\game.exe' --execute --console series-s
```

The first start compiles shaders and takes several minutes; later ones reuse the cache.

| Option or variable | Effect |
|---|---|
| `--official` | Runs the stock larp v1.2.3 instead of the patched build, to compare. It does not start under Rosetta; see [Known issues](#known-issues) |
| `--boost` | Favors frame rate and low memory over picture quality |
| `VICTORY_D3D12_RT=0` | Turns hardware ray tracing off |
| `LARP_UPSCALER`, `LARP_UPSCALER_SCALE` | Upscaler (`metalfx`, `off`, ...) and its quality |
| `LARP_FRAME_GENERATOR`, `LARP_FRAME_GENERATION` | Frame generation (`metalfx`) and its factor (`2x`) |
| `LARP_DRAW_SCALE`, `LARP_CROWD_DENSITY`, `LARP_TRAFFIC_DENSITY` | Draw distance and density, as percentages (default 100); also in larp's in-game settings |
| `LARP_PATCH_CLZERO=0` | Keeps trapping and emulating CLZERO instead of patching it at load time |

The defaults are in [`run-larp-metal.sh`](run-larp-metal.sh). larp's own variables are described in
[its documentation](https://github.com/larpcity/larp/blob/main/docs/environment-variables.md).

---

## Performance

Measured in real play sessions on an Apple M6 with 16 GB: Series S mode, hardware ray tracing on, MetalFX
upscaling in performance mode (half the output width and height), MetalFX 2x frame generation, and textures one level down.

| Session (2026) | Output | Rendered fps | On-screen fps, with 2x frame generation |
|---|---|---:|---:|
| Dec 8, 15:42 | 1080p | 16 (9–18) | **32** (21–37) |
| Dec 8, 21:52 | 1080p | 19 (9–20) | **38** (15–41) |
| Dec 8, 21:58 | 936p | 18 (6–22) | **36** (11–42) |
| Dec 9, 09:58 | 936p | 17 (4–23) | **35** (8–45) |
| Dec 11, 11:13 | 936p | 21 (18–22) | **43** (37–45) |

Each figure is the median of roughly 5-second log windows in the game world. The range in parentheses is the
10th to 90th percentile, and includes loading and stalls. Windows after a GPU timeout are left out (see [Known issues](#known-issues)). Scenes differ between sessions, so the rows do not
compare versions or resolutions.

- Only the last session runs the current patches, with the VODKA port. The earlier ones ran patches `0001` to `0011`.
- In the last session the GPU was busy for most of each frame: 83% or more in nine windows out of ten, against 30–50% before. The CPU time larp spends preparing each frame changed little (median about 5 ms).
- Frame generation makes motion smoother, but the controls respond at the rendered rate.
- Pauses of a second or more still happen.
- Two of the five sessions ended in a GPU timeout, after six and three minutes of play.

There is also a [synthetic benchmark](bench-report.md) (`bench-m6.sh`) of individual parts. It compares two
versions of the patches, predates the latest ones, and does not reflect frame rates in the game.

---

## Known issues

Tracked in [issue #1](https://github.com/Bigfans123/larp-mac/issues/1). Reports from Macs other than the M6 are welcome.

- **White or grey game picture on some Macs** (seen on an M5 Max; cutscenes and the HUD are fine). `run-larp-metal.sh` sets `VICTORY_D3D12_DISPATCH_BARRIERS=d3d12`, which lets compute dispatches overlap wherever the title's command lists have no barrier between them. That is faster, but the title seems to rely on ordering that this does not keep. Workaround: `VICTORY_D3D12_DISPATCH_BARRIERS=all`, VIne's own default. It costs a lot of frame rate.
- **GPU timeouts.** After macOS reports a GPU timeout, it ignores all further GPU work: the picture freezes while sound goes on, and the game has to be restarted. This happens on the M6 too. On the M5 Max it happened every time with the temporal MetalFX scaler; the spatial scaler (`LARP_UPSCALER=metalfx-spatial`) avoided it there.
- **`--official` does not start on a Mac.** Stock larp lets Wine track writes to title memory with page faults, and Rosetta 2 cannot resume some AVX masked stores after such a fault (`unexpectedly need to EmulateForward on a synchronous exception`). Patch `0001` turns that tracking off under Rosetta.
- `VICTORY_MSC_FAST_IR` values other than `1` crash in Metal shader conversion (`Unhandled LLVM type for getMinMaxConstants`).
- `pipeline warm manifest: not saved` appears on every start, and VIne does not implement `GetCachedBlob`, so larp's own pipeline blob cache stays empty. Metal's pipeline archives under `cache/` work, and cover pipelines that earlier runs actually used.
- Building the launcher with an SDK older than macOS 26 falls back to blurred panels in place of Liquid Glass.

---

## Layout

| Path | Contents |
|---|---|
| `patches/` | Our changes to larp and VIne, in order |
| `launcher/src/` | The macOS launcher |
| `setup-sources.sh`, `build-*.sh`, `run-larp-metal.sh`, `env.sh` | Setup, build and run |
| `docs/upstream-ports.md` | Changes ported from upstream larp, with authors |
| `repos/`, `toolchains/`, `runtime/`, `downloads/`, `cache/`, `tmp/` | Local only, never committed |

`.gitignore` is an allow-list: a new file is not committed until it is named there. Logs and
`launcher/config.json` contain your local paths, so check them before sharing.

---

## Credits

- **larp / LarpCity** and [its contributors](https://github.com/larpcity/larp#credits-contributors--license), and **CNF**, whose original `larp` it started from.
- **VIctory** by Marvisak and contributors, the project larp is a modified version of.
- **VIne** by Elesh Vaishnav and contributors. The ambient light stand-ins and mesh shader sizing in our larp patches are ported from it; VIne's are in turn from **Belobug**'s fork and **avatarmanz**'s screen-space estimator.
- **VODKA** by skuza-oss, the source of patch `0012`, which also carries Gimzzy's send preparation work.
- **Virtual** by Daniel Özdek.
- **ReVIctory** (staticman256), **Victory-xmem** and **CNF-Larp**: parts of the changes ported from upstream larp come from these.
- **[Darner](https://github.com/tyr0nsur/Darner)** and **XCL**, which larp builds on or refers to.
- **[Wine](https://www.winehq.org)**, **CodeWeavers** for CrossOver's sources, **[DXMT](https://github.com/3Shain/dxmt)** for `winemetal`, **[llvm-mingw](https://github.com/mstorsjo/llvm-mingw)**, and Apple's Game Porting Toolkit. These are downloaded or built locally, not included.

## License

- Everything except the launcher, including the patches: **GPL-3.0-or-later**, see [LICENSE](LICENSE). Patches to VIne are under VIne's GPL-3.0 license. The changes to Wine inside them are under Wine's LGPL-2.1-or-later.
- `launcher/src/`: **LGPL-2.1-or-later**, see [launcher/src/LICENSE](launcher/src/LICENSE).
