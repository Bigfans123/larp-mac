import Foundation

/// Target Xbox console profile passed via `--console`.
public enum ConsoleModel: String, Codable, CaseIterable, Sendable {
    case seriesS = "series-s"
    case seriesX = "series-x"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .seriesS:
            return L10n.t("Xbox Series S（16 GB 统一内存推荐）", "Xbox Series S (Recommended for 16 GB UMA)", lang: lang)
        case .seriesX:
            return L10n.t("Xbox Series X（高显存需求）", "Xbox Series X (Higher Memory Demand)", lang: lang)
        }
    }

    public var shortTitle: String {
        switch self {
        case .seriesS: return "Xbox Series S"
        case .seriesX: return "Xbox Series X"
        }
    }
}

/// Runtime build variant selected when invoking `run-larp-metal.sh`.
public enum LarpBuildVariant: String, Codable, CaseIterable, Sendable {
    case umaOptimized = "uma-optimized"
    case official = "official"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .umaOptimized:
            return L10n.t("UMA 深度优化版（默认）", "UMA-Optimized Build (Default)", lang: lang)
        case .official:
            return L10n.t("官方 v1.2.3 对照版 (--official)", "Official v1.2.3 Baseline (--official)", lang: lang)
        }
    }

    public func shortBadge(lang: AppLanguage) -> String {
        switch self {
        case .umaOptimized: return L10n.t("UMA 优化版", "UMA Build", lang: lang)
        case .official: return L10n.t("官方 v1.2.3", "Official v1.2.3", lang: lang)
        }
    }
}

/// `LARP_DESCRIPTOR_STRIPES` lock striping mode.
public enum DescriptorStripesMode: Int, Codable, CaseIterable, Sendable {
    case standard64 = 0
    case striped1024 = 1
    case striped16384 = 2

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .standard64:
            return L10n.t("0 · 标准 64 锁（最低内存）", "0 · Standard 64 locks (Lowest RAM)", lang: lang)
        case .striped1024:
            return L10n.t("1 · 哈希条带 1024 锁（64 KiB/堆，推荐）", "1 · Hashed 1,024 locks (64 KiB/heap, Recommended)", lang: lang)
        case .striped16384:
            return L10n.t("2 · 哈希条带 16384 锁（1 MiB/堆）", "2 · Hashed 16,384 locks (1 MiB/heap)", lang: lang)
        }
    }
}

/// `VICTORY_D3D12_COPY_ENCODERS` mode.
public enum CopyEncodersMode: String, Codable, CaseIterable, Sendable {
    case merge = "merge"
    case off = "off"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .merge: return L10n.t("merge · 合并连续 Blit 编码器（推荐）", "merge · Coalesce Blit Encoders (Recommended)", lang: lang)
        case .off: return L10n.t("off · 禁用合并（调试对比）", "off · Disable Merging (Debug)", lang: lang)
        }
    }
}

/// `VICTORY_D3D12_ENCODER_ORDER` GPU encoder ordering mode.
public enum EncoderOrderMode: String, Codable, CaseIterable, Sendable {
    case chain = "chain"
    case d3d12 = "d3d12"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .chain: return L10n.t("chain · 严格串行栅栏（零花屏推荐）", "chain · Strict Serial Fences (Zero Glitches, Recommended)", lang: lang)
        case .d3d12: return L10n.t("d3d12 · 屏障重叠调度（实验）", "d3d12 · Barrier-Overlapped Encoders (Experimental)", lang: lang)
        }
    }
}

/// `LARP_AMBIENT` indirect-light stand-in for hosts without hardware DXR Tier 1.1.
public enum AmbientLightMode: String, Codable, CaseIterable, Sendable {
    case auto = "auto"
    case skyDome = "1"
    case estimate = "estimate"
    case off = "0"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("auto · 自动（硬件光追关闭时自动兜底，推荐）", "auto · Auto (Fallback only when Hardware RT is off, Recommended)", lang: lang)
        case .skyDome: return L10n.t("1 · 强制天空球自适应环境光", "1 · Force Sky-Dome Adaptive Ambient", lang: lang)
        case .estimate: return L10n.t("estimate · 屏幕空间估算（高 GPU 负载）", "estimate · Screen-Space Radiance (Heavy GPU Load)", lang: lang)
        case .off: return L10n.t("0 · 关闭（仅保留原版直接光照）", "0 · Off (Direct Lighting Only)", lang: lang)
        }
    }
}

