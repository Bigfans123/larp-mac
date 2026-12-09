import Foundation

/// High-level launcher invocation action routed to `$LARP_MAC_ROOT/run-larp-metal.sh`.
public enum LaunchAction: Equatable, Sendable {
    case runGame
    case version
    case showConfig
    case zipLogs
}

/// Complete, testable launch specification returned by `CommandBuilder`.
public struct LaunchInvocation: Equatable, Sendable {
    public let executablePath: String
    public let arguments: [String]
    public let environment: [String: String]
    public let workingDirectory: String

    /// Human-readable zsh one-liner showing overrides + invocation for inspection / copy.
    public var shellPreview: String {
        let sortedEnv = environment.keys.sorted().map { key -> String in
            "\(key)=\(Self.shellQuote(environment[key] ?? ""))"
        }
        let cmdParts = ([executablePath] + arguments).map(Self.shellQuote)
        if sortedEnv.isEmpty {
            return cmdParts.joined(separator: " ")
        }
        return sortedEnv.joined(separator: " \\\n  ") + " \\\n  " + cmdParts.joined(separator: " ")
    }

    private static func shellQuote(_ value: String) -> String {
        if value.isEmpty { return "''" }
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "/._-:=,+"))
        if value.unicodeScalars.allSatisfy({ safe.contains($0) }) {
            return value
        }
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// Pure, deterministic builder for `run-larp-metal.sh` arguments and environment overrides.
public enum CommandBuilder {
    /// Convert a macOS POSIX path to a Wine `Z:\...` path, matching `to_win()` in `run-larp-metal.sh`
    /// and `Launcher.windowsPath` in `virtual-67/Virtual`. Already-Windows paths (`X:\...`) pass through unchanged.
    public static func toWineWindowsPath(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        // Already a Windows drive path like C:\... or Z:\...
        if trimmed.count >= 2 {
            let idx1 = trimmed.index(after: trimmed.startIndex)
            if trimmed[trimmed.startIndex].isLetter && trimmed[idx1] == ":" {
                return trimmed.replacingOccurrences(of: "/", with: "\\")
            }
        }
        if trimmed.hasPrefix("\\\\") {
            return trimmed
        }
        let expanded = (trimmed as NSString).expandingTildeInPath
        let normalized = expanded.hasPrefix("/") ? expanded : "/" + expanded
        return "Z:" + normalized.replacingOccurrences(of: "/", with: "\\")
    }

    /// Compute effective `--stream-budget` and `--card-budget` (MiB), applying safe 16 GB UMA
    /// defaults automatically when left unset on <= 18 GiB Macs in UMA-optimized mode.
    public static func effectiveBudgets(
        config: LauncherConfig,
        physicalMemoryBytes: UInt64 = ProcessInfo.processInfo.physicalMemory
    ) -> (streamMB: Int?, cardMB: Int?) {
        let is16GBClass = physicalMemoryBytes > 0 && physicalMemoryBytes <= 18 * 1024 * 1024 * 1024
        let autoUma = config.buildVariant == .umaOptimized && is16GBClass
        let stream: Int? = if let s = config.streamBudgetMB, s > 0 {
            s
        } else if autoUma {
            config.textureDetail == .full ? 3584 : 2560
        } else {
            nil
        }
        let card: Int? = if let c = config.cardBudgetMB, c > 0 {
            c
        } else if autoUma {
            config.hardwareRayTracing ? 4608 : 4096
        } else {
            nil
        }
        return (stream, card)
    }

    /// Build the exact `run-larp-metal.sh` command line and environment overlay for `config` and `action`.
    public static func build(config: LauncherConfig, action: LaunchAction) -> LaunchInvocation {
        let scriptPath = LarpPaths.runScriptURL(config.larpMacRoot).path
        var args: [String] = [scriptPath]

        switch config.buildVariant {
        case .official:
            args.append("--official")
        case .umaOptimized:
            break // Default in run-larp-metal.sh is USE_BUILT=1
        }

        switch action {
        case .version:
            args.append("--version")
        case .showConfig:
            args.append("config")
        case .zipLogs:
            args.append("zip-logs")
        case .runGame:
            let exeTarget = resolveExecutableArgument(config: config)
            args.append("run")
            args.append(exeTarget)
            args.append("--execute")
            args.append("--console")
            args.append(config.consoleModel.rawValue)
            let budgets = effectiveBudgets(config: config)
            if let budget = budgets.streamMB, budget > 0 {
                args.append("--stream-budget")
                args.append(String(budget))
            }
            if let card = budgets.cardMB, card > 0 {
                args.append("--card-budget")
                args.append(String(card))
            }
        }

        let env = buildEnvironment(config: config, includeGameSettings: action == .runGame || action == .showConfig)
        return LaunchInvocation(
            executablePath: "/bin/zsh",
            arguments: args,
            environment: env,
            workingDirectory: config.larpMacRoot
        )
    }

