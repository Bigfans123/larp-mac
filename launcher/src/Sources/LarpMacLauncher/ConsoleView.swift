import AppKit
import LarpLauncherCore
import UniformTypeIdentifiers

/// Live streaming console controller with semantic UMA / Metal / Frame / Error highlighting.
final class ConsolePanelController: NSViewController {
    private let state: LauncherState
    private let statusHost = NSStackView()
    private let textView = NSTextView()
    private let scrollView = NSScrollView()
    private let filterField = NSSearchField()
    private var autoScroll = true
    private var filterText = ""
    private var diagnosisBannerHost = NSView()
    private var observers: [NSObjectProtocol] = []
    private var pendingChunks = ""
    private var needsFullRebuild = true
    private var isShowingPlaceholder = false
    private var flushWorkItem: DispatchWorkItem?
    private var filterWorkItem: DispatchWorkItem?
    private var renderedDiagnosis: String?
    private var renderedDiagnosisLang: AppLanguage?
    private let maxDisplayChars = 262_144
    private let targetDisplayChars = 196_608

    init(state: LauncherState) {
        self.state = state
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit {
        flushWorkItem?.cancel()
        filterWorkItem?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    override func loadView() {
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        self.view = root
        rebuildUI()
        observe()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        flushPendingConsoleUpdates()
    }

    private func observe() {
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didUpdateConsole, object: state, queue: .main) { [weak self] note in
            self?.handleConsoleUpdate(note)
        })
        observers.append(NotificationCenter.default.addObserver(forName: ProcessRunner.didChangeState, object: state.runner, queue: .main) { [weak self] _ in
            self?.rebuildHeaderControls()
        })
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didChangeConfig, object: state, queue: .main) { [weak self] _ in
            self?.rebuildUI()
        })
    }

    func rebuildUI() {
        view.subviews.forEach { $0.removeFromSuperview() }
        let lang = state.lang

        let outer = NSStackView()
        outer.orientation = .vertical
        outer.alignment = .leading
        outer.spacing = 12

        // Title + Toolbar row
        let title = textLabel(L10n.t("实时运行控制台", "Live Runtime Console", lang: lang), font: Typo.largeTitle)
        let subtitle = textLabel(
            L10n.t("非阻塞文件流式捕获 run-larp-metal.sh 的 stdout / stderr；彩色高亮 UMA / MetalFX / 帧耗时 / 错误日志。",
                   "Non-blocking file-backed stream of run-larp-metal.sh stdout/stderr with UMA, MetalFX, frame-timing, and error highlighting.", lang: lang),
            font: Typo.smallCaption,
            color: .secondaryLabelColor
        )
        outer.addArrangedSubview(title)
        outer.addArrangedSubview(subtitle)

        statusHost.orientation = .horizontal
        statusHost.alignment = .centerY
        statusHost.spacing = 10
        rebuildHeaderControls()
        outer.addArrangedSubview(statusHost)
        statusHost.widthAnchor.constraint(equalTo: outer.widthAnchor).isActive = true

        // Filter & Legend bar
        filterField.placeholderString = L10n.t("筛选日志关键字（如 UMA、MetalFX、error、fps）…", "Filter logs (UMA, MetalFX, error, fps)…", lang: lang)
        filterField.target = self
        filterField.action = #selector(filterChanged)
        filterField.sendsSearchStringImmediately = true
        filterField.translatesAutoresizingMaskIntoConstraints = false
        filterField.widthAnchor.constraint(greaterThanOrEqualToConstant: 240).isActive = true

        let autoBtn = ActionButton(title: L10n.t("自动滚屏", "Auto-Scroll", lang: lang)) { [weak self] in
            self?.autoScroll.toggle()
        }
        autoBtn.setButtonType(.switch)
        autoBtn.state = autoScroll ? .on : .off
        autoBtn.controlSize = .small

        let legend = NSStackView(views: [
            badgePill("UMA", tint: .systemTeal),
            badgePill("Metal/FX", tint: .systemPurple),
            badgePill("Frame", tint: .systemGreen),
            badgePill("Warn/Err", tint: .systemRed),
        ])
        legend.orientation = .horizontal
        legend.spacing = 5

        let filterRow = NSStackView(views: [filterField, autoBtn, legend])
        filterRow.orientation = .horizontal
        filterRow.alignment = .centerY
        filterRow.spacing = 10
        outer.addArrangedSubview(filterRow)
        filterRow.widthAnchor.constraint(equalTo: outer.widthAnchor).isActive = true

        diagnosisBannerHost.translatesAutoresizingMaskIntoConstraints = false
        outer.addArrangedSubview(diagnosisBannerHost)
        diagnosisBannerHost.widthAnchor.constraint(equalTo: outer.widthAnchor).isActive = true

        // Console TextView inside dark card
        let consoleCard = CardView(radius: 12)
        consoleCard.fill = .consoleBackground
        consoleCard.border = NSColor.separatorColor
        consoleCard.borderWidth = 0.5

        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.font = Typo.mono
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = textView

        consoleCard.addSubview(scrollView)
        pin(scrollView, to: consoleCard, insets: NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4))
        consoleCard.heightAnchor.constraint(greaterThanOrEqualToConstant: 360).isActive = true
        outer.addArrangedSubview(consoleCard)
        consoleCard.widthAnchor.constraint(equalTo: outer.widthAnchor).isActive = true

        view.addSubview(outer)
        pin(outer, to: view, insets: NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24))
        renderedDiagnosis = nil
        renderedDiagnosisLang = nil
        needsFullRebuild = true
        pendingChunks = ""
        refreshConsoleText()
    }

    private func rebuildHeaderControls() {
        statusHost.arrangedSubviews.forEach {
            statusHost.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let lang = state.lang
        let running = state.runner.isRunning
        let statusView = statusLine(
            running
                ? L10n.t("运行中：\(state.runner.activeTitle ?? "larp")", "Running: \(state.runner.activeTitle ?? "larp")", lang: lang)
                : L10n.t("空闲", "Idle", lang: lang),
            color: running ? .systemGreen : .tertiaryLabelColor,
            extras: state.runner.activeLogURL.map { [$0.lastPathComponent] } ?? []
        )
        statusHost.addArrangedSubview(statusView)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statusHost.addArrangedSubview(spacer)

        if running {
            statusHost.addArrangedSubview(prominentButton(L10n.t("停止进程", "Stop Process", lang: lang), symbol: "stop.fill", tint: .systemRed) { [weak self] in
                self?.state.runner.stopActive()
            })
        } else {
            statusHost.addArrangedSubview(capsuleButton(L10n.t("启动游戏", "Launch", lang: lang), symbol: "play.fill") { [weak self] in
                guard let self else { return }
                if let err = self.state.launchGame() {
                    let alert = NSAlert()
                    alert.messageText = L10n.t("无法启动游戏", "Unable to Launch", lang: lang)
                    alert.informativeText = err
                    alert.runModal()
                }
            })
        }

        statusHost.addArrangedSubview(capsuleButton(L10n.t("清空", "Clear", lang: lang), symbol: "trash") { [weak self] in
            self?.state.clearConsole()
        })
        statusHost.addArrangedSubview(capsuleButton(L10n.t("导出日志…", "Export Log…", lang: lang), symbol: "square.and.arrow.up") { [weak self] in
            self?.exportLog()
        })
        statusHost.addArrangedSubview(capsuleButton(L10n.t("打开日志目录", "Open Logs", lang: lang), symbol: "folder") { [weak self] in
            guard let self else { return }
            let dir = LarpPaths.logsDir(self.state.config.larpMacRoot)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            NSWorkspace.shared.open(dir)
        })
    }

    @objc private func filterChanged() {
        filterWorkItem?.cancel()
        let nextFilter = filterField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.filterText = nextFilter
            self.needsFullRebuild = true
            self.pendingChunks = ""
            self.refreshConsoleText()
        }
        filterWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
    }

    private func handleConsoleUpdate(_ note: Notification) {
        updateDiagnosisBannerIfNeeded()
        if (note.userInfo?["diagnosisOnly"] as? Bool) == true {
            return
        }
        let reset = (note.userInfo?["reset"] as? Bool) ?? false
        if reset || !filterText.isEmpty || isShowingPlaceholder {
            needsFullRebuild = true
            pendingChunks = ""
        } else if let chunk = note.userInfo?["chunk"] as? String, !chunk.isEmpty {
            pendingChunks.append(chunk)
            if pendingChunks.utf8.count > maxDisplayChars {
                needsFullRebuild = true
                pendingChunks = ""
            }
        } else {
            needsFullRebuild = true
            pendingChunks = ""
        }

        // Defer rendering while this console tab is not visible so hidden tabs spend zero CPU.
        guard view.window != nil else { return }
        scheduleCoalescedFlush()
    }

    private func scheduleCoalescedFlush() {
        guard flushWorkItem == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.flushWorkItem = nil
            self.flushPendingConsoleUpdates()
        }
        flushWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func flushPendingConsoleUpdates() {
        flushWorkItem?.cancel()
        flushWorkItem = nil
        updateDiagnosisBannerIfNeeded()

        if needsFullRebuild {
            refreshConsoleText()
            return
        }
        guard !pendingChunks.isEmpty else { return }
        let delta = pendingChunks
        pendingChunks = ""

        if !filterText.isEmpty || isShowingPlaceholder {
            refreshConsoleText()
            return
        }

        guard let storage = textView.textStorage else {
            refreshConsoleText()
            return
        }
        let appended = Self.formatHighlightedText(delta, filterNeedle: "")
        storage.beginEditing()
        storage.append(appended)
        if storage.length > maxDisplayChars {
            let overflow = storage.length - targetDisplayChars
            let ns = storage.string as NSString
            let searchRange = NSRange(location: overflow, length: min(4096, storage.length - overflow))
            let nl = ns.range(of: "\n", options: [], range: searchRange)
            let trimLen = (nl.location != NSNotFound) ? (nl.location + 1) : overflow
            if trimLen > 0 && trimLen < storage.length {
                storage.deleteCharacters(in: NSRange(location: 0, length: trimLen))
            }
        }
        storage.endEditing()
        if autoScroll {
            textView.scrollToEndOfDocument(nil)
        }
    }

    private func updateDiagnosisBannerIfNeeded() {
        let lang = state.lang
        let diag = state.lastExitDiagnosis
        guard diag != renderedDiagnosis || lang != renderedDiagnosisLang else { return }
        renderedDiagnosis = diag
        renderedDiagnosisLang = lang
        diagnosisBannerHost.subviews.forEach { $0.removeFromSuperview() }
        if let diag {
            let isErr = !diag.contains("0")
            let notice = noticeView(
                symbol: isErr ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
                tint: isErr ? .systemOrange : .systemGreen,
                title: L10n.t("退出诊断", "Exit Diagnosis", lang: lang),
                text: diag
            )
            diagnosisBannerHost.addSubview(notice)
            pin(notice, to: diagnosisBannerHost)
        }
    }

    private static func color(for kind: LogHighlightKind) -> NSColor {
        switch kind {
        case .error: return NSColor(red: 1.0, green: 0.45, blue: 0.45, alpha: 1.0)
        case .warning: return NSColor(red: 1.0, green: 0.78, blue: 0.36, alpha: 1.0)
        case .uma: return NSColor(red: 0.36, green: 0.88, blue: 0.90, alpha: 1.0)
        case .metal: return NSColor(red: 0.78, green: 0.64, blue: 1.0, alpha: 1.0)
        case .frameTiming: return NSColor(red: 0.48, green: 0.92, blue: 0.56, alpha: 1.0)
        case .normal: return NSColor(white: 0.88, alpha: 1.0)
        }
    }

    private static func formatHighlightedText(_ text: String, filterNeedle: String) -> NSMutableAttributedString {
        let attributed = NSMutableAttributedString()
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        for (idx, sub) in lines.enumerated() {
            let line = String(sub)
            if !filterNeedle.isEmpty && !line.lowercased().contains(filterNeedle) { continue }
            let suffix = (idx < lines.count - 1) ? "\n" : ""
            if line.isEmpty && suffix.isEmpty { continue }
            let color = Self.color(for: LarpDiagnostics.classifyLogLine(line))
            attributed.append(NSAttributedString(string: line + suffix, attributes: [
                .font: Typo.mono,
                .foregroundColor: color,
            ]))
        }
        return attributed
    }

    private func refreshConsoleText() {
        needsFullRebuild = false
        pendingChunks = ""
        updateDiagnosisBannerIfNeeded()

        let lang = state.lang
        let raw = state.consoleText
        let attributed: NSMutableAttributedString
        if raw.isEmpty {
            isShowingPlaceholder = true
            attributed = NSMutableAttributedString()
            let placeholder = L10n.t(
                "等待运行输出… 点击“启动游戏”或前往“环境体检”运行 --version / config 即可在此实时查看日志。",
                "Waiting for output… Launch a game or run --version / config in Health Check to stream live logs here.",
                lang: lang
            )
            attributed.append(NSAttributedString(string: placeholder, attributes: [
                .font: Typo.mono,
                .foregroundColor: NSColor(white: 0.58, alpha: 1.0),
            ]))
        } else {
            isShowingPlaceholder = false
            attributed = Self.formatHighlightedText(raw, filterNeedle: filterText.lowercased())
        }

        textView.textStorage?.setAttributedString(attributed)
        if autoScroll {
            textView.scrollToEndOfDocument(nil)
        }
    }

    private func exportLog() {
        let lang = state.lang
        let panel = NSSavePanel()
        panel.nameFieldStringValue = state.runner.activeLogURL?.lastPathComponent ?? "larp-mac-console.log"
        panel.allowedContentTypes = [.plainText]
        panel.prompt = L10n.t("导出日志", "Export Log", lang: lang)
        if panel.runModal() == .OK, let dest = panel.url {
            if let src = state.runner.activeLogURL, FileManager.default.fileExists(atPath: src.path) {
                try? FileManager.default.removeItem(at: dest)
                try? FileManager.default.copyItem(at: src, to: dest)
            } else {
                try? state.consoleText.write(to: dest, atomically: true, encoding: .utf8)
            }
        }
    }
}