/// `LARP_UPSCALER` backend including Apple MetalFX modes landed in `larp-gpu/src/metalfx.rs`.
public enum UpscalerBackend: String, Codable, CaseIterable, Sendable {
    case auto = ""
    case metalfx = "metalfx"
    case metalfxTemporal = "metalfx-temporal"
    case metalfxSpatial = "metalfx-spatial"
    case fsr = "fsr"
    case dlss = "dlss"
    case dittosr = "dittosr"
    case off = "off"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动选择（优先就绪后端）", "Auto (First Ready Backend)", lang: lang)
        case .metalfx: return L10n.t("Apple MetalFX（自动时域优先）", "Apple MetalFX (Auto Temporal-First)", lang: lang)
        case .metalfxTemporal: return L10n.t("Apple MetalFX 时域超分 (Temporal)", "Apple MetalFX Temporal", lang: lang)
        case .metalfxSpatial: return L10n.t("Apple MetalFX 空间超分 (Spatial)", "Apple MetalFX Spatial", lang: lang)
        case .fsr: return "AMD FSR"
        case .dlss: return "NVIDIA DLSS"
        case .dittosr: return "DittoSR"
        case .off: return L10n.t("关闭（使用游戏原生抗锯齿）", "Off (Title Native)", lang: lang)
        }
    }
}

/// `LARP_UPSCALER_SCALE` render resolution ratio presets.
public enum UpscalerQuality: String, Codable, CaseIterable, Sendable {
    case titleDefault = ""
    case native = "native"
    case ultraQuality = "ultra quality"
    case quality = "quality"
    case balanced = "balanced"
    case performance = "performance"
    case ultraPerformance = "ultra performance"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .titleDefault: return L10n.t("默认（跟随配置）", "Default (Follow Config)", lang: lang)
        case .native: return L10n.t("原生分辨率 (1.00x)", "Native (1.00x)", lang: lang)
        case .ultraQuality: return L10n.t("超高画质 Ultra Quality (0.77x)", "Ultra Quality (0.77x)", lang: lang)
        case .quality: return L10n.t("画质优先 Quality (0.67x)", "Quality (0.67x)", lang: lang)
        case .balanced: return L10n.t("均衡 Balanced (0.58x)", "Balanced (0.58x)", lang: lang)
        case .performance: return L10n.t("性能优先 Performance (0.50x)", "Performance (0.50x)", lang: lang)
        case .ultraPerformance: return L10n.t("极限性能 Ultra Performance (0.33x)", "Ultra Performance (0.33x)", lang: lang)
        }
    }
}

/// `LARP_FRAME_GENERATOR` backend.
public enum FrameGeneratorBackend: String, Codable, CaseIterable, Sendable {
    case auto = ""
    case metalfx = "metalfx"
    case mvfg = "mvfg"
    case fsr = "fsr"
    case dlss = "dlss"
    case ditto = "ditto"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("自动", "Auto", lang: lang)
        case .metalfx: return L10n.t("Apple MetalFX 插帧", "Apple MetalFX Frame Interpolation", lang: lang)
        case .mvfg: return L10n.t("MVFG（通用运动矢量插帧）", "MVFG (Generic Motion-Vector FG)", lang: lang)
        case .fsr: return "AMD FSR FG"
        case .dlss: return "NVIDIA DLSS-G"
        case .ditto: return "DittoSR FG"
        }
    }
}

/// `LARP_FRAME_GENERATION` multiplier.
public enum FrameGenerationMultiplier: String, Codable, CaseIterable, Sendable {
    case off = "off"
    case x2 = "2x"
    case x3 = "3x"
    case x4 = "4x"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .off: return L10n.t("关闭", "Off", lang: lang)
        case .x2: return "2x"
        case .x3: return "3x"
        case .x4: return "4x"
        }
    }

    /// Clamp multiplier to what `generator` actually supports (MetalFX / FSR / DittoSR max 2x).
    public func clamped(for generator: FrameGeneratorBackend) -> FrameGenerationMultiplier {
        switch generator {
        case .metalfx, .fsr, .ditto:
            switch self {
            case .off: return .off
            case .x2, .x3, .x4: return .x2
            }
        case .auto, .mvfg, .dlss:
            return self
        }
    }
}

