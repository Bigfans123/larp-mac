import Foundation

/// Parsed JSON summary emitted by `$LARP_MAC_ROOT/repos/larp/tools/frame-report/frame_report.py`.
public struct FrameReportSummary: Codable, Equatable, Sendable {
    public let start: String
    public let end: String
    public let windows: Int
    public let frames: Int
    public let fps: Double
    public let medianWindowP95: Double
    public let worst: Double
    public let ms: Double?
    public let prep: Double?
    public let draws: Double?
    public let dropped: Double?
    public let gpu: Double?
    public let unsent: Double?
    public let queued: Double?
    public let copyWait: Double?
    public let bvh: Double?

    enum CodingKeys: String, CodingKey {
        case start, end, windows, frames, fps, worst, ms, prep, draws, dropped, gpu, unsent, queued, bvh
        case medianWindowP95 = "median_window_p95"
        case copyWait = "copy_wait"
    }

    public init(
        start: String, end: String, windows: Int, frames: Int, fps: Double,
        medianWindowP95: Double, worst: Double, ms: Double?, prep: Double?,
        draws: Double?, dropped: Double?, gpu: Double?, unsent: Double?,
        queued: Double?, copyWait: Double?, bvh: Double?
    ) {
        self.start = start
        self.end = end
        self.windows = windows
        self.frames = frames
        self.fps = fps
        self.medianWindowP95 = medianWindowP95
        self.worst = worst
        self.ms = ms
        self.prep = prep
        self.draws = draws
        self.dropped = dropped
        self.gpu = gpu
        self.unsent = unsent
        self.queued = queued
        self.copyWait = copyWait
        self.bvh = bvh
    }
}

/// Output paths and parsed summary from running `frame_report.py`.
public struct FrameReportOutput: Equatable, Sendable {
    public let summary: FrameReportSummary
    public let jsonURL: URL
    public let csvURL: URL
    public let rawJSON: String
}

/// A/B comparison deltas between Baseline (A) and Candidate (B).
public struct FrameReportDiff: Equatable, Sendable {
    public let fpsDelta: Double
    public let fpsPercentChange: Double
    public let msDelta: Double?
    public let p95Delta: Double
    public let worstDelta: Double
    public let gpuDelta: Double?
    public let copyWaitDelta: Double?
}

/// Auto-detected presentation window time range from a `larp` log file.
public struct DetectedLogWindowRange: Equatable, Sendable {
    public let startISO: String
    public let endISO: String
    public let windowCount: Int
}

