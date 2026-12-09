import Foundation

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/Launcher.swift (`ProgramOutput` file-backed live streaming & Wine process control)

/// Result of a completed one-shot or streaming process execution.
public struct ProcessRunResult: Equatable, Sendable {
    public let exitStatus: Int32
    public let output: String
    public let logURL: URL
    public let durationSeconds: TimeInterval
}

/// Non-blocking process controller for `run-larp-metal.sh`, with file-backed streaming log capture
/// (matching `virtual-67/Virtual`'s `ProgramOutput` pattern so child output never blocks on pipe buffers).
public final class ProcessRunner {
    public static let didChangeState = Notification.Name("LarpMacLauncher.ProcessRunner.didChangeState")
    public static let didReceiveLogChunk = Notification.Name("LarpMacLauncher.ProcessRunner.didReceiveLogChunk")
    public static let didFinish = Notification.Name("LarpMacLauncher.ProcessRunner.didFinish")

    private struct ActiveSession {
        let process: Process
        let logURL: URL
        let startedAt: Date
        let title: String
        let larpMacRoot: String
        let outputTail: FileLogTailer
    }

    private let stateLock = NSLock()
    private var active: ActiveSession?
    public private(set) var lastLogURL: URL?

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return active != nil
    }

    public var activeTitle: String? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return active?.title
    }

    public var activeLogURL: URL? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return active?.logURL ?? lastLogURL
    }

    public init() {}

    /// Launch an invocation asynchronously, streaming stdout+stderr to `logsDir/<prefix>-<timestamp>.log`
    /// and delivering live chunks via `onOutput` (called on main queue) + `NotificationCenter`.
    @discardableResult
    public func startStreaming(
        invocation: LaunchInvocation,
        title: String,
        logPrefix: String = "larp-run",
        larpMacRoot: String = LarpPaths.defaultRoot,
        onOutput: ((String) -> Void)? = nil,
        onExit: ((ProcessRunResult) -> Void)? = nil
    ) throws -> URL {
        stateLock.lock()
        if active != nil {
            stateLock.unlock()
            throw RunnerError.alreadyRunning
        }
        stateLock.unlock()

        let logsDir = LarpPaths.logsDir(larpMacRoot)
        try FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        let logURL = logsDir.appendingPathComponent("\(logPrefix)-\(Self.timestamp()).log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let writeHandle = try FileHandle(forWritingTo: logURL)

        let header = """
        === Larp Mac Launcher · \(title) ===
        Start: \(ISO8601DateFormatter().string(from: Date()))
        Command: \(invocation.executablePath) \(invocation.arguments.joined(separator: " "))
        Overrides: \(invocation.environment.keys.sorted().map { "\($0)=\(invocation.environment[$0] ?? "")" }.joined(separator: " "))
        ========================================\n
        """
        if let headerData = header.data(using: .utf8) {
            try writeHandle.write(contentsOf: headerData)
        }

        let tailer = try FileLogTailer(logHandle: writeHandle, logURL: logURL) { chunk in
            DispatchQueue.main.async {
                onOutput?(chunk)
                NotificationCenter.default.post(
                    name: Self.didReceiveLogChunk,
                    object: self,
                    userInfo: ["chunk": chunk, "logURL": logURL]
                )
            }
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: invocation.executablePath)
        process.arguments = invocation.arguments
        process.currentDirectoryURL = URL(fileURLWithPath: invocation.workingDirectory)

        var mergedEnv = ProcessInfo.processInfo.environment
        for (k, v) in invocation.environment {
            mergedEnv[k] = v
        }
        process.environment = mergedEnv
        process.standardOutput = writeHandle
        process.standardError = writeHandle

        let startedAt = Date()
        process.terminationHandler = { [weak self] proc in
            let status = proc.terminationStatus
            let duration = Date().timeIntervalSince(startedAt)
            tailer.finish(status: status) {
                let fullOutput = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
                let result = ProcessRunResult(
                    exitStatus: status,
                    output: fullOutput,
                    logURL: logURL,
                    durationSeconds: duration
                )
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.stateLock.lock()
                    self.active = nil
                    self.lastLogURL = logURL
                    self.stateLock.unlock()
                    onExit?(result)
                    NotificationCenter.default.post(name: Self.didChangeState, object: self)
                    NotificationCenter.default.post(
                        name: Self.didFinish,
                        object: self,
                        userInfo: ["result": result]
                    )
                }
            }
        }

        do {
            try process.run()
        } catch {
            tailer.abort()
            throw error
        }

        stateLock.lock()
        active = ActiveSession(
            process: process,
            logURL: logURL,
            startedAt: startedAt,
            title: title,
            larpMacRoot: larpMacRoot,
            outputTail: tailer
        )
        lastLogURL = logURL
        stateLock.unlock()

        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.didChangeState, object: self)
        }
        return logURL
    }

    /// Gracefully terminate the active process: SIGTERM -> `wineserver -k` -> SIGKILL fallback.
    public func stopActive() {
        stateLock.lock()
        guard let session = active else {
            stateLock.unlock()
            return
        }
        stateLock.unlock()

        let proc = session.process
        let root = session.larpMacRoot
        if proc.isRunning {
            proc.terminate()
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 2.5) {
            if proc.isRunning {
                Self.killWineserver(larpMacRoot: root)
            }
        }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 5.0) {
            if proc.isRunning {
                kill(proc.processIdentifier, SIGKILL)
            }
        }
    }

    /// Run a short diagnostic invocation (e.g. `--version` or `config`) synchronously on a background thread
    /// and return its captured log, exit status, and duration. Does not interfere with an active game session.
    public static func runOneShot(
        invocation: LaunchInvocation,
        logPrefix: String = "larp-diag",
        larpMacRoot: String = LarpPaths.defaultRoot,
        timeoutSeconds: TimeInterval = 45
    ) throws -> ProcessRunResult {
        let logsDir = LarpPaths.logsDir(larpMacRoot)
        try FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        let logURL = logsDir.appendingPathComponent("\(logPrefix)-\(timestamp()).log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let writeHandle = try FileHandle(forWritingTo: logURL)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: invocation.executablePath)
        process.arguments = invocation.arguments
        process.currentDirectoryURL = URL(fileURLWithPath: invocation.workingDirectory)

        var mergedEnv = ProcessInfo.processInfo.environment
        for (k, v) in invocation.environment {
            mergedEnv[k] = v
        }
        process.environment = mergedEnv
        process.standardOutput = writeHandle
        process.standardError = writeHandle

        let startedAt = Date()
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }

        try process.run()
        let waitResult = done.wait(timeout: .now() + timeoutSeconds)
        if waitResult == .timedOut {
            process.terminate()
            killWineserver(larpMacRoot: larpMacRoot)
            _ = done.wait(timeout: .now() + 3)
            try? writeHandle.close()
            throw RunnerError.timedOut(timeoutSeconds)
        }
        try? writeHandle.close()
        let duration = Date().timeIntervalSince(startedAt)
        let output = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        return ProcessRunResult(
            exitStatus: process.terminationStatus,
            output: output,
            logURL: logURL,
            durationSeconds: duration
        )
    }

    /// Invoke CrossOver `wineserver -k` scoped strictly to `$LARP_MAC_ROOT/runtime/wineprefix-larp`.
    public static func killWineserver(larpMacRoot: String) {
        let serverURL = LarpPaths.wineserverBinaryURL(larpMacRoot)
        guard FileManager.default.isExecutableFile(atPath: serverURL.path) else { return }
        let proc = Process()
        proc.executableURL = serverURL
        proc.arguments = ["-k"]
        var env = ProcessInfo.processInfo.environment
        env["WINEPREFIX"] = LarpPaths.winePrefixURL(larpMacRoot).path
        env["TMPDIR"] = "\(larpMacRoot)/tmp"
        proc.environment = env
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return f.string(from: Date())
    }

    public enum RunnerError: LocalizedError {
        case alreadyRunning
        case timedOut(TimeInterval)

        public var errorDescription: String? {
            switch self {
            case .alreadyRunning:
                return "已有运行中的 larp 进程，请先停止当前会话。"
            case .timedOut(let s):
                return "命令执行超时（\(Int(s)) 秒）。"
            }
        }
    }
}