/// `LARP_PERF_OVERLAY` startup F9 performance HUD mode.
public enum PerfOverlayMode: String, Codable, CaseIterable, Sendable {
    case off = "0"
    case mini = "mini"
    case medium = "1"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .off: return L10n.t("关闭（游戏中仍可按 F9 切换）", "Off (Toggle with F9 in game)", lang: lang)
        case .mini: return L10n.t("精简面板 (mini)", "Mini Panel (mini)", lang: lang)
        case .medium: return L10n.t("完整面板 (medium / F9)", "Medium Panel (F9 HUD)", lang: lang)
        }
    }
}

/// `LARP_RESOLUTION` output preset.
public enum ResolutionPreset: String, Codable, CaseIterable, Sendable {
    case titleDefault = ""
    case p720 = "720p"
    case p936 = "936p"
    case p1080 = "1080p"
    case p1440 = "1440p"
    case p2160 = "2160p"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .titleDefault: return L10n.t("默认（跟随主机型号）", "Title Default", lang: lang)
        case .p720: return "720p (1280×720)"
        case .p936: return L10n.t("936p (1664×936 · 省显存)", "936p (1664×936 · Low VRAM)", lang: lang)
        case .p1080: return L10n.t("1080p (1920×1080 · 16 GB 推荐)", "1080p (1920×1080 · 16 GB Recommended)", lang: lang)
        case .p1440: return "1440p (2560×1440)"
        case .p2160: return "4K / 2160p (3840×2160)"
        }
    }
}

/// `LARP_DISPLAY_MODE` window mode.
public enum DisplayMode: String, Codable, CaseIterable, Sendable {
    case windowed = "windowed"
    case borderless = "borderless"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .windowed: return L10n.t("窗口模式 (windowed)", "Windowed", lang: lang)
        case .borderless: return L10n.t("无边框全屏 (borderless)", "Borderless Fullscreen", lang: lang)
        }
    }
}

/// `LARP_TEXTURE_DETAIL` mip bias level.
public enum TextureDetailLevel: String, Codable, CaseIterable, Sendable {
    case full = "0"
    case oneLevelDown = "1"
    case twoLevelsDown = "2"

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .full: return L10n.t("完整画质 (0)", "Full (0)", lang: lang)
        case .oneLevelDown: return L10n.t("降低 1 档纹理（省显存）", "1 Level Down (Lower VRAM)", lang: lang)
        case .twoLevelsDown: return L10n.t("降低 2 档纹理（极限省显存）", "2 Levels Down (Lowest VRAM)", lang: lang)
        }
    }
}

/// Editable custom environment variable entry for MetalFX or experimental overrides.
public struct CustomEnvEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var key: String
    public var value: String
    public var enabled: Bool

    public init(id: UUID = UUID(), key: String, value: String, enabled: Bool = true) {
        self.id = id
        self.key = key
        self.value = value
        self.enabled = enabled
    }
}

/// One-click tuning presets tailored for Apple Silicon 16 GB UMA.
public enum LauncherPreset: String, CaseIterable, Sendable {
    case balanced16GB
    case lowVramSafe
    case profiling
    case officialBaseline

    public func title(lang: AppLanguage) -> String {
        switch self {
        case .balanced16GB: return L10n.t("16 GB / 1080p 推荐平衡", "16 GB / 1080p Balanced", lang: lang)
        case .lowVramSafe: return L10n.t("低显存安全模式（Series S）", "Low-VRAM Safe (Series S)", lang: lang)
        case .profiling: return L10n.t("性能剖析模式（F9 HUD + CARD_TIMES）", "Profiling (F9 HUD + CARD_TIMES)", lang: lang)
        case .officialBaseline: return L10n.t("官方原版 A/B 对照", "Official v1.2.3 A/B Baseline", lang: lang)
        }
    }

