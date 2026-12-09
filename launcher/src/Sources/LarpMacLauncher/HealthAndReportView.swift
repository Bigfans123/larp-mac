import AppKit
import LarpLauncherCore
import UniformTypeIdentifiers

/// Environment Health Check, Safe External-Disk Cache Cleanup, and visual `frame_report.py` workbench.
final class HealthAndReportController: NSViewController {
    private let state: LauncherState
    private let scrollView = NSScrollView()
    private let contentStack = NSStackView()
    private var observers: [NSObjectProtocol] = []

    // Frame report form state
    private var selectedLogPath: String = ""
    private var startISO: String = ""
    private var endISO: String = ""
    private var outputStem: String = "report-\(Int(Date().timeIntervalSince1970))"
    private var lastReport: FrameReportOutput?
    private var reportError: String?

    // A/B comparison state
    private var baselineReportURL: URL?
    private var candidateReportURL: URL?
    private var comparisonDiff: (baseline: FrameReportSummary, candidate: FrameReportSummary, diff: FrameReportDiff)?

    init(state: LauncherState) {
        self.state = state
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    override func loadView() {
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        self.view = root

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        let doc = FlippedContentView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = doc

        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 18
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(contentStack)

        root.addSubview(scrollView)
        pin(scrollView, to: root)
        NSLayoutConstraint.activate([
            doc.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            contentStack.topAnchor.constraint(equalTo: doc.topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(equalTo: doc.trailingAnchor, constant: -24),
            contentStack.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -28),
        ])

        observe()
        rebuild()
    }

    private func observe() {
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didChangeHealth, object: state, queue: .main) { [weak self] _ in
            self?.rebuild()
        })
        observers.append(NotificationCenter.default.addObserver(forName: LauncherState.didChangeConfig, object: state, queue: .main) { [weak self] _ in
            self?.rebuild()
        })
    }

    func rebuild() {
        contentStack.arrangedSubviews.forEach {
            contentStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let lang = state.lang
        let health = state.health

        // Page Header
        contentStack.addArrangedSubview(textLabel(L10n.t("环境体检与帧时间分析", "Health Check & Frame Analysis", lang: lang), font: Typo.largeTitle))

        // 1. One-Click Actions Row
        let actionsRow = NSStackView(views: [
            prominentButton(L10n.t("运行 --version", "Run --version", lang: lang), symbol: "checkmark.seal.fill") { [weak self] in
                self?.state.runQuickAction(.version, label: "version")
            },
            capsuleButton(L10n.t("运行 config 检查", "Run config", lang: lang), symbol: "list.bullet.rectangle") { [weak self] in
                self?.state.runQuickAction(.showConfig, label: "config")
            },
            capsuleButton(L10n.t("刷新体检状态", "Refresh Audit", lang: lang), symbol: "arrow.clockwise") { [weak self] in
                self?.state.refreshHealth()
            },
            capsuleButton(L10n.t("清理可重建缓存（保留存档）", "Clear Caches (Keep Saves)", lang: lang), symbol: "sparkles.rectangle.stack") { [weak self] in
                self?.confirmAndClearCaches()
            },
        ])
        actionsRow.orientation = .horizontal
        actionsRow.spacing = 10
        actionsRow.alignment = .centerY
        contentStack.addArrangedSubview(actionsRow)

        if state.isRunningDiagnostic {
            let spinner = NSProgressIndicator()
            spinner.style = .spinning
            spinner.controlSize = .small
            spinner.startAnimation(nil)
            let busyRow = NSStackView(views: [spinner, textLabel(L10n.t("正在执行 run-larp-metal.sh 体检命令…", "Running run-larp-metal.sh diagnostic…", lang: lang), font: Typo.caption, color: .secondaryLabelColor)])
            busyRow.orientation = .horizontal
            busyRow.spacing = 8
            contentStack.addArrangedSubview(busyRow)
        }

        if !state.lastDiagnosticOutput.isEmpty {
            let diagCard = CardView(radius: 12)
            diagCard.fill = .consoleBackground
            let outLabel = textLabel(state.lastDiagnosticOutput, font: Typo.mono, color: NSColor(white: 0.90, alpha: 1.0), wraps: true)
            outLabel.isSelectable = true
            diagCard.addSubview(outLabel)
            pin(outLabel, to: diagCard, insets: NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
            contentStack.addArrangedSubview(diagCard)
            diagCard.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true
        }

        // 2. External Drive Storage & Safe Cache Status
        contentStack.addArrangedSubview(sectionHeader(
            L10n.t("外置盘空间与缓存占用 (larp-mac)", "External Drive Capacity & Cache Footprint", lang: lang),
            subtitle: L10n.t("严格遵循外置盘隔离：所有构建、缓存与日志均位于 larp-mac；清理缓存绝不触碰 runtime/larp-data 存档。",
                             "Strictly external-drive isolated; cache cleanup never touches runtime/larp-data saves.", lang: lang)
        ))

        let storage = health.storage
        let storageRow = NSStackView(views: [
            metricTile(
                title: L10n.t("外置盘可用空间", "External Free Space", lang: lang),
                value: L10n.formatBytes(storage.volumeAvailableBytes),
                subtitle: L10n.t("总计 \(L10n.formatBytes(storage.volumeTotalBytes))", "Total \(L10n.formatBytes(storage.volumeTotalBytes))", lang: lang),
                tint: .systemGreen
            ),
            metricTile(
                title: L10n.t("着色器 & 管线缓存", "Shader & Pipeline Cache", lang: lang),
                value: L10n.formatBytes(storage.cleanableCacheBytes),
                subtitle: "larp-cache + metal-archives",
                tint: .systemTeal
            ),
            metricTile(
                title: L10n.t("启动器运行日志", "Launcher Logs", lang: lang),
                value: L10n.formatBytes(storage.launcherLogsBytes),
                subtitle: "launcher/logs",
                tint: .labelColor
            ),
            metricTile(
                title: L10n.t("游戏存档（受保护）", "Saves (Protected)", lang: lang),
                value: L10n.formatBytes(storage.larpDataSavesBytes),
                subtitle: "runtime/larp-data",
                tint: .systemBlue
            ),
        ])
        storageRow.orientation = .horizontal
        storageRow.distribution = .fillEqually
        storageRow.spacing = 10
        contentStack.addArrangedSubview(storageRow)
        storageRow.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true

        // 3. Runtime & Metal Overlay Integrity Checklist
        contentStack.addArrangedSubview(sectionHeader(
            L10n.t("运行时与 Metal Overlay 文件检测", "Runtime & Metal Overlay Audit", lang: lang),
            subtitle: L10n.t("只读校验 CrossOver Wine、UMA/官方 larp.exe、VIne d3d12/dxgi 及 MetalFX victoryfx 组件状态。",
                             "Read-only audit of CrossOver Wine, UMA/Official larp.exe, VIne d3d12/dxgi, and MetalFX victoryfx files.", lang: lang)
        ))

        let dateFmt = DateFormatter()
        dateFmt.dateFormat = "yyyy-MM-dd HH:mm"
        let artifactRows: [NSView] = health.artifacts.map { item in
            let meta = item.exists
                ? "\(L10n.formatBytes(item.sizeBytes)) · \(item.modifiedAt.map { dateFmt.string(from: $0) } ?? "")"
                : L10n.t("缺失", "Missing", lang: lang)
            return formRow(
                title: item.name,
                subtitle: item.path,
                value: badgePill(meta, symbol: item.exists ? "checkmark.circle.fill" : "exclamationmark.triangle.fill", tint: item.exists ? .systemGreen : .systemOrange)
            )
        }
        let artifactList = GroupedList(rows: artifactRows)
        contentStack.addArrangedSubview(artifactList)
        artifactList.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true

        // 4. Visual frame_report.py Integration
        contentStack.addArrangedSubview(sectionHeader(
            L10n.t("帧时间对比报告生成器 (tools/frame-report/frame_report.py)", "Frame Timing Report Workbench (frame_report.py)", lang: lang),
            subtitle: L10n.t("选择含 presentation summary 的运行日志，自动提取 UTC 时间段并调用 frame_report.py 输出 CSV/JSON 与 A/B 对比。",
                             "Select a run log containing presentation summaries, auto-detect UTC range, and run frame_report.py for CSV/JSON and A/B diffs.", lang: lang)
        ))

        let reportForm = buildFrameReportSection()
        contentStack.addArrangedSubview(reportForm)
        reportForm.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true
    }

    private func buildFrameReportSection() -> NSView {
        let lang = state.lang
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12

        // Log file picker row (quick recent-logs dropdown + manual browse + auto-detect)
        let recentLogs = listRecentLogFiles()
        var logControlViews: [NSView] = []
        if !recentLogs.isEmpty {
            let titles = [L10n.t("最近日志…", "Recent Logs…", lang: lang)] + recentLogs.map(\.lastPathComponent)
            let recentPop = ActionPopUp(items: titles, selectedIndex: 0) { [weak self] idx in
                guard idx > 0, idx - 1 < recentLogs.count else { return }
                self?.selectedLogPath = recentLogs[idx - 1].path
                self?.autoDetectRange()
            }
            recentPop.translatesAutoresizingMaskIntoConstraints = false
            recentPop.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
            logControlViews.append(recentPop)
        }
        let browseLogBtn = capsuleButton(L10n.t("选择日志…", "Pick Log…", lang: lang), symbol: "doc.text") { [weak self] in
            self?.pickLogFile()
        }
        let detectBtn = capsuleButton(L10n.t("自动识别时间段", "Auto-Detect Range", lang: lang), symbol: "clock.badge.checkmark") { [weak self] in
            self?.autoDetectRange()
        }
        logControlViews.append(contentsOf: [browseLogBtn, detectBtn])
        let logControls = NSStackView(views: logControlViews)
        logControls.orientation = .horizontal
        logControls.spacing = 8

        let logRow = formRow(
            title: L10n.t("运行日志文件 (.log)", "Run Log File (.log)", lang: lang),
            subtitle: selectedLogPath.isEmpty ? L10n.t("未选择日志文件", "No log file chosen", lang: lang) : selectedLogPath,
            control: logControls
        )

        let startField = ActionTextField(text: startISO, placeholder: "2026-12-07T06:00:00Z", width: 220) { [weak self] val in
            self?.startISO = val
        }
        startField.font = Typo.mono
        let startRow = formRow(
            title: L10n.t("起始时间 (ISO UTC，含)", "Start Timestamp (ISO UTC, inclusive)", lang: lang),
            control: startField
        )

        let endField = ActionTextField(text: endISO, placeholder: "2026-12-07T06:05:00Z", width: 220) { [weak self] val in
            self?.endISO = val
        }
        endField.font = Typo.mono
        let endRow = formRow(
            title: L10n.t("结束时间 (ISO UTC，不含)", "End Timestamp (ISO UTC, exclusive)", lang: lang),
            control: endField
        )

        let stemField = ActionTextField(text: outputStem, placeholder: "uma-vs-official-01", width: 200) { [weak self] val in
            self?.outputStem = val
        }
        stemField.font = Typo.mono
        let runReportBtn = prominentButton(L10n.t("生成帧时间报告", "Generate Report", lang: lang), symbol: "chart.bar.xaxis") { [weak self] in
            self?.runFrameReport()
        }
        let stemControls = NSStackView(views: [stemField, runReportBtn])
        stemControls.orientation = .horizontal
        stemControls.spacing = 10
        let stemRow = formRow(
            title: L10n.t("报告输出名称", "Report Output Stem", lang: lang),
            subtitle: LarpPaths.reportsDir(state.config.larpMacRoot).path,
            control: stemControls
        )

        let formList = GroupedList(rows: [logRow, startRow, endRow, stemRow])
        stack.addArrangedSubview(formList)
        formList.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        if let err = reportError {
            let errNotice = noticeView(symbol: "xmark.octagon.fill", tint: .systemRed, title: L10n.t("报告生成失败", "Report Error", lang: lang), text: err)
            stack.addArrangedSubview(errNotice)
            errNotice.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        if let report = lastReport {
            let s = report.summary
            let metrics = NSStackView(views: [
                metricTile(title: "FPS", value: String(format: "%.2f", s.fps), subtitle: "\(s.frames) frames / \(s.windows) win", tint: .systemGreen),
                metricTile(title: L10n.t("平均帧耗时", "Mean Frame", lang: lang), value: s.ms.map { String(format: "%.2f ms", $0) } ?? "—", subtitle: s.draws.map { String(format: "%.0f draws", $0) }, tint: .controlAccentColor),
                metricTile(title: L10n.t("窗口 P95 中位", "Median Win P95", lang: lang), value: String(format: "%.2f ms", s.medianWindowP95), subtitle: String(format: "Worst %.2f ms", s.worst), tint: .systemOrange),
                metricTile(title: L10n.t("GPU 图形队列", "GPU Queue", lang: lang), value: s.gpu.map { String(format: "%.2f ms", $0) } ?? "N/A", subtitle: s.copyWait.map { String(format: "CopyWait %.2f ms", $0) } ?? "LARP_CARD_TIMES=1", tint: .systemPurple),
            ])
            metrics.orientation = .horizontal
            metrics.distribution = .fillEqually
            metrics.spacing = 10
            stack.addArrangedSubview(metrics)
            metrics.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

            let openBtns = NSStackView(views: [
                capsuleButton(L10n.t("在 Finder 显示报告", "Reveal in Finder", lang: lang), symbol: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([report.jsonURL, report.csvURL])
                },
                capsuleButton(L10n.t("设为 A/B 基准 (A)", "Set as Baseline (A)", lang: lang), symbol: "a.circle") { [weak self] in
                    self?.baselineReportURL = report.jsonURL
                    self?.recomputeDiff()
                },
                capsuleButton(L10n.t("设为 A/B 对比 (B)", "Set as Candidate (B)", lang: lang), symbol: "b.circle") { [weak self] in
                    self?.candidateReportURL = report.jsonURL
                    self?.recomputeDiff()
                },
            ])
            openBtns.orientation = .horizontal
            openBtns.spacing = 8
            stack.addArrangedSubview(openBtns)
        }

        // A/B Report Comparison card
        let abBtnA = capsuleButton(L10n.t("选择基准 JSON (A)…", "Pick Baseline JSON (A)…", lang: lang), symbol: "a.circle") { [weak self] in
            self?.pickReportJSON(isBaseline: true)
        }
        let abBtnB = capsuleButton(L10n.t("选择对比 JSON (B)…", "Pick Candidate JSON (B)…", lang: lang), symbol: "b.circle") { [weak self] in
            self?.pickReportJSON(isBaseline: false)
        }
        let abRow = formRow(
            title: L10n.t("A/B 帧时间报告对比", "A/B Frame Report Comparison", lang: lang),
            subtitle: "A: \(baselineReportURL?.lastPathComponent ?? "—")   vs   B: \(candidateReportURL?.lastPathComponent ?? "—")",
            control: {
                let s = NSStackView(views: [abBtnA, abBtnB])
                s.orientation = .horizontal
                s.spacing = 8
                return s
            }()
        )
        let abList = GroupedList(rows: [abRow])
        stack.addArrangedSubview(abList)
        abList.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        if let cmp = comparisonDiff {
            let d = cmp.diff
            let signFps = d.fpsDelta >= 0 ? "+" : ""
            let signP95 = d.p95Delta >= 0 ? "+" : ""
            let diffRow = NSStackView(views: [
                metricTile(
                    title: "Δ FPS (B - A)",
                    value: String(format: "%@%.2f (%@%.1f%%)", signFps, d.fpsDelta, signFps, d.fpsPercentChange),
                    subtitle: String(format: "%.2f → %.2f", cmp.baseline.fps, cmp.candidate.fps),
                    tint: d.fpsDelta >= 0 ? .systemGreen : .systemRed
                ),
                metricTile(
                    title: "Δ P95 (B - A)",
                    value: String(format: "%@%.2f ms", signP95, d.p95Delta),
                    subtitle: String(format: "%.2f → %.2f ms", cmp.baseline.medianWindowP95, cmp.candidate.medianWindowP95),
                    tint: d.p95Delta <= 0 ? .systemGreen : .systemOrange
                ),
                metricTile(
                    title: "Δ Worst Frame",
                    value: String(format: "%+.2f ms", d.worstDelta),
                    subtitle: String(format: "%.2f → %.2f ms", cmp.baseline.worst, cmp.candidate.worst),
                    tint: d.worstDelta <= 0 ? .systemGreen : .systemOrange
                ),
            ])
            diffRow.orientation = .horizontal
            diffRow.distribution = .fillEqually
            diffRow.spacing = 10
            stack.addArrangedSubview(diffRow)
            diffRow.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        return stack
    }

    private func listRecentLogFiles() -> [URL] {
        let dir = LarpPaths.logsDir(state.config.larpMacRoot)
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        guard let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys) else { return [] }
        return items
            .filter { $0.pathExtension.lowercased() == "log" }
            .sorted { a, b in
                let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return da > db
            }
            .prefix(10)
            .map { $0 }
    }

    private func pickLogFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.directoryURL = LarpPaths.logsDir(state.config.larpMacRoot)
        if panel.runModal() == .OK, let url = panel.url {
            selectedLogPath = url.path
            autoDetectRange()
        }
    }

    private func autoDetectRange() {
        guard !selectedLogPath.isEmpty else { return }
        if let detected = FrameReportRunner.detectTimestampRange(in: URL(fileURLWithPath: selectedLogPath)) {
            startISO = detected.startISO
            endISO = detected.endISO
            reportError = nil
        } else {
            reportError = L10n.t("未在该日志中检测到 'times between presents over' 帧耗时窗口记录。", "No 'times between presents over' presentation summaries found in this log.", lang: state.lang)
        }
        rebuild()
    }

    private func runFrameReport() {
        guard !selectedLogPath.isEmpty, !startISO.isEmpty, !endISO.isEmpty else {
            reportError = L10n.t("请先选择日志并填写起止 ISO UTC 时间戳。", "Please select a log and fill start/end ISO UTC timestamps.", lang: state.lang)
            rebuild()
            return
        }
        let stem = outputStem.isEmpty ? "report-\(Int(Date().timeIntervalSince1970))" : outputStem
        do {
            let out = try FrameReportRunner.generate(
                logURL: URL(fileURLWithPath: selectedLogPath),
                startISO: startISO,
                endISO: endISO,
                outputName: stem,
                larpMacRoot: state.config.larpMacRoot
            )
            lastReport = out
            reportError = nil
            outputStem = "report-\(Int(Date().timeIntervalSince1970))"
        } catch {
            reportError = error.localizedDescription
        }
        rebuild()
    }

    private func pickReportJSON(isBaseline: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]
        panel.directoryURL = LarpPaths.reportsDir(state.config.larpMacRoot)
        if panel.runModal() == .OK, let url = panel.url {
            if isBaseline { baselineReportURL = url } else { candidateReportURL = url }
            recomputeDiff()
        }
    }

    private func recomputeDiff() {
        if let a = baselineReportURL, let b = candidateReportURL,
           let sumA = try? FrameReportRunner.loadSummary(from: a),
           let sumB = try? FrameReportRunner.loadSummary(from: b) {
            comparisonDiff = (sumA, sumB, FrameReportRunner.compare(baseline: sumA, candidate: sumB))
        }
        rebuild()
    }

    private func confirmAndClearCaches() {
        let lang = state.lang
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.t("确认清理可重建缓存？", "Clear Rebuildable Caches?", lang: lang)
        alert.informativeText = L10n.t(
            "将清理 runtime/larp-cache 与 cache/victory/metal-archives 中的着色器及管线缓存（当前约 \(L10n.formatBytes(state.health.storage.cleanableCacheBytes))）。\n\n您的游戏存档目录 runtime/larp-data 受到严格保护，绝不会被删除。",
            "This clears shader/pipeline caches in runtime/larp-cache and cache/victory/metal-archives (\(L10n.formatBytes(state.health.storage.cleanableCacheBytes))).\n\nYour game saves in runtime/larp-data are strictly protected and will NEVER be deleted.",
            lang: lang
        )
        alert.addButton(withTitle: L10n.t("清理缓存", "Clear Caches", lang: lang))
        alert.addButton(withTitle: L10n.t("取消", "Cancel", lang: lang))
        if alert.runModal() == .alertFirstButtonReturn {
            do {
                let freed = try LarpDiagnostics.clearRebuildableCaches(larpMacRoot: state.config.larpMacRoot)
                state.refreshHealth()
                let done = NSAlert()
                done.messageText = L10n.t("缓存已清理", "Caches Cleared", lang: lang)
                done.informativeText = L10n.t("已释放 \(L10n.formatBytes(freed)) 空间，游戏存档完整无损。", "Freed \(L10n.formatBytes(freed)). Game saves remain untouched.", lang: lang)
                done.runModal()
            } catch {
                let err = NSAlert()
                err.messageText = L10n.t("清理失败", "Cleanup Failed", lang: lang)
                err.informativeText = error.localizedDescription
                err.runModal()
            }
        }
    }
}