/// Swift bridge for `$LARP_MAC_ROOT/repos/larp/tools/frame-report/frame_report.py`.
public enum FrameReportRunner {
    /// Scan a log file for `times between presents over` lines and extract an inclusive start & exclusive end (+1s) ISO UTC range.
    public static func detectTimestampRange(in logURL: URL) -> DetectedLogWindowRange? {
        guard let text = try? String(contentsOf: logURL, encoding: .utf8) else { return nil }
        let ansi = try? NSRegularExpression(pattern: #"\x1b\[[0-9;]*m"#)
        let tsRegex = try? NSRegularExpression(
            pattern: #"^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,6})?(?:Z|[+-](?:[01]\d|2[0-3]):[0-5]\d))"#
        )
        var timestamps: [String] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line: String
            if let ansi {
                let ns = rawLine as NSString
                line = ansi.stringByReplacingMatches(in: rawLine, range: NSRange(location: 0, length: ns.length), withTemplate: "")
            } else {
                line = rawLine
            }
            guard line.contains("times between presents over ") else { continue }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let ns = trimmed as NSString
            if let match = tsRegex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: ns.length)),
               match.numberOfRanges > 1 {
                timestamps.append(ns.substring(with: match.range(at: 1)))
            }
        }
        guard let first = timestamps.first, let last = timestamps.last else { return nil }
        let exclusiveEnd = addSeconds(toISO: last, seconds: 1) ?? last
        return DetectedLogWindowRange(startISO: first, endISO: exclusiveEnd, windowCount: timestamps.count)
    }

    /// Invoke `python3 frame_report.py <log> <start> <end> <outputStem>` and decode the resulting JSON summary.
    public static func generate(
        logURL: URL,
        startISO: String,
        endISO: String,
        outputName: String,
        larpMacRoot: String = LarpPaths.defaultRoot
    ) throws -> FrameReportOutput {
        let scriptURL = LarpPaths.frameReportScriptURL(larpMacRoot)
        guard FileManager.default.fileExists(atPath: scriptURL.path) else {
            throw ReportError.scriptNotFound(scriptURL.path)
        }
        let reportsDir = LarpPaths.reportsDir(larpMacRoot)
        try FileManager.default.createDirectory(at: reportsDir, withIntermediateDirectories: true)

        let cleanStem = sanitizeStem(outputName)
        let stemURL = reportsDir.appendingPathComponent(cleanStem)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = [scriptURL.path, logURL.path, startISO.trimmingCharacters(in: .whitespaces), endISO.trimmingCharacters(in: .whitespaces), stemURL.path]
        var env = ProcessInfo.processInfo.environment
        env["TMPDIR"] = "\(larpMacRoot)/tmp"
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        try proc.run()
        proc.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let stdoutStr = String(decoding: outData, as: UTF8.self)
        let stderrStr = String(decoding: errData, as: UTF8.self)

        guard proc.terminationStatus == 0 else {
            let msg = stderrStr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ReportError.executionFailed(msg.isEmpty ? stdoutStr : msg)
        }

        let jsonURL = stemURL.appendingPathExtension("json")
        let csvURL = stemURL.appendingPathExtension("csv")
        let jsonData = try Data(contentsOf: jsonURL)
        let summary = try JSONDecoder().decode(FrameReportSummary.self, from: jsonData)
        return FrameReportOutput(
            summary: summary,
            jsonURL: jsonURL,
            csvURL: csvURL,
            rawJSON: String(decoding: jsonData, as: UTF8.self)
        )
    }

    /// Load an existing `.json` report previously produced by `frame_report.py`.
    public static func loadSummary(from jsonURL: URL) throws -> FrameReportSummary {
        let data = try Data(contentsOf: jsonURL)
        return try JSONDecoder().decode(FrameReportSummary.self, from: data)
    }

    /// Compute candidate-vs-baseline performance deltas (B - A).
    public static func compare(baseline: FrameReportSummary, candidate: FrameReportSummary) -> FrameReportDiff {
        let fpsDelta = candidate.fps - baseline.fps
        let fpsPct = baseline.fps > 0 ? (fpsDelta / baseline.fps) * 100.0 : 0.0
        let msDelta: Double? = (baseline.ms != nil && candidate.ms != nil) ? (candidate.ms! - baseline.ms!) : nil
        let gpuDelta: Double? = (baseline.gpu != nil && candidate.gpu != nil) ? (candidate.gpu! - baseline.gpu!) : nil
        let copyDelta: Double? = (baseline.copyWait != nil && candidate.copyWait != nil) ? (candidate.copyWait! - baseline.copyWait!) : nil
        return FrameReportDiff(
            fpsDelta: fpsDelta,
            fpsPercentChange: fpsPct,
            msDelta: msDelta,
            p95Delta: candidate.medianWindowP95 - baseline.medianWindowP95,
            worstDelta: candidate.worst - baseline.worst,
            gpuDelta: gpuDelta,
            copyWaitDelta: copyDelta
        )
    }

    private static func sanitizeStem(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let s = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return s.isEmpty ? "report-\(Int(Date().timeIntervalSince1970))" : s
    }

    private static func addSeconds(toISO iso: String, seconds: TimeInterval) -> String? {
        let fFrac = ISO8601DateFormatter()
        fFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fPlain = ISO8601DateFormatter()
        fPlain.formatOptions = [.withInternetDateTime]
        guard let date = fFrac.date(from: iso) ?? fPlain.date(from: iso) else { return nil }
        let next = date.addingTimeInterval(seconds)
        fPlain.timeZone = TimeZone(secondsFromGMT: 0)
        return fPlain.string(from: next)
    }

    public enum ReportError: LocalizedError {
        case scriptNotFound(String)
        case executionFailed(String)

        public var errorDescription: String? {
            switch self {
            case .scriptNotFound(let p): return "未找到 frame_report.py：\(p)"
            case .executionFailed(let msg): return "frame_report.py 执行失败：\(msg)"
            }
        }
    }
}
