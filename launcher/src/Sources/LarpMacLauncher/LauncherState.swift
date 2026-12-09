import AppKit
import Foundation
import LarpLauncherCore

/// Shared reactive state coordinating `LauncherConfig`, `ProcessRunner`, `HealthSnapshot`, and console logs.
final class LauncherState {
    static let shared = LauncherState()

    static let didChangeConfig = Notification.Name("LarpMacLauncher.State.didChangeConfig")
    static let didChangeHealth = Notification.Name("LarpMacLauncher.State.didChangeHealth")
    static let didUpdateConsole = Notification.Name("LarpMacLauncher.State.didUpdateConsole")
    static let didRequestSection = Notification.Name("LarpMacLauncher.State.didRequestSection")

    let runner = ProcessRunner()
    private(set) var config: LauncherConfig
    private(set) var health: HealthSnapshot
    private(set) var lastPreset: LauncherPreset?
    private(set) var consoleText: String = ""
    private(set) var lastExitDiagnosis: String?
    private(set) var lastDiagnosticOutput: String = ""
    private(set) var isRunningDiagnostic = false

    /// Keep at most ~256 KiB in the in-memory live console buffer (trimming in 64 KiB chunks at newline boundaries
    /// to avoid O(N) front-removal on every chunk); complete logs are always streamed to `$LARP_MAC_ROOT/launcher/logs/`.
    private let maxConsoleBytes = 262_144
    private let targetConsoleBytes = 196_608

    private init() {
        let loaded = LauncherConfig.load()
        self.config = loaded
        self.health = LarpDiagnostics.inspectHealth(larpMacRoot: loaded.larpMacRoot)

        NotificationCenter.default.addObserver(forName: ProcessRunner.didReceiveLogChunk, object: runner, queue: .main) { [weak self] note in
            guard let self, let chunk = note.userInfo?["chunk"] as? String else { return }
            self.appendConsole(chunk)
        }
        NotificationCenter.default.addObserver(forName: ProcessRunner.didFinish, object: runner, queue: .main) { [weak self] note in
            guard let self, let result = note.userInfo?["result"] as? ProcessRunResult else { return }
            self.lastExitDiagnosis = LarpDiagnostics.diagnoseExit(status: result.exitStatus, output: result.output, lang: self.config.language)
            NotificationCenter.default.post(name: Self.didUpdateConsole, object: self, userInfo: ["diagnosisOnly": true])
        }
    }

    var lang: AppLanguage { config.language }

    func updateConfig(_ mutate: (inout LauncherConfig) -> Void, clearPreset: Bool = true) {
        mutate(&config)
        if clearPreset { lastPreset = nil }
        try? config.save(to: LarpPaths.configURL(config.larpMacRoot))
        NotificationCenter.default.post(name: Self.didChangeConfig, object: self)
    }

    func applyPreset(_ preset: LauncherPreset) {
        config.apply(preset: preset)
        lastPreset = preset
        try? config.save(to: LarpPaths.configURL(config.larpMacRoot))
        NotificationCenter.default.post(name: Self.didChangeConfig, object: self)
    }

    func toggleLanguage() {
        updateConfig({ $0.language = ($0.language == .zhHans) ? .en : .zhHans }, clearPreset: false)
    }