    /// Resolve game executable path argument as Wine `Z:\...` path.
    private static func resolveExecutableArgument(config: LauncherConfig) -> String {
        let exe = config.gameExecutable.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !exe.isEmpty else { return "" }
        // If relative and gameDirectory is set, resolve relative to gameDirectory.
        let isAbsPosix = exe.hasPrefix("/") || exe.hasPrefix("~")
        let isWindowsDrive = exe.count >= 2 && exe[exe.startIndex].isLetter && exe[exe.index(after: exe.startIndex)] == ":"
        if !isAbsPosix && !isWindowsDrive && !config.gameDirectory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let combined = URL(fileURLWithPath: config.gameDirectory).appendingPathComponent(exe).path
            return toWineWindowsPath(combined)
        }
        return toWineWindowsPath(exe)
    }

    /// Assemble only the launcher-controlled environment overrides (merged onto inherited env when spawning).
    public static func buildEnvironment(config: LauncherConfig, includeGameSettings: Bool = true) -> [String: String] {
        var env: [String: String] = [:]

        // External-drive safety guardrails for any child toolchains/caches
        let root = config.larpMacRoot
        env["TMPDIR"] = "\(root)/tmp"

        // Game directory (converted to Wine Z:\ path for Windows larp.exe)
        let gameDir = config.gameDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        if !gameDir.isEmpty {
            env["LARP_GAME_DIR"] = toWineWindowsPath(gameDir)
        }

        guard includeGameSettings else {
            return applyCustomEnv(config.customEnv, onto: env)
        }

        // Apple Silicon / 16 GB UMA tuning
        env["LARP_UMA_INPLACE"] = config.umaInplace ? "1" : "0"
        if !config.umaRamHeadroomAuto {
            env["LARP_UMA_RAM_HEADROOM_MB"] = String(max(0, config.umaRamHeadroomMB))
        }
        if config.buildVariant == .umaOptimized {
            env["LARP_KEPT_MIPS_MB"] = "16"
        }
        env["LARP_FAULT_TRACKING"] = config.faultTracking ? "1" : "0"
        env["LARP_DESCRIPTOR_STRIPES"] = String(config.descriptorStripes.rawValue)

        // VIne Direct-Metal switches
        env["VICTORY_D3D12_RT"] = config.hardwareRayTracing ? "1" : "0"
        if config.hardwareRayTracing {
            env["LARP_RT_POSITIONS_MB"] = String(max(64, config.rtPositionsPoolMB))
        }
        env["VICTORY_D3D12_PLACEMENT_HEAPS"] = config.victoryPlacementHeaps ? "1" : "0"
        env["VICTORY_D3D12_WRITABLE_ALIAS"] = config.victoryWritableAlias ? "1" : "0"
        env["VICTORY_D3D12_COPY_ENCODERS"] = config.victoryCopyEncoders.rawValue
        env["VICTORY_D3D12_ENCODER_ORDER"] = config.victoryEncoderOrder.rawValue
        if config.ambientLightMode != .auto {
            env["LARP_AMBIENT"] = config.ambientLightMode.rawValue
        }
        env["LARP_WINE_NO_SPARSE"] = config.wineNoSparse ? "1" : "0"
        if config.larpAgilityDisabled {
            env["LARP_AGILITY"] = "0"
        }

        // Display, resolution, FPS & HUD
        if config.resolution != .titleDefault {
            env["LARP_RESOLUTION"] = config.resolution.rawValue
        }
        env["LARP_DISPLAY_MODE"] = config.displayMode.rawValue
        let fps = config.frameRateCap.trimmingCharacters(in: .whitespacesAndNewlines)
        if !fps.isEmpty, let fpsNum = Int(fps), fpsNum >= 1 && fpsNum <= 1000 {
            env["LARP_FRAME_RATE"] = String(fpsNum)
        }
        if config.textureDetail != .full {
            env["LARP_TEXTURE_DETAIL"] = config.textureDetail.rawValue
        }
        if config.skipIntro {
            env["LARP_SKIP_INTRO"] = "1"
        }
        env["LARP_PERF_OVERLAY"] = config.perfOverlay.rawValue
        if config.cardTimes {
            env["LARP_CARD_TIMES"] = "1"
        }
        if config.metalHUD {
            env["MTL_HUD_ENABLED"] = "1"
        }
        if !config.larpGameLanguage.isEmpty && config.larpGameLanguage != "auto" {
            env["LARP_LANGUAGE"] = config.larpGameLanguage
        }

        // Apple MetalFX Upscaling & Frame Generation
        if config.upscaler != .auto {
            env["LARP_UPSCALER"] = config.upscaler.rawValue
        }
        if config.upscaler != .off && config.upscalerQuality != .titleDefault {
            env["LARP_UPSCALER_SCALE"] = config.upscalerQuality.rawValue
        }
        if config.sharpeningEnabled {
            let clamped = min(max(config.sharpeningAmount, 0.0), 1.0)
            env["LARP_SHARPENING"] = String(format: "%.2f", clamped)
        }
        let effectiveFG = config.frameGeneration.clamped(for: config.frameGenerator)
        if effectiveFG != .off {
            env["LARP_FRAME_GENERATION"] = effectiveFG.rawValue
            if config.frameGenerator != .auto {
                env["LARP_FRAME_GENERATOR"] = config.frameGenerator.rawValue
            }
            if !config.fgHudless {
                env["LARP_FG_HUDLESS"] = "0"
            }
            if !config.fgPaceMade {
                env["LARP_FG_PACE_MADE"] = "0"
            }
        } else if config.frameGenerator != .auto {
            // Still pass preferred generator if explicitly selected by user
            env["LARP_FRAME_GENERATOR"] = config.frameGenerator.rawValue
        }

        // Custom user overrides always win last (seamless docking with concurrent MetalFX/VIne flags)
        return applyCustomEnv(config.customEnv, onto: env)
    }

    private static func applyCustomEnv(_ entries: [CustomEnvEntry], onto base: [String: String]) -> [String: String] {
        var result = base
        for entry in entries where entry.enabled {
            let k = entry.key.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !k.isEmpty else { continue }
            result[k] = entry.value
        }
        return result
    }

    /// Validate whether `config` is ready to launch a game.
    public static func validateForGameLaunch(_ config: LauncherConfig, lang: AppLanguage) -> [String] {
        var issues: [String] = []
        let fm = FileManager.default
        let script = LarpPaths.runScriptURL(config.larpMacRoot).path
        if !fm.isExecutableFile(atPath: script) {
            issues.append(L10n.t("未找到可执行脚本：\(script)", "Executable script not found: \(script)", lang: lang))
        }
        let dir = config.gameDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        var isDir: ObjCBool = false
        if dir.isEmpty || !fm.fileExists(atPath: dir, isDirectory: &isDir) || !isDir.boolValue {
            issues.append(L10n.t("请选择有效的本地游戏目录 (LARP_GAME_DIR)。", "Please select a valid local game directory (LARP_GAME_DIR).", lang: lang))
        }
        let exe = config.gameExecutable.trimmingCharacters(in: .whitespacesAndNewlines)
        if exe.isEmpty {
            issues.append(L10n.t("请选择游戏主程序 (.exe)。", "Please select the game executable (.exe).", lang: lang))
        } else if exe.hasPrefix("/") {
            if !fm.fileExists(atPath: exe) {
                issues.append(L10n.t("所选游戏可执行文件不存在：\(exe)", "Selected game executable does not exist: \(exe)", lang: lang))
            } else if URL(fileURLWithPath: exe).pathExtension.lowercased() != "exe" {
                issues.append(L10n.t("所选文件不是 Windows .exe 可执行文件。", "Selected file is not a Windows .exe executable.", lang: lang))
            }
        }
        return issues
    }
}
