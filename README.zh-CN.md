# larp-mac

[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)

[English](README.md) | 简体中文

让 [larp](https://github.com/larpcity/larp) 在 Apple Silicon Mac 上运行。larp 是一个兼容层，用用户自己提供的文件，在 Windows 上原生运行一款 Xbox Series 游戏。larp-mac 把它和 Direct3D 12 转 Metal 的 [VIne](https://github.com/EleshVaishnav/VIne) 组合起来，为 16 GB 统一内存的 Mac 给两者打了补丁，并附带一个原生 macOS 启动器。

**本仓库不含任何游戏文件、代码或素材**，也不含密钥或解密手段。你需要自备合法取得的游戏。本项目与该游戏的开发商、发行商，以及微软、苹果和下文提到的任何项目均无隶属关系，也未获其认可。

> **状态：实验性。** 只在一台机器上开发和测试过：Apple M6、16 GB、macOS 27。可以开着硬件光追进入游戏世界，渲染约 16–19 fps，开 2 倍插帧后上屏约 32–38 fps，见[性能](#性能)。

<p align="center"><img src="docs/images/launcher-zh-CN.png" width="820" alt="larp-mac 启动器：游戏目录、主机型号、构建版本和预设"></p>

---

## 与其他项目的关系

larp-mac 是以下项目的独立、非官方下游，不是其中任何一个的发行版。larp-mac 的问题请反馈到这里，不要去打扰上游。

| 项目 | 是什么 | larp-mac 怎么用它 | 许可证 |
|---|---|---|---|
| **[larpcity/larp](https://github.com/larpcity/larp)**（LarpCity） | 兼容层本体 | **基础项目**：v1.2.3（`eb85fe3`）加 [12 个补丁](patches/larp) | GPL-3.0-or-later |
| **[EleshVaishnav/VIne](https://github.com/EleshVaishnav/VIne)** | Direct3D 12 转 Metal，以及 CrossOver Wine 的构建 | **基础项目**：提交 `3f07583` 加 [9 个补丁](patches/VIne) | GPL-3.0 |
| **[skuza-oss/vodka](https://github.com/skuza-oss/vodka)**（VODKA） | larp 的另一个下游，面向 Windows PC | **移植来源**：v0.5.4 的部分改动经适配后放在 larp 补丁 `0012` | GPL-3.0 |
| **[virtual-67/Virtual](https://github.com/virtual-67/Virtual)** | 运行 Windows 程序的原生 macOS 启动器 | **启动器由它改写而来**（v0.9.9，`f29f9f2`），[详情](launcher/src/UPSTREAM_NOTICE.md) | LGPL-2.1-or-later |

```text
  启动器（Swift，源自 Virtual）
      └─ run-larp-metal.sh
           └─ Rosetta 2 上的 CrossOver Wine（由 VIne 的脚本构建）
                └─ larp.exe（larp + 补丁）
                     └─ d3d12.dll / dxgi.dll / victoryfx（VIne + 补丁）
                          └─ Metal、MetalFX、Metal 光线追踪
```

**补丁并不全是我们的成果。** larp 的补丁里有 4 个，搬来的是 larp 贡献者在 v1.2.3 之后做的修复和优化；补丁 `0012` 则适配了 VODKA 的 CPU、音频和稳定性改动。两者都逐项列在 **[docs/upstream-ports.md](docs/upstream-ports.md)**，并注明作者。移植自其他项目的代码见[致谢](#致谢)。

仓库只存补丁，不存两份上游源码的副本，这样哪些是这里改的、哪些属于上游，一目了然。

---

## 补丁做了什么

**larp**
- 在统一内存上原地使用游戏内存，不再为 GPU 多存一份；为 16 GB Mac 设定内存预算。
- MetalFX 超分和 2 倍插帧。
- 修复 Apple GPU 上的着色器转换问题（网格着色器限制、非规格化数、图像尺寸查询），并兼容 Wine 的 HLSL 编译器。
- 关闭硬件光追时的环境光替代方案（移植自 VIne）。
- DirectStorage 并发读取，在 Wine 的 `Z:` 盘上同样生效；以及[从上游移植的改动](docs/upstream-ports.md)。
- 来自 VODKA：录制和提交命令列表的 CPU 路径更短；音频处理改为异步；加载时替换 AMD 专有的 CLZERO 指令，免得 Rosetta 每次都陷入异常；为已知的游戏版本提供可实时调整的绘制距离、行人和车流密度。

**VIne**
- 补齐 larp 需要的 Direct3D 12 接口，包括 Enhanced Barriers。
- 用 Metal 硬件光追实现 DXR 1.1 内联光线追踪。
- MetalFX 超分与插帧、硬件遮挡查询、placed heap 内存复用。
- 减少渲染通道和编码器数量，降低管线缓存的内存占用。
- 两个 Wine 补丁：一个修复映射文件时其他线程可能读到全零内存的竞态，一个处理 clang 21 下的窄系统调用参数。

---

## 构建

需要 Apple Silicon Mac、Xcode Command Line Tools、Rosetta 2 和大约 60 GB 可用空间。所有内容都留在本文件夹内，只有 VIne 构建所需的一个链接位于 `~/Library/Caches/victory-macos`。

> `setup-sources.sh` 和首次运行 `build-engine.sh` 已在全新克隆里测试通过（工具链为事先装好的）。脚本整理之后，还没有重新构建过 Wine，也没有在全新 Mac 上走完整个流程。

**1. 源码。** 按上表的提交克隆 larp 和 VIne，打上补丁并校验结果。

```zsh
git clone https://github.com/Bigfans123/larp-mac.git
cd larp-mac
./setup-sources.sh
```

**2. 工具链**，放在 `toolchains/` 下：

- **[llvm-mingw](https://github.com/mstorsjo/llvm-mingw/releases)**：解压 macOS 版，使 `toolchains/llvm-mingw/bin` 存在。我们用的版本是 clang 23.1.7。
- **Rust 1.98.1**，需先装好 [rustup](https://rustup.rs)。`env.sh` 会让它使用 `toolchains/rustup`：

```zsh
source ./env.sh
rustup toolchain install 1.98.1 --profile minimal -t x86_64-pc-windows-gnullvm -t x86_64-apple-darwin
```

**3. 需要自行下载的文件**，我们无权再分发：

- **larp v1.2.3**：从 [larp 的 Releases](https://github.com/larpcity/larp/releases) 下载并解压，使 `runtime/larp/Larp/bin/larp.exe` 存在。构建会用到其中已编译的替换着色器，因为这里没有 macOS 版的着色器编译器。
- **Game Porting Toolkit 4.0 beta 3 或更新版本**：从[苹果](https://developer.apple.com/download/all/?q=game%20porting%20toolkit)下载 `.dmg`，放进 `downloads/`，须遵守苹果的许可条款。

**4. 编译。**

```zsh
./build-engine.sh             # larp.exe 和 Metal 层
./build-wine.sh               # CrossOver Wine，首次约 30-45 分钟
./build-engine.sh             # 再跑一次，把 Metal 层装进 Wine
./launcher/src/build-app.sh   # 启动器
```

---

## 运行

打开 `launcher/LarpMacLauncher.app`，选择你的游戏文件夹和可执行文件，先用 16 GB 预设启动。也可以用终端：

```zsh
./run-larp-metal.sh --version
./run-larp-metal.sh run 'Z:\path\to\your\game.exe' --execute --console series-s
```

首次启动要编译着色器，需要几分钟，之后会复用缓存。

| 选项或变量 | 作用 |
|---|---|
| `--official` | 改用原版 larp v1.2.3，便于对比。在 Rosetta 下无法启动，见[已知问题](#已知问题) |
| `--boost` | 优先帧率和低内存占用，牺牲画质 |
| `VICTORY_D3D12_RT=0` | 关闭硬件光追 |
| `LARP_UPSCALER`、`LARP_UPSCALER_SCALE` | 超分方式（`metalfx`、`off` 等）及质量档位 |
| `LARP_FRAME_GENERATOR`、`LARP_FRAME_GENERATION` | 插帧方式（`metalfx`）及倍数（`2x`） |
| `LARP_DRAW_SCALE`、`LARP_CROWD_DENSITY`、`LARP_TRAFFIC_DENSITY` | 绘制距离和密度，百分比（默认 100）；larp 的游戏内设置里也能调 |
| `LARP_PATCH_CLZERO=0` | 不在加载时替换 CLZERO，仍走异常模拟 |

默认值见 [`run-larp-metal.sh`](run-larp-metal.sh)，larp 自身的变量见[它的文档](https://github.com/larpcity/larp/blob/main/docs/environment-variables.md)。

---

## 性能

以下是在 16 GB 的 Apple M6 上实际游玩时测得的数据：Series S 模式，开启硬件光追，MetalFX 超分性能档（渲染宽高各为输出的一半），MetalFX 2 倍插帧，纹理降一档。

| 会话（2026 年） | 输出分辨率 | 渲染帧率 | 上屏帧率（含 2 倍插帧） |
|---|---|---:|---:|
| 12 月 8 日 15:42 | 1080p | 16 (9–18) | **32** (21–37) |
| 12 月 8 日 21:52 | 1080p | 19 (9–20) | **38** (15–41) |
| 12 月 8 日 21:58 | 936p | 18 (6–22) | **36** (11–42) |
| 12 月 9 日 09:58 | 936p | 17 (4–23) | **35** (8–45) |
| 12 月 11 日 11:13 | 936p | 21 (18–22) | **43** (37–45) |

每个数字都是进入游戏世界后，日志中约 5 秒一段的帧率的中位数；括号内是第 10 到第 90 百分位，包含加载和卡顿；GPU 超时之后的窗口不计入（见[已知问题](#已知问题)）。各次会话的场景不同，不能用来横向比较版本或分辨率。

- 只有最后一次用的是当前补丁（含 VODKA 移植），之前几次用的是补丁 `0001` 到 `0011`。
- 最后一次里，GPU 在大部分时间都处于忙碌状态：十个窗口里有九个在 83% 以上，之前是 30–50%。larp 每帧准备工作的 CPU 耗时变化不大（中位数约 5 ms）。
- 插帧让画面更流畅，但操作响应仍取决于渲染帧率。
- 仍会出现一秒以上的停顿。
- 五次会话中有两次以 GPU 超时告终，分别在游玩六分钟和三分钟后。

另有一份针对各个模块的[合成基准](bench-report.md)（`bench-m6.sh`）。它对比的是补丁的两个版本，不含最新补丁，也不代表游戏内帧率。

---

## 已知问题

集中记录在 [issue #1](https://github.com/Bigfans123/larp-mac/issues/1)，欢迎 M6 以外机型的反馈。

- **部分机型游戏画面全白或发灰**（M5 Max 上出现；过场动画和 HUD 正常）。`run-larp-metal.sh` 设置了 `VICTORY_D3D12_DISPATCH_BARRIERS=d3d12`，只要命令列表里两个计算派发之间没有屏障，就允许它们重叠执行。这样更快，但游戏似乎依赖这种方式保证不了的执行顺序。绕过办法：设为 `VICTORY_D3D12_DISPATCH_BARRIERS=all`（VIne 自己的默认值），帧率会明显下降。
- **GPU 超时。** macOS 报告 GPU 超时后会忽略之后所有 GPU 任务：画面冻结，声音照常，只能重启游戏。M6 上也会发生。M5 Max 上用 MetalFX 时域超分每次都会超时，改用空间超分（`LARP_UPSCALER=metalfx-spatial`）则没有。
- **`--official` 在 Mac 上无法启动。** 原版 larp 让 Wine 用缺页异常追踪对游戏内存的写入，而 Rosetta 2 在这种异常之后无法恢复某些 AVX 掩码存储（`unexpectedly need to EmulateForward on a synchronous exception`）。补丁 `0001` 在 Rosetta 下关掉了这种追踪。
- `VICTORY_MSC_FAST_IR` 设为 `1` 以外的值，会在 Metal 着色器转换时崩溃（`Unhandled LLVM type for getMinMaxConstants`）。
- 每次启动都会出现 `pipeline warm manifest: not saved`；VIne 也没有实现 `GetCachedBlob`，所以 larp 自己的管线 blob 缓存始终为空。`cache/` 下的 Metal 管线归档是正常的，覆盖之前实际用到的管线。
- 用低于 macOS 26 的 SDK 编译启动器时，液态玻璃面板会退化为模糊背景。

---

## 目录结构

| 路径 | 内容 |
|---|---|
| `patches/` | 我们对 larp 和 VIne 的改动，按顺序排列 |
| `launcher/src/` | macOS 启动器 |
| `setup-sources.sh`、`build-*.sh`、`run-larp-metal.sh`、`env.sh` | 准备、构建和运行 |
| `docs/upstream-ports.md` | 从上游 larp 移植的改动及作者 |
| `repos/`、`toolchains/`、`runtime/`、`downloads/`、`cache/`、`tmp/` | 仅在本地，不提交 |

`.gitignore` 采用白名单：新文件要先写进去才会被提交。日志和 `launcher/config.json` 含有你的本地路径，分享前请先检查。

---

## 致谢

- **larp / LarpCity** 及[其贡献者](https://github.com/larpcity/larp#credits-contributors--license)，以及最初的 `larp` 作者 **CNF**。
- **VIctory**，作者 Marvisak 及贡献者，larp 就是由它修改而来。
- **VIne**，作者 Elesh Vaishnav 及贡献者。larp 补丁里的环境光替代方案和网格着色器尺寸计算移植自 VIne；VIne 的环境光部分又源自 **Belobug** 的分支和 **avatarmanz** 的屏幕空间估算。
- **VODKA**，作者 skuza-oss，补丁 `0012` 的来源；其中的发送准备优化出自 Gimzzy。
- **Virtual**，作者 Daniel Özdek。
- **ReVIctory**（staticman256）、**Victory-xmem** 和 **CNF-Larp**：从上游 larp 移植的改动里，有一部分源自它们。
- **[Darner](https://github.com/tyr0nsur/Darner)** 和 **XCL**：larp 使用或参考了它们。
- **[Wine](https://www.winehq.org)**、公开 CrossOver 源码的 **CodeWeavers**、提供 `winemetal` 的 **[DXMT](https://github.com/3Shain/dxmt)**、**[llvm-mingw](https://github.com/mstorsjo/llvm-mingw)**，以及苹果的 Game Porting Toolkit。它们都在本地下载或构建，不包含在本仓库中。

## 许可证

- 启动器以外的全部内容，包括补丁：**GPL-3.0-or-later**，见 [LICENSE](LICENSE)。对 VIne 的补丁沿用 VIne 的 GPL-3.0 许可证，其中对 Wine 的修改沿用 Wine 的 LGPL-2.1-or-later。
- `launcher/src/`：**LGPL-2.1-or-later**，见 [launcher/src/LICENSE](launcher/src/LICENSE)。