    func refreshHealth() {
        let root = config.larpMacRoot
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let snap = LarpDiagnostics.inspectHealth(larpMacRoot: root)
            DispatchQueue.main.async {
                guard let self else { return }
                self.health = snap
                NotificationCenter.default.post(name: Self.didChangeHealth, object: self)
            }
        }
    }

    func appendConsole(_ chunk: String) {
        guard !chunk.isEmpty else { return }
        consoleText.append(chunk)
        var didTrim = false
        let utf8Count = consoleText.utf8.count
        if utf8Count > maxConsoleBytes {
            let dropBytes = utf8Count - targetConsoleBytes
            if let cut = consoleText.utf8.index(consoleText.startIndex, offsetBy: dropBytes, limitedBy: consoleText.endIndex) {
                let startIdx: String.Index
                if let nl = consoleText[cut...].firstIndex(of: "\n") {
                    startIdx = consoleText.index(after: nl)
                } else {
                    startIdx = cut
                }
                consoleText = String(consoleText[startIdx...])
                didTrim = true
            }
        }
        NotificationCenter.default.post(
            name: Self.didUpdateConsole,
            object: self,
            userInfo: ["chunk": chunk, "reset": didTrim]
        )
    }

    func clearConsole() {
        consoleText = ""
        lastExitDiagnosis = nil
        NotificationCenter.default.post(name: Self.didUpdateConsole, object: self, userInfo: ["reset": true])
    }

    func requestSection(_ section: SidebarSection) {
        NotificationCenter.default.post(name: Self.didRequestSection, object: self, userInfo: ["section": section])
    }

    /// Start the configured game via `run-larp-metal.sh`, switching to Live Console.
    func launchGame() -> String? {
        let issues = CommandBuilder.validateForGameLaunch(config, lang: lang)
        if !issues.isEmpty {
            return issues.joined(separator: "\n")
        }
        let invocation = CommandBuilder.build(config: config, action: .runGame)
        let title = URL(fileURLWithPath: config.gameExecutable).lastPathComponent
        lastExitDiagnosis = nil
        do {
            try runner.startStreaming(
                invocation: invocation,
                title: title.isEmpty ? "larp" : title,
                logPrefix: "larp-\(config.consoleModel.rawValue)-\(config.buildVariant.rawValue)",
                larpMacRoot: config.larpMacRoot
            )
            requestSection(.console)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Execute a quick one-shot diagnostic command (`--version` or `config`) without blocking UI.
    func runQuickAction(_ action: LaunchAction, label: String, completion: ((ProcessRunResult?, Error?) -> Void)? = nil) {
        guard !isRunningDiagnostic else { return }
        isRunningDiagnostic = true
        let invocation = CommandBuilder.build(config: config, action: action)
        let root = config.larpMacRoot
        NotificationCenter.default.post(name: Self.didChangeHealth, object: self)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let result = try ProcessRunner.runOneShot(
                    invocation: invocation,
                    logPrefix: "diag-\(label)",
                    larpMacRoot: root,
                    timeoutSeconds: 45
                )
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isRunningDiagnostic = false
                    self.lastDiagnosticOutput = "$ \(invocation.arguments.joined(separator: " "))\n(exit \(result.exitStatus), \(String(format: "%.2fs", result.durationSeconds)))\n\n\(result.output)"
                    self.appendConsole("\n[\(label)] \(result.output)\n")
                    NotificationCenter.default.post(name: Self.didChangeHealth, object: self)
                    completion?(result, nil)
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isRunningDiagnostic = false
                    self.lastDiagnosticOutput = "Error: \(error.localizedDescription)"
                    NotificationCenter.default.post(name: Self.didChangeHealth, object: self)
                    completion?(nil, error)
                }
            }
        }
    }
}

enum SidebarSection: String, CaseIterable {
    case launchpad
    case umaTuning
    case metalfx
    case console
    case health

    func title(lang: AppLanguage) -> String {
        switch self {
        case .launchpad: return L10n.t("启动台", "Launchpad", lang: lang)
        case .umaTuning: return L10n.t("Apple Silicon & UMA", "Apple Silicon & UMA", lang: lang)
        case .metalfx: return L10n.t("MetalFX 超分与插帧", "MetalFX & Custom Env", lang: lang)
        case .console: return L10n.t("实时控制台", "Live Console", lang: lang)
        case .health: return L10n.t("环境体检与帧分析", "Health & Frame Report", lang: lang)
        }
    }

    var symbolName: String {
        switch self {
        case .launchpad: return "play.rectangle.fill"
        case .umaTuning: return "cpu.fill"
        case .metalfx: return "wand.and.stars"
        case .console: return "terminal.fill"
        case .health: return "stethoscope"
        }
    }
}