/// File-backed non-blocking live log tailer adapted from `virtual-67/Virtual`'s `ProgramOutput`.
private final class FileLogTailer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "LarpMacLauncher.FileLogTailer")
    private let logHandle: FileHandle
    private let readerHandle: FileHandle
    private let source: DispatchSourceFileSystemObject
    private let onChunk: (String) -> Void
    private var pollTimer: DispatchSourceTimer?

    init(logHandle: FileHandle, logURL: URL, onChunk: @escaping (String) -> Void) throws {
        self.logHandle = logHandle
        self.readerHandle = try FileHandle(forReadingFrom: logURL)
        self.onChunk = onChunk
        // Start from byte 0 so header + immediate output both appear in live console.
        try self.readerHandle.seek(toOffset: 0)
        let reader = self.readerHandle
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: reader.fileDescriptor,
            eventMask: [.extend, .write],
            queue: queue
        )
        self.source = src
        src.setEventHandler { [weak self] in self?.drain() }
        src.setCancelHandler { try? reader.close() }
        src.resume()

        // Supplementary lightweight poll every 250ms in case Wine flushes via mapped/inherited FD without vnode write event.
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.1, repeating: 0.25)
        timer.setEventHandler { [weak self] in self?.drain() }
        self.pollTimer = timer
        timer.resume()
    }

    func finish(status: Int32, completion: @escaping () -> Void) {
        queue.async {
            self.pollTimer?.cancel()
            self.pollTimer = nil
            if !self.source.isCancelled {
                self.drain()
                self.source.cancel()
            }
            let footer = "\n=== Exit Status: \(status) · \(ISO8601DateFormatter().string(from: Date())) ===\n"
            if let data = footer.data(using: .utf8) {
                try? self.logHandle.write(contentsOf: data)
            }
            try? self.logHandle.close()
            self.onChunk(footer)
            completion()
        }
    }

    func abort() {
        queue.sync {
            pollTimer?.cancel()
            pollTimer = nil
            if !source.isCancelled { source.cancel() }
            try? logHandle.close()
        }
    }

    private func drain() {
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
            let n = read(readerHandle.fileDescriptor, &buffer, buffer.count)
            if n > 0 {
                let text = String(decoding: buffer[0..<n], as: UTF8.self)
                onChunk(text)
            } else if n < 0 && errno == EINTR {
                continue
            } else {
                return
            }
        }
    }
}
