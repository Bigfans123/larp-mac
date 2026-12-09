import AppKit
import LarpLauncherCore

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/AppDelegate.swift

final class AppDelegate: NSObject, NSApplicationDelegate {
    var mainController: MainWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        mainController = MainWindowController()
        mainController.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        NotificationCenter.default.addObserver(forName: LauncherState.didChangeConfig, object: nil, queue: .main) { [weak self] _ in
            self?.buildMenu()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { mainController.window?.makeKeyAndOrderFront(nil) }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if LauncherState.shared.runner.isRunning {
            LauncherState.shared.runner.stopActive()
        }
    }

    @objc private func showAbout() {
        let lang = LauncherState.shared.lang
        let text = L10n.t(
            "Larp Mac Launcher · Apple Silicon (M 系列 / 16 GB UMA) 原生图形化启动器\n\n基于开源项目 virtual-67/Virtual (v0.9.9, LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek) 定制开发。\n仅调用用户本地合法拥有的游戏文件与 larp-mac 运行时。",
            "Larp Mac Launcher · Native Apple Silicon (M-Series / 16 GB UMA) GUI Launcher\n\nDerived from open-source virtual-67/Virtual (v0.9.9, LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek).\nOperates strictly on user-selected local game files and larp-mac.",
            lang: lang
        )
        let credits = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor,
            ]
        )
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        credits.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildMenu() {
        let lang = LauncherState.shared.lang
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: L10n.t("关于 Larp Mac Launcher", "About Larp Mac Launcher", lang: lang), action: #selector(showAbout), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.t("切换语言 (中文 / English)", "Switch Language (中文 / English)", lang: lang), action: #selector(toggleLanguage), keyEquivalent: "l")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.t("退出 Larp Mac Launcher", "Quit Larp Mac Launcher", lang: lang), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let actionItem = NSMenuItem()
        mainMenu.addItem(actionItem)
        let actionMenu = NSMenu(title: L10n.t("运行", "Run", lang: lang))
        actionItem.submenu = actionMenu
        actionMenu.addItem(withTitle: L10n.t("启动游戏", "Launch Game", lang: lang), action: #selector(launchFromMenu), keyEquivalent: "r")
        actionMenu.addItem(withTitle: L10n.t("停止当前进程", "Stop Active Process", lang: lang), action: #selector(stopFromMenu), keyEquivalent: ".")
        actionMenu.addItem(.separator())
        actionMenu.addItem(withTitle: L10n.t("运行 --version 体检", "Run --version Check", lang: lang), action: #selector(checkVersionMenu), keyEquivalent: "")
        actionMenu.addItem(withTitle: L10n.t("运行 config 路径检查", "Run config Check", lang: lang), action: #selector(checkConfigMenu), keyEquivalent: "")
        actionMenu.addItem(.separator())
        actionMenu.addItem(withTitle: L10n.t("在 Finder 中打开日志目录", "Open Logs Folder in Finder", lang: lang), action: #selector(openLogsFolder), keyEquivalent: "o")

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L10n.t("编辑", "Edit", lang: lang))
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: L10n.t("剪切", "Cut", lang: lang), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.t("拷贝", "Copy", lang: lang), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.t("粘贴", "Paste", lang: lang), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.t("全选", "Select All", lang: lang), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = mainMenu
    }

    @objc private func toggleLanguage() { LauncherState.shared.toggleLanguage() }
    @objc private func launchFromMenu() {
        if let err = LauncherState.shared.launchGame() {
            let alert = NSAlert()
            alert.messageText = L10n.t("无法启动游戏", "Unable to Launch Game", lang: LauncherState.shared.lang)
            alert.informativeText = err
            alert.runModal()
        }
    }
    @objc private func stopFromMenu() { LauncherState.shared.runner.stopActive() }
    @objc private func checkVersionMenu() {
        LauncherState.shared.requestSection(.health)
        LauncherState.shared.runQuickAction(.version, label: "version")
    }
    @objc private func checkConfigMenu() {
        LauncherState.shared.requestSection(.health)
        LauncherState.shared.runQuickAction(.showConfig, label: "config")
    }
    @objc private func openLogsFolder() {
        let dir = LarpPaths.logsDir(LauncherState.shared.config.larpMacRoot)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }
}
