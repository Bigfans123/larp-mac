import Foundation

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/LaunchDiagnostics.swift
// Extended with Apple Silicon UMA, VIne Metal Overlay, and external-disk cache inspection.

/// Status of an individual runtime or overlay artifact.
public struct ArtifactCheckItem: Equatable, Sendable {
    public let name: String
    public let path: String
    public let exists: Bool
    public let sizeBytes: UInt64
    public let modifiedAt: Date?
    public let category: String
}

/// External disk usage & cache breakdown under `$LARP_MAC_ROOT`.
public struct StorageReport: Equatable, Sendable {
    public let volumePath: String
    public let volumeTotalBytes: UInt64
    public let volumeAvailableBytes: UInt64
    public let larpCacheBytes: UInt64
    public let metalArchivesBytes: UInt64
    public let launcherLogsBytes: UInt64
    public let larpDataSavesBytes: UInt64 // Protected — never deleted by cache cleanup!

    public var cleanableCacheBytes: UInt64 {
        larpCacheBytes + metalArchivesBytes
    }
}

/// Complete environment health snapshot.
public struct HealthSnapshot: Equatable, Sendable {
    public let checkedAt: Date
    public let hostChip: String
    public let hostMemoryGB: Int
    public let macOSVersion: String
    public let artifacts: [ArtifactCheckItem]
    public let storage: StorageReport

    public var isCoreReady: Bool {
        let required = ["run-larp-metal.sh", "wine", "d3d12.dll", "dxgi.dll"]
        return required.allSatisfy { name in
            artifacts.first(where: { $0.name == name })?.exists == true
        }
    }

    public var hasMetalFXOverlay: Bool {
        artifacts.first(where: { $0.name == "victoryfx.dll" })?.exists == true &&
        artifacts.first(where: { $0.name == "victoryfx.so" })?.exists == true
    }
}

/// Log severity classification for live console highlighting.
public enum LogHighlightKind: Equatable, Sendable {
    case normal
    case uma
    case metal
    case frameTiming
    case warning
    case error
}

/// Diagnostics, runtime audit, and safe cache cleaner for `larp-mac`.
public enum LarpDiagnostics {
    /// Inspect runtime binaries, Metal overlay DLLs/SOs, shader caches, and external volume capacity.
    public static func inspectHealth(larpMacRoot: String = LarpPaths.defaultRoot) -> HealthSnapshot {
        let overlay = LarpPaths.metalOverlayDir(larpMacRoot)
        let checks: [(name: String, url: URL, category: String)] = [
            ("run-larp-metal.sh", LarpPaths.runScriptURL(larpMacRoot), "script"),
            ("wine", LarpPaths.wineBinaryURL(larpMacRoot), "wine"),
            ("larp.exe (UMA)", LarpPaths.builtLarpExeURL(larpMacRoot), "build"),
            ("larp.exe (Official)", LarpPaths.officialLarpExeURL(larpMacRoot), "build"),
            ("d3d12.dll", overlay.appendingPathComponent("d3d12.dll"), "metal-overlay"),
            ("dxgi.dll", overlay.appendingPathComponent("dxgi.dll"), "metal-overlay"),
            ("victoryfx.dll", overlay.appendingPathComponent("victoryfx.dll"), "metalfx"),
            ("victoryfx.so", overlay.appendingPathComponent("victoryfx.so"), "metalfx"),
            ("victorymsc.dll", overlay.appendingPathComponent("victorymsc.dll"), "metal-overlay"),
            ("victorymsc.so", overlay.appendingPathComponent("victorymsc.so"), "metal-overlay"),
            ("frame_report.py", LarpPaths.frameReportScriptURL(larpMacRoot), "tools"),
        ]

        let fm = FileManager.default
        let items: [ArtifactCheckItem] = checks.map { entry in
            let exists = fm.fileExists(atPath: entry.url.path)
            let vals = try? entry.url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            return ArtifactCheckItem(
                name: entry.name,
                path: entry.url.path,
                exists: exists,
                sizeBytes: UInt64(max(0, vals?.fileSize ?? 0)),
                modifiedAt: vals?.contentModificationDate,
                category: entry.category
            )
        }

        let rootURL = LarpPaths.rootURL(larpMacRoot)
        let volVals = try? rootURL.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        let totalBytes = UInt64(max(0, volVals?.volumeTotalCapacity ?? 0))
        let availBytes: UInt64
        if let imp = volVals?.volumeAvailableCapacityForImportantUsage, imp > 0 {
            availBytes = UInt64(imp)
        } else {
            availBytes = UInt64(max(0, volVals?.volumeAvailableCapacity ?? 0))
        }

        let storage = StorageReport(
            volumePath: larpMacRoot,
            volumeTotalBytes: totalBytes,
            volumeAvailableBytes: availBytes,
            larpCacheBytes: directorySize(LarpPaths.larpCacheDir(larpMacRoot)),
            metalArchivesBytes: directorySize(LarpPaths.metalArchivesDir(larpMacRoot)),
            launcherLogsBytes: directorySize(LarpPaths.logsDir(larpMacRoot)),
            larpDataSavesBytes: directorySize(LarpPaths.larpDataDir(larpMacRoot))
        )

        let memGB = Int(round(Double(ProcessInfo.processInfo.physicalMemory) / (1024.0 * 1024.0 * 1024.0)))
        let osVer = ProcessInfo.processInfo.operatingSystemVersion
        let osStr = "macOS \(osVer.majorVersion).\(osVer.minorVersion).\(osVer.patchVersion)"
        return HealthSnapshot(
            checkedAt: Date(),
            hostChip: readChipBrand(),
            hostMemoryGB: memGB,
            macOSVersion: osStr,
            artifacts: items,
            storage: storage
        )
    }

