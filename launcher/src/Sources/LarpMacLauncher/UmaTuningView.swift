import AppKit
import LarpLauncherCore

/// Apple Silicon (M-series / 16 GB UMA) & VIne direct-Metal tuning view.
final class UmaTuningViewBuilder {
    static func build(state: LauncherState) -> NSView {
        let lang = state.lang
        let cfg = state.config
        let rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 18

        // Section 1: Apple Silicon UMA Core Switches
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("Apple Silicon (16 GB UMA) 统一内存调优", "Apple Silicon (16 GB UMA) Memory Tuning", lang: lang),
            subtitle: L10n.t("针对 Apple M 系列统一内存架构优化零拷贝映射、系统预留余量与 Rosetta 2 缺页开销。",
                             "Optimize zero-copy unified memory mapping, host RAM headroom, and Rosetta 2 write-watch overhead.", lang: lang)
        ))

        let inplaceSwitch = ActionSwitch(isOn: cfg.umaInplace) { on in
            state.updateConfig { $0.umaInplace = on }
        }
        let inplaceRow = formRow(
            title: L10n.t("零拷贝 UMA 原地内存 (LARP_UMA_INPLACE)", "Zero-Copy UMA In-Place Memory (LARP_UMA_INPLACE)", lang: lang),
            subtitle: L10n.t("通过 OpenExistingHeapFromAddress 直接共享主机/GPU 统一内存，避免重复拷贝。A/B 对照时可关闭 (=0)。",
                             "Share title memory directly via OpenExistingHeapFromAddress without shadow copies. Disable (=0) for A/B tests.", lang: lang),
            value: badgePill(cfg.umaInplace ? "=1" : "=0", tint: cfg.umaInplace ? .systemTeal : .secondaryLabelColor),
            control: inplaceSwitch
        )

        // Headroom Slider + Auto toggle
        let headroomLabel = textLabel(
            cfg.umaRamHeadroomAuto
                ? L10n.t("自动 (2560 MiB)", "Auto (2560 MiB)", lang: lang)
                : "\(cfg.umaRamHeadroomMB) MiB",
            font: Typo.digits,
            color: .controlAccentColor
        )
        headroomLabel.translatesAutoresizingMaskIntoConstraints = false
        headroomLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 96).isActive = true
        headroomLabel.alignment = .right

        let slider = ActionSlider(minValue: 512, maxValue: 4096, value: Double(cfg.umaRamHeadroomMB), width: 170) { val in
            let snapped = Int((val / 128.0).rounded()) * 128
            headroomLabel.stringValue = "\(snapped) MiB"
            state.updateConfig {
                $0.umaRamHeadroomAuto = false
                $0.umaRamHeadroomMB = snapped
            }
        }
        slider.isEnabled = !cfg.umaRamHeadroomAuto
        let autoBtn = ActionButton(title: L10n.t("自动", "Auto", lang: lang)) {
            state.updateConfig { $0.umaRamHeadroomAuto.toggle() }
        }
        autoBtn.setButtonType(.switch)
        autoBtn.state = cfg.umaRamHeadroomAuto ? .on : .off
        autoBtn.controlSize = .small

        let headroomControls = NSStackView(views: [autoBtn, slider, headroomLabel])
        headroomControls.orientation = .horizontal
        headroomControls.alignment = .centerY
        headroomControls.spacing = 10

        let headroomRow = formRow(
            title: L10n.t("16 GB 主机内存保留余量 (LARP_UMA_RAM_HEADROOM_MB)", "Host RAM Headroom (LARP_UMA_RAM_HEADROOM_MB)", lang: lang),
            subtitle: L10n.t("为 macOS 与系统进程保留的物理内存下限（自动默认 2560 MiB）；防换页可保持自动或调至 3072 MiB。",
                             "Reserved physical RAM headroom for macOS (auto defaults to 2560 MiB; keep Auto or raise to 3072 MiB to prevent swapping).", lang: lang),
            control: headroomControls
        )

        let faultSwitch = ActionSwitch(isOn: cfg.faultTracking) { on in
            state.updateConfig { $0.faultTracking = on }
        }
        let faultRow = formRow(
            title: L10n.t("Rosetta 2 写入监视 / 缺页保护 (LARP_FAULT_TRACKING)", "Rosetta 2 Write-Watch / Fault Tracking (LARP_FAULT_TRACKING)", lang: lang),
            subtitle: L10n.t("Apple Silicon 上默认关闭 (=0) 以避免 Rosetta 2 频繁页面保护异常；仅排查一致性问题时开启 (=1)。",
                             "Disabled (=0) by default on Apple Silicon to avoid costly Rosetta 2 page faults; enable (=1) only for diagnostics.", lang: lang),
            value: badgePill(cfg.faultTracking ? "=1" : "=0", tint: cfg.faultTracking ? .systemOrange : .systemGreen),
            control: faultSwitch
        )

        let stripeItems = DescriptorStripesMode.allCases.map { $0.title(lang: lang) }
        let stripeIdx = DescriptorStripesMode.allCases.firstIndex(of: cfg.descriptorStripes) ?? 0
        let stripePop = ActionPopUp(items: stripeItems, selectedIndex: stripeIdx) { idx in
            state.updateConfig { $0.descriptorStripes = DescriptorStripesMode.allCases[idx] }
        }
        let stripeRow = formRow(
            title: L10n.t("描述符条带锁模式 (LARP_DESCRIPTOR_STRIPES)", "Descriptor Stripe Locks (LARP_DESCRIPTOR_STRIPES)", lang: lang),
            subtitle: L10n.t("控制多线程写入描述符堆的锁粒度；模式 1 (1024 锁) 兼顾低锁竞争与仅 64 KiB/堆 内存开销。",
                             "Controls descriptor heap lock striping; mode 1 (1,024 locks) balances low contention and 64 KiB/heap RAM.", lang: lang),
            control: stripePop
        )

        let budgetField = ActionTextField(
            text: cfg.streamBudgetMB.map(String.init) ?? "",
            placeholder: L10n.t("自动 (16GB: 2560)", "Auto (16GB: 2560)", lang: lang),
            width: 135
        ) { str in
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            state.updateConfig { $0.streamBudgetMB = Int(trimmed) }
        }
        let budgetRow = formRow(
            title: L10n.t("流式显存预算 (--stream-budget)", "Streaming Budget (--stream-budget)", lang: lang),
            subtitle: L10n.t("传给 larp.exe run 的流式资源预算（MiB）；16 GB UMA 留空自动采用 2560（完整纹理为 3584）。",
                             "Streaming pool budget in MiB for `larp.exe run --stream-budget`; 16 GB UMA auto defaults to 2560 (3584 at full texture detail).", lang: lang),
            control: budgetField
        )

        let cardBudgetField = ActionTextField(
            text: cfg.cardBudgetMB.map(String.init) ?? "",
            placeholder: L10n.t("自动 (4096/4608)", "Auto (4096/4608)", lang: lang),
            width: 135
        ) { str in
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            state.updateConfig { $0.cardBudgetMB = Int(trimmed) }
        }
        let cardBudgetRow = formRow(
            title: L10n.t("总显存预算上限 (--card-budget)", "Total Card VRAM Budget (--card-budget)", lang: lang),
            subtitle: L10n.t("限制 GPU 驻留显存上限（MiB），防止 16 GB UMA 触发系统 swap 卡死；留空自动采用 4608（光追开）/ 4096（光追关）。",
                             "Caps total GPU residency budget in MiB to prevent 16 GB UMA swap freezes; auto defaults to 4608 (RT on) / 4096 (RT off).", lang: lang),
            control: cardBudgetField
        )

        let umaList = GroupedList(rows: [inplaceRow, headroomRow, faultRow, stripeRow, budgetRow, cardBudgetRow])
        rootStack.addArrangedSubview(umaList)
        umaList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Section 2: VIne Direct-Metal Layer Switches
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("VIne Direct-Metal 渲染层开关", "VIne Direct-Metal Layer Switches", lang: lang),
            subtitle: L10n.t("控制 victory_d3d12.dll 与 Wine 内存映射行为，与 run-larp-metal.sh 无缝协同。",
                             "Controls victory_d3d12.dll and Wine memory mapping behavior passed to run-larp-metal.sh.", lang: lang)
        ))

        let rtSwitch = ActionSwitch(isOn: cfg.hardwareRayTracing) { on in
            state.updateConfig { $0.hardwareRayTracing = on }
        }
        let rtRow = formRow(
            title: L10n.t("Apple 原生硬件光追 (VICTORY_D3D12_RT)", "Apple Native Hardware Ray Tracing (VICTORY_D3D12_RT)", lang: lang),
            subtitle: L10n.t("通过 Metal MTLAccelerationStructure 提供 DXR Tier 1.1 Inline RayQuery，启用真实硬件 RTGI 全局光照、光追阴影与反射。",
                             "Enables DXR Tier 1.1 Inline RayQuery via Metal MTLAccelerationStructure for real hardware RTGI, shadows, and reflections.", lang: lang),
            value: badgePill(cfg.hardwareRayTracing ? "DXR 1.1" : "OFF", tint: cfg.hardwareRayTracing ? .systemPurple : .secondaryLabelColor),
            control: rtSwitch
        )

        let placementSwitch = ActionSwitch(isOn: cfg.victoryPlacementHeaps) { on in
            state.updateConfig { $0.victoryPlacementHeaps = on }
        }
        let placementRow = formRow(
            title: L10n.t("Metal 堆纹理别名复用 (VICTORY_D3D12_PLACEMENT_HEAPS)", "Metal Placement Heap Aliasing (VICTORY_D3D12_PLACEMENT_HEAPS)", lang: lang),
            subtitle: L10n.t("将 D3D12 别名池纹理映射到原生 MTLHeap，显著削减 1.4–2.0 GB 显存占用（16 GB UMA 推荐开启 =1）。",
                             "Maps aliased D3D12 pool textures onto native MTLHeaps, cutting 1.4–2.0 GB of VRAM (recommended =1 on 16 GB UMA).", lang: lang),
            value: badgePill(cfg.victoryPlacementHeaps ? "=1" : "=0", tint: cfg.victoryPlacementHeaps ? .systemTeal : .secondaryLabelColor),
            control: placementSwitch
        )

        let aliasSwitch = ActionSwitch(isOn: cfg.victoryWritableAlias) { on in
            state.updateConfig { $0.victoryWritableAlias = on }
        }
        let aliasRow = formRow(
            title: "VICTORY_D3D12_WRITABLE_ALIAS",
            subtitle: L10n.t("启用 mach_vm_remap 可写别名，让 GPU 写入直达受监视的游戏内存页（推荐开启 =1）。",
                             "Use mach_vm_remap writable aliases so GPU writes land in guarded title pages (recommended =1).", lang: lang),
            control: aliasSwitch
        )

        let copyItems = CopyEncodersMode.allCases.map { $0.title(lang: lang) }
        let copyIdx = CopyEncodersMode.allCases.firstIndex(of: cfg.victoryCopyEncoders) ?? 0
        let copyPop = ActionPopUp(items: copyItems, selectedIndex: copyIdx) { idx in
            state.updateConfig { $0.victoryCopyEncoders = CopyEncodersMode.allCases[idx] }
        }
        let copyRow = formRow(
            title: "VICTORY_D3D12_COPY_ENCODERS",
            subtitle: L10n.t("在无冲突屏障间合并连续 Blit 复制编码器，显著降低 Metal 命令编码开销。",
                             "Coalesce consecutive blit copy encoders across non-aliasing barriers to cut Metal encoding overhead.", lang: lang),
            control: copyPop
        )

        let orderItems = EncoderOrderMode.allCases.map { $0.title(lang: lang) }
        let orderIdx = EncoderOrderMode.allCases.firstIndex(of: cfg.victoryEncoderOrder) ?? 0
        let orderPop = ActionPopUp(items: orderItems, selectedIndex: orderIdx) { idx in
            state.updateConfig { $0.victoryEncoderOrder = EncoderOrderMode.allCases[idx] }
        }
        let orderRow = formRow(
            title: "VICTORY_D3D12_ENCODER_ORDER",
            subtitle: L10n.t("控制 Metal 编码器栅栏顺序；Apple Silicon 上保持 chain 可杜绝通道竞争花屏与 GPU 超时。",
                             "Controls Metal encoder fence ordering; keep `chain` on Apple Silicon to prevent race artifacts and GPU timeouts.", lang: lang),
            control: orderPop
        )

        let ambientItems = AmbientLightMode.allCases.map { $0.title(lang: lang) }
        let ambientIdx = AmbientLightMode.allCases.firstIndex(of: cfg.ambientLightMode) ?? 0
        let ambientPop = ActionPopUp(items: ambientItems, selectedIndex: ambientIdx) { idx in
            state.updateConfig { $0.ambientLightMode = AmbientLightMode.allCases[idx] }
        }
        let ambientRow = formRow(
            title: L10n.t("间接环境光补偿 (LARP_AMBIENT)", "Indirect Ambient GI Fallback (LARP_AMBIENT)", lang: lang),
            subtitle: L10n.t("auto 模式下硬件光追开启时自动关闭兜底以呈现真实 RTGI；硬件光追关闭时自动启用天空球环境光防止暗部死黑。",
                             "In auto mode, automatically stays off when Hardware RT is active for real RTGI, and enables sky-dome fallback when RT is off.", lang: lang),
            control: ambientPop
        )

        let sparseSwitch = ActionSwitch(isOn: cfg.wineNoSparse) { on in
            state.updateConfig { $0.wineNoSparse = on }
        }
        let sparseRow = formRow(
            title: "LARP_WINE_NO_SPARSE",
            subtitle: L10n.t("关闭稀疏/平铺保留缓冲区，改为整块分配以规避 Wine 下的虚拟地址映射异常（推荐 =1）。",
                             "Allocate geometry/RT pools as whole resources instead of sparse tiled buffers under Wine (recommended =1).", lang: lang),
            control: sparseSwitch
        )

        let agilitySwitch = ActionSwitch(isOn: cfg.larpAgilityDisabled) { on in
            state.updateConfig { $0.larpAgilityDisabled = on }
        }
        let agilityRow = formRow(
            title: "LARP_AGILITY=0",
            subtitle: L10n.t("跳过微软 Agility SDK D3D12Core.dll，强制使用 VIne Metal 覆盖层（注：run-larp-metal.sh 当前也会强制设置 =0）。",
                             "Bypass Microsoft Agility SDK D3D12Core.dll and route directly to VIne's Metal overlay.", lang: lang),
            control: agilitySwitch
        )

        let metalList = GroupedList(rows: [rtRow, placementRow, aliasRow, copyRow, orderRow, ambientRow, sparseRow, agilityRow])
        rootStack.addArrangedSubview(metalList)
        metalList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Section 3: Display, Frame Rate & Profiling HUD
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("画面分辨率、帧率与性能剖析 HUD", "Display, Frame Rate & Profiling HUD", lang: lang),
            subtitle: L10n.t("调整输出分辨率、纹理细节以及供 frame_report.py 使用的 GPU 耗时遥测开关。",
                             "Configure startup resolution, texture mip bias, and GPU timing telemetry for frame_report.py.", lang: lang)
        ))

        let resItems = ResolutionPreset.allCases.map { $0.title(lang: lang) }
        let resPop = ActionPopUp(items: resItems, selectedIndex: ResolutionPreset.allCases.firstIndex(of: cfg.resolution) ?? 0) { idx in
            state.updateConfig { $0.resolution = ResolutionPreset.allCases[idx] }
        }
        let resRow = formRow(
            title: L10n.t("输出分辨率 (LARP_RESOLUTION)", "Output Resolution (LARP_RESOLUTION)", lang: lang),
            subtitle: L10n.t("16 GB 机器推荐 1080p 或 936p。", "1080p or 936p recommended for 16 GB UMA.", lang: lang),
            control: resPop
        )

        let dispItems = DisplayMode.allCases.map { $0.title(lang: lang) }
        let dispPop = ActionPopUp(items: dispItems, selectedIndex: DisplayMode.allCases.firstIndex(of: cfg.displayMode) ?? 0) { idx in
            state.updateConfig { $0.displayMode = DisplayMode.allCases[idx] }
        }
        let dispRow = formRow(
            title: L10n.t("显示模式 (LARP_DISPLAY_MODE)", "Display Mode (LARP_DISPLAY_MODE)", lang: lang),
            control: dispPop
        )

        let fpsField = ActionTextField(text: cfg.frameRateCap, placeholder: L10n.t("默认 / 30 / 40 / 60", "Auto / 30 / 40 / 60", lang: lang), width: 130) { val in
            state.updateConfig { $0.frameRateCap = val }
        }
        let fpsRow = formRow(
            title: L10n.t("帧率上限 (LARP_FRAME_RATE)", "Frame Rate Cap (LARP_FRAME_RATE)", lang: lang),
            subtitle: L10n.t("留空使用游戏默认，可填 30 / 40 / 60 等整数。", "Leave blank for title default, or enter 30 / 40 / 60.", lang: lang),
            control: fpsField
        )

        let texItems = TextureDetailLevel.allCases.map { $0.title(lang: lang) }
        let texPop = ActionPopUp(items: texItems, selectedIndex: TextureDetailLevel.allCases.firstIndex(of: cfg.textureDetail) ?? 0) { idx in
            state.updateConfig { $0.textureDetail = TextureDetailLevel.allCases[idx] }
        }
        let texRow = formRow(
            title: L10n.t("流式纹理细节 (LARP_TEXTURE_DETAIL)", "Streamed Texture Detail (LARP_TEXTURE_DETAIL)", lang: lang),
            subtitle: L10n.t("内存吃紧时降低 1–2 档纹理显著减少显存占用。", "Lower by 1–2 mip levels to significantly reduce VRAM pressure.", lang: lang),
            control: texPop
        )

        let overlayItems = PerfOverlayMode.allCases.map { $0.title(lang: lang) }
        let overlayPop = ActionPopUp(items: overlayItems, selectedIndex: PerfOverlayMode.allCases.firstIndex(of: cfg.perfOverlay) ?? 0) { idx in
            state.updateConfig { $0.perfOverlay = PerfOverlayMode.allCases[idx] }
        }
        let overlayRow = formRow(
            title: L10n.t("F9 性能叠加层 (LARP_PERF_OVERLAY)", "F9 Performance Overlay (LARP_PERF_OVERLAY)", lang: lang),
            control: overlayPop
        )

        let cardTimesRow = formRow(
            title: L10n.t("GPU 队列细分计时 (LARP_CARD_TIMES)", "GPU Queue Breakdown (LARP_CARD_TIMES)", lang: lang),
            subtitle: L10n.t("在日志中输出显卡队列、Copy 等待与 BVH 耗时，frame_report.py 可自动解析。",
                             "Logs GPU queue, copy wait, and BVH timings for frame_report.py analysis.", lang: lang),
            control: ActionSwitch(isOn: cfg.cardTimes) { on in state.updateConfig { $0.cardTimes = on } }
        )

        let metalHudRow = formRow(
            title: L10n.t("Apple Metal 性能浮窗 (MTL_HUD_ENABLED)", "Apple Metal Performance HUD (MTL_HUD_ENABLED)", lang: lang),
            subtitle: L10n.t("开启 macOS 原生右上角 Metal FPS / 帧时间 / 显存浮窗。",
                             "Enables macOS native Metal Performance HUD overlay (FPS, frame time, memory).", lang: lang),
            control: ActionSwitch(isOn: cfg.metalHUD) { on in state.updateConfig { $0.metalHUD = on } }
        )

        let skipIntroRow = formRow(
            title: L10n.t("跳过开场动画 (LARP_SKIP_INTRO)", "Skip Intro Movie (LARP_SKIP_INTRO)", lang: lang),
            control: ActionSwitch(isOn: cfg.skipIntro) { on in state.updateConfig { $0.skipIntro = on } }
        )

        let displayList = GroupedList(rows: [resRow, dispRow, fpsRow, texRow, overlayRow, cardTimesRow, metalHudRow, skipIntroRow])
        rootStack.addArrangedSubview(displayList)
        displayList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        return rootStack
    }
}