    public func subtitle(lang: AppLanguage) -> String {
        switch self {
        case .balanced16GB:
            return L10n.t("Series S · 2560/4608 MiB 预算 · 2560 MiB 余量 · MetalFX 性能 + 2x 插帧 · 降 1 档纹理",
                          "Series S · 2560/4608 MiB Budgets · 2560 MiB Headroom · MetalFX Perf + 2x FG · -1 Texture", lang: lang)
        case .lowVramSafe:
            return L10n.t("Series S · 2560/4096 MiB 预算 · 3072 MiB 余量 · 936p · 关闭光追 · 防换页",
                          "Series S · 2560/4096 MiB Budgets · 3072 MiB Headroom · 936p · RT Off · Anti-Swap", lang: lang)
        case .profiling:
            return L10n.t("开启 F9 HUD + LARP_CARD_TIMES=1 + Metal HUD，适配 frame_report.py",
                          "Enables F9 HUD + LARP_CARD_TIMES=1 + Metal HUD for frame_report.py", lang: lang)
        case .officialBaseline:
            return L10n.t("使用 --official 官方 MSVC v1.2.3 · 关闭 UMA 优化 · 便于 A/B 对比",
                          "Uses --official stock v1.2.3 · UMA In-Place off · Clean A/B comparison", lang: lang)
        }
    }

    public var symbolName: String {
        switch self {
        case .balanced16GB: return "sparkles"
        case .lowVramSafe: return "shield.lefthalf.filled"
        case .profiling: return "gauge.with.dots.needle.67percent"
        case .officialBaseline: return "arrow.left.arrow.right"
        }
    }
}

/// Complete launcher configuration persisted in the project folder (`$LARP_MAC_ROOT/launcher/config.json`).
public struct LauncherConfig: Codable, Equatable, Sendable {
    public var schemaVersion: Int = 1
    public var language: AppLanguage = .zhHans

    // Workspace root (always external drive by default)
    public var larpMacRoot: String = LarpPaths.defaultRoot

    // Game selection (user's legally owned local files only)
    public var gameDirectory: String = ""
    public var gameExecutable: String = ""

    // Console & Build selection
    public var consoleModel: ConsoleModel = .seriesS
    public var buildVariant: LarpBuildVariant = .umaOptimized
    public var streamBudgetMB: Int? = nil
    public var cardBudgetMB: Int? = nil

    // Apple Silicon / 16 GB UMA Tuning
    public var umaInplace: Bool = true
    /// `true` lets `larp` use its built-in 16 GB UMA headroom (2560 MiB); otherwise explicit MiB.
    public var umaRamHeadroomAuto: Bool = true
    public var umaRamHeadroomMB: Int = 2560
    public var faultTracking: Bool = false
    public var descriptorStripes: DescriptorStripesMode = .striped1024

    // VIne Direct-Metal Layer Switches
    public var hardwareRayTracing: Bool = true
    public var rtPositionsPoolMB: Int = 192
    public var victoryPlacementHeaps: Bool = true
    public var victoryWritableAlias: Bool = true
    public var victoryCopyEncoders: CopyEncodersMode = .merge
    public var victoryEncoderOrder: EncoderOrderMode = .chain
    public var ambientLightMode: AmbientLightMode = .auto
    public var wineNoSparse: Bool = true
    public var larpAgilityDisabled: Bool = true

    // Display, HUD & Telemetry
    public var resolution: ResolutionPreset = .p1080
    public var displayMode: DisplayMode = .windowed
    /// Empty means title default; otherwise e.g. "30", "40", "60".
    public var frameRateCap: String = ""
    public var textureDetail: TextureDetailLevel = .oneLevelDown
    public var skipIntro: Bool = false
    public var perfOverlay: PerfOverlayMode = .off
    public var cardTimes: Bool = false
    public var metalHUD: Bool = false
    public var larpGameLanguage: String = "auto"

    // Apple MetalFX Upscaling & Frame Generation
    public var upscaler: UpscalerBackend = .metalfx
    public var upscalerQuality: UpscalerQuality = .performance
    public var sharpeningEnabled: Bool = false
    public var sharpeningAmount: Double = 0.3
    public var frameGenerator: FrameGeneratorBackend = .metalfx
    public var frameGeneration: FrameGenerationMultiplier = .x2
    public var fgHudless: Bool = true
    public var fgPaceMade: Bool = true

