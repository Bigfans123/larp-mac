import AppKit
import LarpLauncherCore

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/MainWindowController.swift (NSSplitViewController source list + unified toolbar + Liquid Glass dock)

final class MainWindowController: NSWindowController, NSOutlineViewDataSource, NSOutlineViewDelegate, NSToolbarDelegate, NSWindowDelegate {
    private let state = LauncherState.shared
    private let split = NSSplitViewController()
    private let outline = NSOutlineView()
    private let contentRoot = CanvasView(color: .windowBackgroundColor)
    private let pageContainer = NSView()
    private var runningDock: GlassChromeView?
    private var consoleController: ConsolePanelController?
    private var healthController: HealthAndReportController?
    private var selectedSection: SidebarSection = .launchpad
    private var observers: [NSObjectProtocol] = []

    private static let langItem = NSToolbarItem.Identifier("language")
    private static let launchItem = NSToolbarItem.Identifier("launch")

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Larp Mac Launcher"
        window.minSize = NSSize(width: 900, height: 600)
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        self.init(window: window)
        window.delegate = self
        buildWindow()
        observe()
        selectSection(.launchpad)
        if !window.setFrameUsingName("LarpMacLauncher.main") {
            window.setContentSize(NSSize(width: 1120, height: 760))
            window.center()
        }
        window.setFrameAutosaveName("LarpMacLauncher.main")
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    private func buildWindow() {
        guard let window else { return }

        // Sidebar
        let sidebarVC = NSViewController()
        let sidebarScroll = NSScrollView()
        sidebarScroll.hasVerticalScroller = true
        sidebarScroll.autohidesScrollers = true
        sidebarScroll.drawsBackground = false
        sidebarVC.view = sidebarScroll

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("nav"))
        outline.addTableColumn(col)
        outline.outlineTableColumn = col
        outline.headerView = nil
        outline.style = .sourceList
        outline.rowSizeStyle = .medium
        outline.dataSource = self
        outline.delegate = self
        outline.autoresizingMask = [.width, .height]
        sidebarScroll.documentView = outline

        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarVC)
        sidebarItem.minimumThickness = 215
        sidebarItem.maximumThickness = 290
        sidebarItem.canCollapse = false
        split.addSplitViewItem(sidebarItem)

        // Content Area
        let contentVC = NSViewController()
        contentVC.view = contentRoot
        pageContainer.translatesAutoresizingMaskIntoConstraints = false
        contentRoot.addSubview(pageContainer)
        pin(pageContainer, to: contentRoot)

        let contentItem = NSSplitViewItem(viewController: contentVC)
        split.addSplitViewItem(contentItem)

        window.contentViewController = split

        // Unified Toolbar
        let toolbar = NSToolbar(identifier: "LarpMacLauncher.toolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        window.toolbar = toolbar
    }

    private func observe() {
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didChangeConfig, object: state, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.outline.reloadData()
            self.reselectSidebarRow()
            self.rebuildToolbar()
            if self.selectedSection != .console && self.selectedSection != .health {
                self.renderCurrentSection()
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: ProcessRunner.didChangeState, object: state.runner, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.updateRunningDock()
            self.rebuildToolbar()
            if self.selectedSection == .launchpad {
                self.renderCurrentSection()
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didRequestSection, object: state, queue: .main) { [weak self] note in
            if let sec = note.userInfo?["section"] as? SidebarSection {
                self?.selectSection(sec)
            }
        })
    }

    private func rebuildToolbar() {
        guard let toolbar = window?.toolbar else { return }
        for item in toolbar.items {
            if item.itemIdentifier == Self.langItem, let btn = item.view as? NSButton {
                btn.title = state.lang == .zhHans ? "中文 / EN" : "EN / 中文"
            } else if item.itemIdentifier == Self.launchItem, let btn = item.view as? NSButton {
                let running = state.runner.isRunning
                btn.title = running ? L10n.t("停止", "Stop", lang: state.lang) : L10n.t("启动", "Launch", lang: state.lang)
                btn.bezelColor = running ? .systemRed : .controlAccentColor
            }
        }
    }

    func selectSection(_ section: SidebarSection) {
        selectedSection = section
        reselectSidebarRow()
        renderCurrentSection()
    }

    private func reselectSidebarRow() {
        if let idx = SidebarSection.allCases.firstIndex(of: selectedSection) {
            outline.selectRowIndexes(IndexSet(integer: idx), byExtendingSelection: false)
        }
    }

    private func renderCurrentSection() {
        pageContainer.subviews.forEach { $0.removeFromSuperview() }
        let lang = state.lang

        switch selectedSection {
        case .console:
            let vc = consoleController ?? ConsolePanelController(state: state)
            consoleController = vc
            pageContainer.addSubview(vc.view)
            pin(vc.view, to: pageContainer)

        case .health:
            let vc = healthController ?? HealthAndReportController(state: state)
            healthController = vc
            pageContainer.addSubview(vc.view)
            pin(vc.view, to: pageContainer)
            vc.rebuild()

        case .launchpad, .umaTuning, .metalfx:
            let scroll = NSScrollView()
            scroll.drawsBackground = false
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            let doc = FlippedContentView()
            doc.translatesAutoresizingMaskIntoConstraints = false
            scroll.documentView = doc

            let body: NSView
            switch selectedSection {
            case .launchpad:
                body = LaunchpadViewBuilder.build(state: state) { [weak self] title, msg in
                    self?.presentAlert(title: title, message: msg)
                }
            case .umaTuning:
                body = UmaTuningViewBuilder.build(state: state)
            case .metalfx:
                body = MetalFXViewBuilder.build(state: state)
            default:
                body = NSView()
            }
            body.translatesAutoresizingMaskIntoConstraints = false
            doc.addSubview(body)

            pageContainer.addSubview(scroll)
            pin(scroll, to: pageContainer)
            NSLayoutConstraint.activate([
                doc.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
                body.topAnchor.constraint(equalTo: doc.topAnchor, constant: 20),
                body.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 24),
                body.trailingAnchor.constraint(equalTo: doc.trailingAnchor, constant: -24),
                body.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -76),
            ])
        }

        window?.subtitle = selectedSection.title(lang: lang)
        updateRunningDock()
    }

    /// Floating macOS 26+ Liquid Glass dock bar (adapted from `virtual-67/Virtual`'s `RunningDockBar`).
    private func updateRunningDock() {
        runningDock?.removeFromSuperview()
        runningDock = nil
        guard state.runner.isRunning else { return }

        let lang = state.lang
        let dock = GlassChromeView(cornerRadius: 20)
        let dot = symbolView("circle.fill", pointSize: 8, color: .systemGreen)
        let lbl = textLabel(
            L10n.t("正在运行：\(state.runner.activeTitle ?? "larp")", "Running: \(state.runner.activeTitle ?? "larp")", lang: lang),
            font: Typo.bodyEmphasized
        )
        let viewConsoleBtn = capsuleButton(L10n.t("查看日志", "Console", lang: lang), symbol: "terminal", size: .small) { [weak self] in
            self?.selectSection(.console)
        }
        let stopBtn = prominentButton(L10n.t("停止", "Stop", lang: lang), symbol: "stop.fill", tint: .systemRed) { [weak self] in
            self?.state.runner.stopActive()
        }
        stopBtn.controlSize = .small

        let row = NSStackView(views: [dot, lbl, viewConsoleBtn, stopBtn])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        dock.contentContainer.addSubview(row)
        pin(row, to: dock.contentContainer, insets: NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 12))

        contentRoot.addSubview(dock)
        NSLayoutConstraint.activate([
            dock.centerXAnchor.constraint(equalTo: contentRoot.centerXAnchor),
            dock.bottomAnchor.constraint(equalTo: contentRoot.bottomAnchor, constant: -16),
        ])
        runningDock = dock
    }

    private func presentAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        if let window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }

    // MARK: - NSOutlineViewDataSource & Delegate

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        item == nil ? SidebarSection.allCases.count : 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        SidebarSection.allCases[index].rawValue as NSString
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool { false }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let raw = item as? String, let sec = SidebarSection(rawValue: raw) else { return nil }
        let cell = NSTableCellView()
        let icon = symbolView(sec.symbolName, pointSize: 13.5, weight: .medium, color: .controlAccentColor)
        let label = textLabel(sec.title(lang: state.lang), font: Typo.body)
        let row = NSStackView(views: [icon, label])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        cell.addSubview(row)
        pin(row, to: cell, insets: NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 6))
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        let row = outline.selectedRow
        guard row >= 0 && row < SidebarSection.allCases.count else { return }
        let target = SidebarSection.allCases[row]
        if target != selectedSection {
            selectedSection = target
            renderCurrentSection()
        }
    }

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.langItem, Self.launchItem]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.langItem, Self.launchItem]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        if itemIdentifier == Self.langItem {
            let btn = capsuleButton(state.lang == .zhHans ? "中文 / EN" : "EN / 中文", symbol: "globe", size: .regular) { [weak self] in
                self?.state.toggleLanguage()
            }
            item.view = btn
            item.label = "Language"
            return item
        }
        if itemIdentifier == Self.launchItem {
            let running = state.runner.isRunning
            let btn = prominentButton(
                running ? L10n.t("停止", "Stop", lang: state.lang) : L10n.t("启动", "Launch", lang: state.lang),
                symbol: running ? "stop.fill" : "play.fill",
                tint: running ? .systemRed : .controlAccentColor
            ) { [weak self] in
                guard let self else { return }
                if self.state.runner.isRunning {
                    self.state.runner.stopActive()
                } else if let err = self.state.launchGame() {
                    self.presentAlert(title: L10n.t("请先补全配置", "Configuration Incomplete", lang: self.state.lang), message: err)
                }
            }
            btn.controlSize = .regular
            item.view = btn
            item.label = L10n.t("运行", "Run", lang: state.lang)
            return item
        }
        return nil
    }
}