    /// Classify a console log line for semantic highlighting.
    public static func classifyLogLine(_ line: String) -> LogHighlightKind {
        if line.isEmpty { return .normal }
        let lower = line.lowercased()
        if lower.contains("panic") || lower.contains("0x887a0005") || lower.contains("0xc0000005") ||
           lower.contains("unhandled exception") || lower.contains("access violation") ||
           lower.contains("fatal") || lower.contains(" error") || lower.hasPrefix("error") ||
           lower.contains("failed:") || (lower.contains("import_dll") && lower.contains("not found")) {
            return .error
        }
        if lower.contains(" warn") || lower.hasPrefix("warn") || lower.contains("fallback") {
            return .warning
        }
        if lower.contains("times between presents over") || lower.contains("card's time by what ran") ||
           lower.contains("ms/frame") {
            return .frameTiming
        }
        if lower.contains("uma") || lower.contains("openexistingheapfromaddress") ||
           lower.contains("headroom") || lower.contains("card memory") || lower.contains("write-watch") {
            return .uma
        }
        if lower.contains("metalfx") || lower.contains("victoryfx") || lower.contains("victory") ||
           lower.contains("metal") || lower.contains("pipeline archive") {
            return .metal
        }
        return .normal
    }

    /// Human-readable post-exit diagnosis adapted from `virtual-67/Virtual`'s `LaunchDiagnostics.message`.
    public static func diagnoseExit(status: Int32, output: String, lang: AppLanguage) -> String {
        if status == 0 {
            return L10n.t("进程已正常退出（状态码 0）。", "Process exited cleanly (status 0).", lang: lang)
        }
        // Only scan the tail of large logs so exit diagnosis never stalls the main thread.
        let tail: Substring
        if output.utf8.count > 65_536,
           let cut = output.utf8.index(output.endIndex, offsetBy: -65_536, limitedBy: output.startIndex) {
            tail = output[cut...]
        } else {
            tail = output[...]
        }
        let lower = tail.lowercased()
        if lower.contains("crossover wine not built yet") {
            return L10n.t("CrossOver Wine 尚未构建完成，请确认 larp-mac/repos/VIne/target/wine-cx/bin/wine 存在。",
                          "CrossOver Wine is not built yet. Verify larp-mac/repos/VIne/target/wine-cx/bin/wine exists.", lang: lang)
        }
        if lower.contains("0xc0000005") || lower.contains("unhandled exception") || lower.contains("access violation") {
            return L10n.t("检测到内存访问异常 (0xC0000005 / 状态码 \(status))。请确认 CrossOver Wine ntdll 补丁已最新并查看日志文件详情。",
                          "Memory access violation (0xC0000005 / status \(status)) detected. Ensure CrossOver Wine ntdll patches are up to date and inspect the log file.", lang: lang)
        }
        if lower.contains("0x887a0005") || lower.contains("device_removed") || lower.contains("device hung") {
            return L10n.t("检测到 D3D12 设备移除 (0x887A0005)。建议切换至“低显存安全模式（Series S）”或检查着色器缓存并重试。",
                          "D3D12 Device Removed (0x887A0005) detected. Try 'Low-VRAM Safe (Series S)' preset or clear shader caches.", lang: lang)
        }
        if lower.contains("import_dll") && lower.contains("not found") {
            return L10n.t("检测到缺失的 Windows DLL 依赖，请检查运行时目录与 Metal Overlay 文件完整性。",
                          "Missing Windows DLL dependency detected. Run Health Check to verify runtime and Metal Overlay files.", lang: lang)
        }
        if lower.contains("out of memory") || lower.contains("e_outofmemory") {
            return L10n.t("统一内存不足 (OOM)。建议在 16 GB Mac 上提高 LARP_UMA_RAM_HEADROOM_MB 至 3072 MiB 并使用 Series S + 936p。",
                          "Out of memory (OOM). On 16 GB Macs, raise LARP_UMA_RAM_HEADROOM_MB to 3072 MiB and use Series S + 936p.", lang: lang)
        }
        return L10n.t("进程以非零状态码 \(status) 退出，请查看实时控制台与日志文件详情。",
                      "Process exited with non-zero status \(status). Inspect the live console or saved log for details.", lang: lang)
    }