    // Custom environment variable overrides (for future MetalFX/VIne flags)
    public var customEnv: [CustomEnvEntry] = []

    public init() {}

    /// Backward-compatible JSON decoding so existing `config.json` files keep user paths
    /// and cleanly pick up defaults for newly added settings.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = LauncherConfig()
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? d.schemaVersion
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? d.language
        larpMacRoot = try c.decodeIfPresent(String.self, forKey: .larpMacRoot) ?? d.larpMacRoot
        gameDirectory = try c.decodeIfPresent(String.self, forKey: .gameDirectory) ?? d.gameDirectory
        gameExecutable = try c.decodeIfPresent(String.self, forKey: .gameExecutable) ?? d.gameExecutable
        consoleModel = try c.decodeIfPresent(ConsoleModel.self, forKey: .consoleModel) ?? d.consoleModel
        buildVariant = try c.decodeIfPresent(LarpBuildVariant.self, forKey: .buildVariant) ?? d.buildVariant
        streamBudgetMB = try c.decodeIfPresent(Int.self, forKey: .streamBudgetMB)
        cardBudgetMB = try c.decodeIfPresent(Int.self, forKey: .cardBudgetMB)
        umaInplace = try c.decodeIfPresent(Bool.self, forKey: .umaInplace) ?? d.umaInplace
        umaRamHeadroomAuto = try c.decodeIfPresent(Bool.self, forKey: .umaRamHeadroomAuto) ?? d.umaRamHeadroomAuto
        umaRamHeadroomMB = try c.decodeIfPresent(Int.self, forKey: .umaRamHeadroomMB) ?? d.umaRamHeadroomMB
        faultTracking = try c.decodeIfPresent(Bool.self, forKey: .faultTracking) ?? d.faultTracking
        descriptorStripes = try c.decodeIfPresent(DescriptorStripesMode.self, forKey: .descriptorStripes) ?? d.descriptorStripes
        hardwareRayTracing = try c.decodeIfPresent(Bool.self, forKey: .hardwareRayTracing) ?? d.hardwareRayTracing
        rtPositionsPoolMB = try c.decodeIfPresent(Int.self, forKey: .rtPositionsPoolMB) ?? d.rtPositionsPoolMB
        victoryPlacementHeaps = try c.decodeIfPresent(Bool.self, forKey: .victoryPlacementHeaps) ?? d.victoryPlacementHeaps
        victoryWritableAlias = try c.decodeIfPresent(Bool.self, forKey: .victoryWritableAlias) ?? d.victoryWritableAlias
        victoryCopyEncoders = try c.decodeIfPresent(CopyEncodersMode.self, forKey: .victoryCopyEncoders) ?? d.victoryCopyEncoders
        victoryEncoderOrder = try c.decodeIfPresent(EncoderOrderMode.self, forKey: .victoryEncoderOrder) ?? d.victoryEncoderOrder
        ambientLightMode = try c.decodeIfPresent(AmbientLightMode.self, forKey: .ambientLightMode) ?? d.ambientLightMode
        wineNoSparse = try c.decodeIfPresent(Bool.self, forKey: .wineNoSparse) ?? d.wineNoSparse
        larpAgilityDisabled = try c.decodeIfPresent(Bool.self, forKey: .larpAgilityDisabled) ?? d.larpAgilityDisabled
        resolution = try c.decodeIfPresent(ResolutionPreset.self, forKey: .resolution) ?? d.resolution
        displayMode = try c.decodeIfPresent(DisplayMode.self, forKey: .displayMode) ?? d.displayMode
        frameRateCap = try c.decodeIfPresent(String.self, forKey: .frameRateCap) ?? d.frameRateCap
        textureDetail = try c.decodeIfPresent(TextureDetailLevel.self, forKey: .textureDetail) ?? d.textureDetail
        skipIntro = try c.decodeIfPresent(Bool.self, forKey: .skipIntro) ?? d.skipIntro
        perfOverlay = try c.decodeIfPresent(PerfOverlayMode.self, forKey: .perfOverlay) ?? d.perfOverlay
        cardTimes = try c.decodeIfPresent(Bool.self, forKey: .cardTimes) ?? d.cardTimes
        metalHUD = try c.decodeIfPresent(Bool.self, forKey: .metalHUD) ?? d.metalHUD
        larpGameLanguage = try c.decodeIfPresent(String.self, forKey: .larpGameLanguage) ?? d.larpGameLanguage
        upscaler = try c.decodeIfPresent(UpscalerBackend.self, forKey: .upscaler) ?? d.upscaler
        upscalerQuality = try c.decodeIfPresent(UpscalerQuality.self, forKey: .upscalerQuality) ?? d.upscalerQuality
        sharpeningEnabled = try c.decodeIfPresent(Bool.self, forKey: .sharpeningEnabled) ?? d.sharpeningEnabled
        sharpeningAmount = try c.decodeIfPresent(Double.self, forKey: .sharpeningAmount) ?? d.sharpeningAmount
        frameGenerator = try c.decodeIfPresent(FrameGeneratorBackend.self, forKey: .frameGenerator) ?? d.frameGenerator
        frameGeneration = try c.decodeIfPresent(FrameGenerationMultiplier.self, forKey: .frameGeneration) ?? d.frameGeneration
        fgHudless = try c.decodeIfPresent(Bool.self, forKey: .fgHudless) ?? d.fgHudless
        fgPaceMade = try c.decodeIfPresent(Bool.self, forKey: .fgPaceMade) ?? d.fgPaceMade
        customEnv = try c.decodeIfPresent([CustomEnvEntry].self, forKey: .customEnv) ?? d.customEnv
    }

    /// Apply one of the 4 built-in presets while preserving the user's game paths, root, language, and custom env.
    public mutating func apply(preset: LauncherPreset) {
        switch preset {
        case .balanced16GB:
            consoleModel = .seriesS
            buildVariant = .umaOptimized
            streamBudgetMB = nil
            cardBudgetMB = nil
            umaInplace = true
            umaRamHeadroomAuto = true
            umaRamHeadroomMB = 2560
            faultTracking = false
            descriptorStripes = .striped1024
            hardwareRayTracing = true
            rtPositionsPoolMB = 192
            victoryPlacementHeaps = true
            victoryWritableAlias = true
            victoryCopyEncoders = .merge
            victoryEncoderOrder = .chain
            ambientLightMode = .auto
            wineNoSparse = true
            larpAgilityDisabled = true
            resolution = .p1080
            textureDetail = .oneLevelDown
            upscaler = .metalfx
            upscalerQuality = .performance
            frameGenerator = .metalfx
            frameGeneration = .x2
            perfOverlay = .off
            cardTimes = false
            metalHUD = false

        case .lowVramSafe:
            consoleModel = .seriesS
            buildVariant = .umaOptimized
            streamBudgetMB = 2560
            cardBudgetMB = 4096
            umaInplace = true
            umaRamHeadroomAuto = false
            umaRamHeadroomMB = 3072
            faultTracking = false
            descriptorStripes = .standard64
            hardwareRayTracing = false
            rtPositionsPoolMB = 192
            victoryPlacementHeaps = true
            victoryWritableAlias = true
            victoryCopyEncoders = .merge
            victoryEncoderOrder = .chain
            ambientLightMode = .skyDome
            wineNoSparse = true
            larpAgilityDisabled = true
            resolution = .p936
            textureDetail = .oneLevelDown
            upscaler = .metalfx
            upscalerQuality = .performance
            frameGenerator = .metalfx
            frameGeneration = .off
            perfOverlay = .off
            cardTimes = false
            metalHUD = false

        case .profiling:
            consoleModel = .seriesS
            buildVariant = .umaOptimized
            streamBudgetMB = nil
            cardBudgetMB = nil
            umaInplace = true
            umaRamHeadroomAuto = true
            umaRamHeadroomMB = 2560
            faultTracking = false
            descriptorStripes = .striped1024
            hardwareRayTracing = true
            rtPositionsPoolMB = 192
            victoryPlacementHeaps = true
            victoryWritableAlias = true
            victoryCopyEncoders = .merge
            victoryEncoderOrder = .chain
            ambientLightMode = .auto
            wineNoSparse = true
            larpAgilityDisabled = true
            resolution = .p1080
            textureDetail = .oneLevelDown
            upscaler = .metalfx
            upscalerQuality = .performance
            frameGenerator = .metalfx
            frameGeneration = .x2
            perfOverlay = .medium
            cardTimes = true
            metalHUD = true

        case .officialBaseline:
            consoleModel = .seriesS
            buildVariant = .official
            streamBudgetMB = nil
            cardBudgetMB = nil
            umaInplace = false
            umaRamHeadroomAuto = true
            umaRamHeadroomMB = 2048
            faultTracking = true
            descriptorStripes = .standard64
            hardwareRayTracing = false
            rtPositionsPoolMB = 192
            victoryPlacementHeaps = false
            victoryWritableAlias = true
            victoryCopyEncoders = .merge
            victoryEncoderOrder = .chain
            ambientLightMode = .off
            wineNoSparse = true
            larpAgilityDisabled = true
            resolution = .p1080
            textureDetail = .full
            upscaler = .off
            upscalerQuality = .titleDefault
            frameGenerator = .auto
            frameGeneration = .off
            perfOverlay = .medium
            cardTimes = true
            metalHUD = false
        }
    }

    public static func load(from url: URL = LarpPaths.configURL()) -> LauncherConfig {
        guard let data = try? Data(contentsOf: url) else {
            return LauncherConfig()
        }
        let decoder = JSONDecoder()
        return (try? decoder.decode(LauncherConfig.self, from: data)) ?? LauncherConfig()
    }

    public func save(to url: URL = LarpPaths.configURL()) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }
}

