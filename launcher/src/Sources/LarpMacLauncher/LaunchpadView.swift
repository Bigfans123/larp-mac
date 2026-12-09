import AppKit
import LarpLauncherCore
import UniformTypeIdentifiers

/// Main overview page: Hero game card with PE icon, game directory & `.exe` selectors,
/// Xbox Series S/X + Build selector, and 4 one-click Apple Silicon 16 GB UMA presets.
final class LaunchpadViewBuilder {
    static func build(state: LauncherState, showAlert: @escaping (String, String) -> Void) -> NSView {
        let lang = state.lang
        let rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 18

        // 1. Hero Card
        let hero = buildHeroCard(state: state, showAlert: showAlert)
        rootStack.addArrangedSubview(hero)
        hero.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // 2. Game & Build Selection
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("游戏路径与运行目标", "Game Paths & Target Runtime", lang: lang),
            subtitle: L10n.t("仅加载您本地合法拥有的游戏目录与可执行文件；配置实时保存至 launcher/config.json。",
                             "Select your own legally owned local game directory and executable; saved automatically to launcher/config.json.", lang: lang)
        ))

        let gameCard = buildGameSelectionList(state: state)
        rootStack.addArrangedSubview(gameCard)
        gameCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // 3. One-Click Presets (2x2 Grid)
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("一键场景预设（16 GB UMA 专属）", "One-Click Presets (16 GB UMA Tuned)", lang: lang),
            subtitle: L10n.t("点击即刻应用整套 UMA / Metal / MetalFX / HUD 参数组合。",
                             "Click any preset to apply tuned UMA, Metal, MetalFX, and HUD settings immediately.", lang: lang)
        ))

        let presetsGrid = buildPresetGrid(state: state)
        rootStack.addArrangedSubview(presetsGrid)
        presetsGrid.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // 4. Quick Utilities Row
        let quickRow = buildQuickActionsBar(state: state)
        rootStack.addArrangedSubview(quickRow)
        quickRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        return rootStack
    }

    private static func buildHeroCard(state: LauncherState, showAlert: @escaping (String, String) -> Void) -> NSView {
        let lang = state.lang
        let cfg = state.config
        let health = state.health
        let isRunning = state.runner.isRunning

        let card = CardView(radius: 16)
        card.fill = NSColor.controlAccentColor.withAlphaComponent(0.065)
        card.border = NSColor.controlAccentColor.withAlphaComponent(0.22)
        card.borderWidth = 0.75

        // Game / App Icon (extract real Windows PE icon when a valid .exe is selected!)
        let iconView = NSImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        if !cfg.gameExecutable.isEmpty,
           FileManager.default.fileExists(atPath: cfg.gameExecutable),
           let peIcon = WindowsPEInspector.icon(forExecutableURL: URL(fileURLWithPath: cfg.gameExecutable)) {
            iconView.image = peIcon
        } else {
            iconView.image = NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 34, weight: .semibold))
            iconView.contentTintColor = .controlAccentColor
        }
        iconView.widthAnchor.constraint(equalToConstant: 56).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let iconBox = CardView(radius: 14)
        iconBox.fill = NSColor.windowBackgroundColor.withAlphaComponent(0.65)
        iconBox.border = NSColor.separatorColor
        iconBox.addSubview(iconView)
        pin(iconView, to: iconBox, insets: NSEdgeInsets(top: 6, left: 6, bottom: 6, right: 6))

        let exeName = cfg.gameExecutable.isEmpty
            ? L10n.t("尚未选择游戏程序", "No Game Executable Selected", lang: lang)
            : URL(fileURLWithPath: cfg.gameExecutable).lastPathComponent
        let titleLabel = textLabel(exeName, font: Typo.largeTitle)
        let subText = "\(health.hostChip) · \(health.hostMemoryGB) GB UMA · \(health.macOSVersion)"
        let subLabel = textLabel(subText, font: Typo.caption, color: .secondaryLabelColor)

        // Status pills
        var pills: [NSView] = [
            badgePill(cfg.consoleModel.shortTitle, symbol: "xbox.logo", tint: .systemBlue),
            badgePill(cfg.buildVariant.shortBadge(lang: lang), symbol: "bolt.fill", tint: cfg.buildVariant == .umaOptimized ? .systemTeal : .systemOrange),
            badgePill(cfg.umaInplace ? "UMA Zero-Copy ON" : "UMA Zero-Copy OFF", symbol: "memorychip", tint: cfg.umaInplace ? .systemGreen : .secondaryLabelColor),
        ]
        if cfg.upscaler == .metalfx || cfg.upscaler == .metalfxTemporal || cfg.upscaler == .metalfxSpatial {
            pills.append(badgePill("MetalFX: \(cfg.upscaler.rawValue)", symbol: "wand.and.stars", tint: .systemPurple))
        }
        let pillStack = NSStackView(views: pills)
        pillStack.orientation = .horizontal
        pillStack.spacing = 6
        pillStack.alignment = .centerY

        let infoStack = NSStackView(views: [titleLabel, subLabel, pillStack])
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 5
        infoStack.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Right CTA button(s)
        let primaryBtn: NSButton
        if isRunning {
            primaryBtn = prominentButton(L10n.t("停止运行", "Stop", lang: lang), symbol: "stop.fill", tint: .systemRed) {
                state.runner.stopActive()
            }
        } else {
            primaryBtn = prominentButton(L10n.t("启动游戏", "Launch", lang: lang), symbol: "play.fill", tint: .controlAccentColor) {
                if let err = state.launchGame() {
                    showAlert(L10n.t("请先补全配置", "Configuration Incomplete", lang: lang), err)
                }
            }
        }
        let consoleBtn = capsuleButton(L10n.t("控制台", "Console", lang: lang), symbol: "terminal", size: .regular) {
            state.requestSection(.console)
        }
        let ctaStack = NSStackView(views: [primaryBtn, consoleBtn])
        ctaStack.orientation = .vertical
        ctaStack.alignment = .trailing
        ctaStack.spacing = 8

        // The text column takes the spare width, which keeps the buttons at the right edge.
        infoStack.setHuggingPriority(.init(1), for: .horizontal)
        ctaStack.setHuggingPriority(.required, for: .horizontal)

        let row = NSStackView(views: [iconBox, infoStack, ctaStack])
        row.orientation = .horizontal
        row.distribution = .fill
        row.alignment = .centerY
        row.spacing = 16

        card.addSubview(row)
        pin(row, to: card, insets: NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18))
        return card
    }

    private static func buildGameSelectionList(state: LauncherState) -> NSView {
        let lang = state.lang
        let cfg = state.config
        let fm = FileManager.default

        // Row 1: Game Directory (LARP_GAME_DIR)
        var isDir: ObjCBool = false
        let dirValid = !cfg.gameDirectory.isEmpty && fm.fileExists(atPath: cfg.gameDirectory, isDirectory: &isDir) && isDir.boolValue
        let dirStatusText: String
        if cfg.gameDirectory.isEmpty {
            dirStatusText = L10n.t("未设置 — 点击右侧选择本地游戏根目录 (LARP_GAME_DIR)", "Not set — choose your local game root folder (LARP_GAME_DIR)", lang: lang)
        } else if dirValid {
            dirStatusText = "\(cfg.gameDirectory)  →  \(CommandBuilder.toWineWindowsPath(cfg.gameDirectory))"
        } else {
            dirStatusText = L10n.t("⚠ 目录不存在：\(cfg.gameDirectory)", "⚠ Directory missing: \(cfg.gameDirectory)", lang: lang)
        }

        let dirChooseBtn = capsuleButton(L10n.t("选择目录…", "Browse…", lang: lang), symbol: "folder") {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
            panel.prompt = L10n.t("选择游戏目录", "Select Game Folder", lang: lang)
            if !cfg.gameDirectory.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: cfg.gameDirectory)
            }
            if panel.runModal() == .OK, let url = panel.url {
                state.updateConfig({ c in
                    c.gameDirectory = url.path
                    // Convenience: if gameExecutable is empty, check for a top-level .exe
                    if c.gameExecutable.isEmpty,
                       let items = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil),
                       let exe = items.first(where: { $0.pathExtension.lowercased() == "exe" }) {
                        c.gameExecutable = exe.path
                    }
                }, clearPreset: false)
            }
        }
        let dirRow = formRow(
            title: L10n.t("游戏目录 (LARP_GAME_DIR)", "Game Directory (LARP_GAME_DIR)", lang: lang),
            subtitle: dirStatusText,
            value: dirValid ? symbolView("checkmark.circle.fill", pointSize: 14, color: .systemGreen) : symbolView("exclamationmark.circle.fill", pointSize: 14, color: .systemOrange),
            control: dirChooseBtn
        )

        // Row 2: Game Executable (.exe) with real PE inspection
        let exeExists = !cfg.gameExecutable.isEmpty && fm.fileExists(atPath: cfg.gameExecutable)
        let peInfo: PEInspectionResult? = exeExists ? WindowsPEInspector.inspect(url: URL(fileURLWithPath: cfg.gameExecutable)) : nil
        let exeSubtitle: String
        let exeBadge: NSView
        if cfg.gameExecutable.isEmpty {
            exeSubtitle = L10n.t("未设置 — 请选择游戏主程序 .exe 文件", "Not set — select the title's main .exe file", lang: lang)
            exeBadge = symbolView("exclamationmark.circle.fill", pointSize: 14, color: .systemOrange)
        } else if let pe = peInfo, pe.isValidPE {
            exeSubtitle = "\(cfg.gameExecutable)\nPE: \(pe.architecture) · \(L10n.formatBytes(pe.fileSizeBytes)) · \(pe.importsCount) DLL imports"
            exeBadge = symbolView("checkmark.circle.fill", pointSize: 14, color: .systemGreen)
        } else if exeExists {
            exeSubtitle = L10n.t("⚠ 文件存在但不是有效的 Windows PE 可执行文件：\(cfg.gameExecutable)",
                                 "⚠ File exists but is not a valid Windows PE executable: \(cfg.gameExecutable)", lang: lang)
            exeBadge = symbolView("xmark.octagon.fill", pointSize: 14, color: .systemRed)
        } else {
            exeSubtitle = L10n.t("⚠ 文件不存在：\(cfg.gameExecutable)", "⚠ File not found: \(cfg.gameExecutable)", lang: lang)
            exeBadge = symbolView("exclamationmark.triangle.fill", pointSize: 14, color: .systemOrange)
        }

        let exeChooseBtn = capsuleButton(L10n.t("选择 .exe…", "Browse .exe…", lang: lang), symbol: "doc.badge.gearshape") {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowsMultipleSelection = false
            if let exeType = UTType(filenameExtension: "exe") {
                panel.allowedContentTypes = [exeType]
            }
            if !cfg.gameDirectory.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: cfg.gameDirectory)
            }
            if panel.runModal() == .OK, let url = panel.url {
                state.updateConfig({ c in
                    c.gameExecutable = url.path
                    if c.gameDirectory.isEmpty {
                        c.gameDirectory = url.deletingLastPathComponent().path
                    }
                }, clearPreset: false)
            }
        }
        let exeRow = formRow(
            title: L10n.t("游戏可执行文件 (.exe)", "Game Executable (.exe)", lang: lang),
            subtitle: exeSubtitle,
            value: exeBadge,
            control: exeChooseBtn
        )

        // Row 3: Console Model (Series S vs Series X)
        let consoleItems = ConsoleModel.allCases.map { $0.title(lang: lang) }
        let consoleIdx = ConsoleModel.allCases.firstIndex(of: cfg.consoleModel) ?? 0
        let consolePop = ActionPopUp(items: consoleItems, selectedIndex: consoleIdx) { idx in
            state.updateConfig { $0.consoleModel = ConsoleModel.allCases[idx] }
        }
        let consoleRow = formRow(
            title: L10n.t("主机型号 (--console)", "Console Profile (--console)", lang: lang),
            subtitle: L10n.t("16 GB Apple Silicon 强烈推荐使用 Xbox Series S 以控制统一内存峰值。",
                             "Xbox Series S is strongly recommended on 16 GB Apple Silicon to keep UMA footprint safe.", lang: lang),
            control: consolePop
        )

        // Row 4: Build Variant (UMA Optimized vs Official v1.2.3)
        let buildItems = LarpBuildVariant.allCases.map { $0.title(lang: lang) }
        let buildIdx = LarpBuildVariant.allCases.firstIndex(of: cfg.buildVariant) ?? 0
        let buildPop = ActionPopUp(items: buildItems, selectedIndex: buildIdx) { idx in
            state.updateConfig { $0.buildVariant = LarpBuildVariant.allCases[idx] }
        }
        let buildRow = formRow(
            title: L10n.t("larp 构建版本", "larp Build Variant", lang: lang),
            subtitle: L10n.t("UMA 优化版来自 repos/larp release 构建；官方对照版通过 --official 使用原版 MSVC v1.2.3。",
                             "UMA-Optimized uses repos/larp release build; Official uses stock MSVC v1.2.3 via --official.", lang: lang),
            control: buildPop
        )

        return GroupedList(rows: [dirRow, exeRow, consoleRow, buildRow])
    }

    private static func buildPresetGrid(state: LauncherState) -> NSView {
        let lang = state.lang
        let presets = LauncherPreset.allCases
        let row1 = NSStackView(views: [
            presetTile(presets[0], selected: state.lastPreset == presets[0], lang: lang) { state.applyPreset(presets[0]) },
            presetTile(presets[1], selected: state.lastPreset == presets[1], lang: lang) { state.applyPreset(presets[1]) },
        ])
        row1.orientation = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 12

        let row2 = NSStackView(views: [
            presetTile(presets[2], selected: state.lastPreset == presets[2], lang: lang) { state.applyPreset(presets[2]) },
            presetTile(presets[3], selected: state.lastPreset == presets[3], lang: lang) { state.applyPreset(presets[3]) },
        ])
        row2.orientation = .horizontal
        row2.distribution = .fillEqually
        row2.spacing = 12

        let grid = NSStackView(views: [row1, row2])
        grid.orientation = .vertical
        grid.spacing = 12
        row1.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true
        row2.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true
        return grid
    }

    private static func presetTile(_ preset: LauncherPreset, selected: Bool, lang: AppLanguage, onClick: @escaping () -> Void) -> NSView {
        let tile = TileButton(radius: 12)
        tile.isSelectedTile = selected
        tile.onClick = onClick

        let icon = symbolView(preset.symbolName, pointSize: 16, weight: .semibold, color: selected ? .controlAccentColor : .secondaryLabelColor)
        let title = textLabel(preset.title(lang: lang), font: Typo.bodyEmphasized)
        let header = NSStackView(views: [icon, title])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 8

        let desc = textLabel(preset.subtitle(lang: lang), font: Typo.smallCaption, color: .secondaryLabelColor, wraps: true)
        desc.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [header, desc])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        tile.addSubview(stack)
        pin(stack, to: tile, insets: NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
        return tile
    }

    private static func buildQuickActionsBar(state: LauncherState) -> NSView {
        let lang = state.lang
        let verBtn = capsuleButton(L10n.t("运行 --version", "Run --version", lang: lang), symbol: "info.circle") {
            state.requestSection(.health)
            state.runQuickAction(.version, label: "version")
        }
        let cfgBtn = capsuleButton(L10n.t("运行 config 检查", "Run config Check", lang: lang), symbol: "list.bullet.rectangle") {
            state.requestSection(.health)
            state.runQuickAction(.showConfig, label: "config")
        }
        let openLogs = capsuleButton(L10n.t("打开日志目录", "Open Logs Folder", lang: lang), symbol: "folder") {
            let dir = LarpPaths.logsDir(state.config.larpMacRoot)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            NSWorkspace.shared.open(dir)
        }
        let copyCmd = capsuleButton(L10n.t("复制完整启动命令", "Copy Launch Command", lang: lang), symbol: "doc.on.doc") {
            let preview = CommandBuilder.build(config: state.config, action: .runGame).shellPreview
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(preview, forType: .string)
        }

        let bar = NSStackView(views: [verBtn, cfgBtn, openLogs, copyCmd])
        bar.orientation = .horizontal
        bar.spacing = 10
        bar.alignment = .centerY
        return bar
    }
}