    /// Safely clear ONLY rebuildable caches (`runtime/larp-cache` contents and `cache/victory/metal-archives` contents).
    /// Strictly refuses to touch `runtime/larp-data` (game saves/settings) or `repos/`.
    public static func clearRebuildableCaches(
        larpMacRoot: String = LarpPaths.defaultRoot,
        includeOldLauncherLogs: Bool = false
    ) throws -> UInt64 {
        let fm = FileManager.default
        let savesPath = LarpPaths.larpDataDir(larpMacRoot).standardizedFileURL.path
        var targets: [URL] = [
            LarpPaths.larpCacheDir(larpMacRoot),
            LarpPaths.metalArchivesDir(larpMacRoot),
        ]
        if includeOldLauncherLogs {
            targets.append(LarpPaths.logsDir(larpMacRoot))
        }

        var freed: UInt64 = 0
        for dir in targets {
            let stdPath = dir.standardizedFileURL.path
            // Hard safety invariant: never touch larp-data saves or repos!
            guard stdPath != savesPath, !stdPath.hasPrefix(savesPath + "/"),
                  !stdPath.contains("/repos/"), !stdPath.hasSuffix("/repos") else {
                continue
            }
            guard let children = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for child in children {
                // Keep reports subfolder intact when cleaning logs
                if dir == LarpPaths.logsDir(larpMacRoot) && child.lastPathComponent == "reports" { continue }
                let bytes = directorySize(child)
                try fm.removeItem(at: child)
                freed += bytes
            }
        }
        return freed
    }

    /// Recursively compute disk size of a file or directory.
    public static func directorySize(_ url: URL) -> UInt64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return UInt64(max(0, size))
        }
        var total: UInt64 = 0
        if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                   vals.isRegularFile == true {
                    total += UInt64(max(0, vals.fileSize ?? 0))
                }
            }
        }
        return total
    }

    private static func readChipBrand() -> String {
        var size: size_t = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        guard size > 0 else { return "Apple Silicon" }
        var buf = [CChar](repeating: 0, count: size)
        sysctlbyname("machdep.cpu.brand_string", &buf, &size, nil, 0)
        let str = String(cString: buf).trimmingCharacters(in: .whitespacesAndNewlines)
        return str.isEmpty ? "Apple Silicon" : str
    }
}