/// Canonical paths for `larp-mac` and its launcher.
public enum LarpPaths {
    /// `LARP_MAC_ROOT` if set, else the nearest folder above this program that
    /// holds `run-larp-metal.sh`, else `~/larp-mac`.
    public static let defaultRoot: String = {
        if let root = ProcessInfo.processInfo.environment["LARP_MAC_ROOT"], !root.isEmpty { return root }
        var dir = Bundle.main.bundleURL.resolvingSymlinksInPath()
        while dir.path != "/" {
            if FileManager.default.fileExists(atPath: dir.appendingPathComponent("run-larp-metal.sh").path) {
                return dir.path
            }
            dir.deleteLastPathComponent()
        }
        return NSHomeDirectory() + "/larp-mac"
    }()

    public static func rootURL(_ root: String = defaultRoot) -> URL {
        URL(fileURLWithPath: root, isDirectory: true)
    }

    public static func launcherDir(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("launcher", isDirectory: true)
    }

    public static func configURL(_ root: String = defaultRoot) -> URL {
        launcherDir(root).appendingPathComponent("config.json")
    }

    public static func logsDir(_ root: String = defaultRoot) -> URL {
        launcherDir(root).appendingPathComponent("logs", isDirectory: true)
    }

    public static func reportsDir(_ root: String = defaultRoot) -> URL {
        logsDir(root).appendingPathComponent("reports", isDirectory: true)
    }

    public static func runScriptURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("run-larp-metal.sh")
    }

    public static func wineBinaryURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("repos/VIne/target/wine-cx/bin/wine")
    }

    public static func wineserverBinaryURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("repos/VIne/target/wine-cx/bin/wineserver")
    }

    public static func winePrefixURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("runtime/wineprefix-larp", isDirectory: true)
    }

    public static func builtLarpExeURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("repos/larp/target/x86_64-pc-windows-gnullvm/release/larp.exe")
    }

    public static func officialLarpExeURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("runtime/larp/Larp/bin/larp.exe")
    }

    public static func metalOverlayDir(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("runtime/metal-overlay", isDirectory: true)
    }

    public static func larpCacheDir(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("runtime/larp-cache", isDirectory: true)
    }

    public static func larpDataDir(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("runtime/larp-data", isDirectory: true)
    }

    public static func metalArchivesDir(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("cache/victory/metal-archives", isDirectory: true)
    }

    public static func frameReportScriptURL(_ root: String = defaultRoot) -> URL {
        rootURL(root).appendingPathComponent("repos/larp/tools/frame-report/frame_report.py")
    }
}
