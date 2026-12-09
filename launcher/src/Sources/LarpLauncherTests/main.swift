import Foundation
import LarpLauncherCore

// Comprehensive unit + integration test suite for LarpLauncherCore
// Runs purely under macOS CommandLineTools without requiring Xcode's XCTest.framework.

private var passed = 0
private var failed = 0

private func check(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #fileID, line: Int = #line) {
    if condition() {
        passed += 1
    } else {
        failed += 1
        fputs("FAIL [\(file):\(line)] \(message)\n", stderr)
    }
}

private func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String, file: String = #fileID, line: Int = #line) {
    if actual == expected {
        passed += 1
    } else {
        failed += 1
        fputs("FAIL [\(file):\(line)] \(message)\n  expected: \(expected)\n  actual:   \(actual)\n", stderr)
    }
}

private func runSection(_ name: String, _ block: () throws -> Void) {
    print("▶ \(name)")
    do {
        try block()
    } catch {
        failed += 1
        fputs("FAIL [\(name)] Unexpected error: \(error)\n", stderr)
    }
}

// 1. CommandBuilder & Preset Tests
runSection("CommandBuilder: Series S/X, --official, UMA, Metal, MetalFX, Custom Env") {
    // Path conversion
    checkEqual(CommandBuilder.toWineWindowsPath("/Volumes/macOS/Games/Demo"), "Z:\\Volumes\\macOS\\Games\\Demo", "POSIX -> Wine Z:\\ path")
    checkEqual(CommandBuilder.toWineWindowsPath("Z:\\Games\\Title.exe"), "Z:\\Games\\Title.exe", "Existing Windows Z:\\ path preserved")
    checkEqual(CommandBuilder.toWineWindowsPath("C:/Games/Title.exe"), "C:\\Games\\Title.exe", "Forward slashes normalized in C: path")

    // Default UMA-optimized Series S launch
    var cfg = LauncherConfig()
    cfg.gameDirectory = "/Volumes/macOS/Games/SampleTitle"
    cfg.gameExecutable = "/Volumes/macOS/Games/SampleTitle/game.exe"
    let invDefault = CommandBuilder.build(config: cfg, action: .runGame)

    checkEqual(invDefault.executablePath, "/bin/zsh", "Uses /bin/zsh")
    let expectedDefaultBudgets = CommandBuilder.effectiveBudgets(config: cfg)
    var expectedDefaultArgs = [
        "\(LarpPaths.defaultRoot)/run-larp-metal.sh",
        "run",
        "Z:\\Volumes\\macOS\\Games\\SampleTitle\\game.exe",
        "--execute",
        "--console",
        "series-s",
    ]
    if let s = expectedDefaultBudgets.streamMB {
        expectedDefaultArgs += ["--stream-budget", String(s)]
    }
    if let c = expectedDefaultBudgets.cardMB {
        expectedDefaultArgs += ["--card-budget", String(c)]
    }
    checkEqual(invDefault.arguments, expectedDefaultArgs, "Default UMA Series S arguments with 16 GB UMA budgets")
    let b16RT = CommandBuilder.effectiveBudgets(config: cfg, physicalMemoryBytes: 16 * 1024 * 1024 * 1024)
    checkEqual(b16RT.streamMB, 2560, "16 GB UMA auto stream-budget = 2560 (-1 texture)")
    checkEqual(b16RT.cardMB, 4608, "16 GB UMA auto card-budget = 4608 (RT on)")
    var cfgNoRT = cfg
    cfgNoRT.hardwareRayTracing = false
    cfgNoRT.textureDetail = .full
    let b16NoRT = CommandBuilder.effectiveBudgets(config: cfgNoRT, physicalMemoryBytes: 16 * 1024 * 1024 * 1024)
    checkEqual(b16NoRT.streamMB, 3584, "16 GB UMA auto stream-budget = 3584 (full texture)")
    checkEqual(b16NoRT.cardMB, 4096, "16 GB UMA auto card-budget = 4096 (RT off)")
    checkEqual(invDefault.environment["LARP_GAME_DIR"], "Z:\\Volumes\\macOS\\Games\\SampleTitle", "LARP_GAME_DIR converted")
    checkEqual(invDefault.environment["LARP_UMA_INPLACE"], "1", "LARP_UMA_INPLACE=1")
    checkEqual(invDefault.environment["LARP_UMA_RAM_HEADROOM_MB"], nil, "Default auto headroom defers to larp's 2560 MiB default")
    checkEqual(invDefault.environment["LARP_KEPT_MIPS_MB"], "16", "LARP_KEPT_MIPS_MB=16")
    checkEqual(invDefault.environment["LARP_TEXTURE_DETAIL"], "1", "LARP_TEXTURE_DETAIL=1")
    checkEqual(invDefault.environment["LARP_FRAME_GENERATION"], "2x", "LARP_FRAME_GENERATION=2x")
    checkEqual(invDefault.environment["LARP_FRAME_GENERATOR"], "metalfx", "LARP_FRAME_GENERATOR=metalfx")
    checkEqual(invDefault.environment["LARP_FAULT_TRACKING"], "0", "LARP_FAULT_TRACKING=0")
    checkEqual(invDefault.environment["LARP_DESCRIPTOR_STRIPES"], "1", "LARP_DESCRIPTOR_STRIPES=1")
    checkEqual(invDefault.environment["VICTORY_D3D12_RT"], "1", "VICTORY_D3D12_RT=1")
    checkEqual(invDefault.environment["LARP_RT_POSITIONS_MB"], "192", "LARP_RT_POSITIONS_MB=192")
    checkEqual(invDefault.environment["VICTORY_D3D12_PLACEMENT_HEAPS"], "1", "VICTORY_D3D12_PLACEMENT_HEAPS=1")
    checkEqual(invDefault.environment["VICTORY_D3D12_WRITABLE_ALIAS"], "1", "VICTORY_D3D12_WRITABLE_ALIAS=1")
    checkEqual(invDefault.environment["VICTORY_D3D12_COPY_ENCODERS"], "merge", "VICTORY_D3D12_COPY_ENCODERS=merge")
    checkEqual(invDefault.environment["VICTORY_D3D12_ENCODER_ORDER"], "chain", "VICTORY_D3D12_ENCODER_ORDER=chain")
    checkEqual(invDefault.environment["LARP_AMBIENT"], nil, "LARP_AMBIENT unset in auto mode so hardware RTGI runs unobstructed")
    checkEqual(invDefault.environment["LARP_WINE_NO_SPARSE"], "1", "LARP_WINE_NO_SPARSE=1")
    checkEqual(invDefault.environment["LARP_AGILITY"], "0", "LARP_AGILITY=0")
    checkEqual(invDefault.environment["LARP_UPSCALER"], "metalfx", "LARP_UPSCALER=metalfx")
    checkEqual(invDefault.environment["LARP_UPSCALER_SCALE"], "performance", "LARP_UPSCALER_SCALE=performance")
    checkEqual(invDefault.environment["TMPDIR"], "\(LarpPaths.defaultRoot)/tmp", "TMPDIR points to external drive")

    // MetalFX 4x clamps to 2x; upscaler=off omits LARP_UPSCALER_SCALE
    var cfgClamp = cfg
    cfgClamp.frameGenerator = .metalfx
    cfgClamp.frameGeneration = .x4
    cfgClamp.upscaler = .off
    cfgClamp.upscalerQuality = .performance
    let invClamp = CommandBuilder.build(config: cfgClamp, action: .runGame)
    checkEqual(invClamp.environment["LARP_FRAME_GENERATION"], "2x", "MetalFX 4x clamped to 2x")
    checkEqual(invClamp.environment["LARP_UPSCALER_SCALE"], nil, "upscaler=off omits LARP_UPSCALER_SCALE")

    // Series X + Official + MetalFX Spatial + Frame Gen 2x + Custom Env Override
    var cfgX = cfg
    cfgX.consoleModel = .seriesX
    cfgX.buildVariant = .official
    cfgX.streamBudgetMB = 4096
    cfgX.umaInplace = false
    cfgX.umaRamHeadroomAuto = true
    cfgX.faultTracking = true
    cfgX.descriptorStripes = .striped16384
    cfgX.hardwareRayTracing = false
    cfgX.victoryPlacementHeaps = false
    cfgX.victoryWritableAlias = false
    cfgX.victoryCopyEncoders = .off
    cfgX.victoryEncoderOrder = .d3d12
    cfgX.ambientLightMode = .estimate
    cfgX.wineNoSparse = false
    cfgX.upscaler = .metalfxSpatial
    cfgX.upscalerQuality = .quality
    cfgX.sharpeningEnabled = true
    cfgX.sharpeningAmount = 0.45
    cfgX.frameGenerator = .metalfx
    cfgX.frameGeneration = .x2
    cfgX.fgHudless = false
    cfgX.fgPaceMade = false
    cfgX.customEnv = [
        CustomEnvEntry(key: "LARP_METALFX_REACTIVE", value: "1", enabled: true),
        CustomEnvEntry(key: "LARP_UMA_INPLACE", value: "override", enabled: true),
        CustomEnvEntry(key: "DISABLED_KEY", value: "999", enabled: false),
    ]
    let invX = CommandBuilder.build(config: cfgX, action: .runGame)
    checkEqual(invX.arguments, [
        "\(LarpPaths.defaultRoot)/run-larp-metal.sh",
        "--official",
        "run",
        "Z:\\Volumes\\macOS\\Games\\SampleTitle\\game.exe",
        "--execute",
        "--console",
        "series-x",
        "--stream-budget",
        "4096",
    ], "Official Series X + stream-budget arguments")
    checkEqual(invX.environment["LARP_UMA_RAM_HEADROOM_MB"], nil, "Auto headroom leaves env unset")
    checkEqual(invX.environment["LARP_FAULT_TRACKING"], "1", "LARP_FAULT_TRACKING=1")
    checkEqual(invX.environment["LARP_DESCRIPTOR_STRIPES"], "2", "LARP_DESCRIPTOR_STRIPES=2")
    checkEqual(invX.environment["VICTORY_D3D12_RT"], "0", "VICTORY_D3D12_RT=0")
    checkEqual(invX.environment["LARP_RT_POSITIONS_MB"], nil, "LARP_RT_POSITIONS_MB omitted when RT is off")
    checkEqual(invX.environment["VICTORY_D3D12_PLACEMENT_HEAPS"], "0", "VICTORY_D3D12_PLACEMENT_HEAPS=0")
    checkEqual(invX.environment["VICTORY_D3D12_WRITABLE_ALIAS"], "0", "VICTORY_D3D12_WRITABLE_ALIAS=0")
    checkEqual(invX.environment["VICTORY_D3D12_COPY_ENCODERS"], "off", "VICTORY_D3D12_COPY_ENCODERS=off")
    checkEqual(invX.environment["VICTORY_D3D12_ENCODER_ORDER"], "d3d12", "VICTORY_D3D12_ENCODER_ORDER=d3d12")
    checkEqual(invX.environment["LARP_AMBIENT"], "estimate", "LARP_AMBIENT=estimate")
    checkEqual(invX.environment["LARP_WINE_NO_SPARSE"], "0", "LARP_WINE_NO_SPARSE=0")
    checkEqual(invX.environment["LARP_UPSCALER"], "metalfx-spatial", "LARP_UPSCALER=metalfx-spatial")
    checkEqual(invX.environment["LARP_UPSCALER_SCALE"], "quality", "LARP_UPSCALER_SCALE=quality")
    checkEqual(invX.environment["LARP_SHARPENING"], "0.45", "LARP_SHARPENING=0.45")
    checkEqual(invX.environment["LARP_FRAME_GENERATOR"], "metalfx", "LARP_FRAME_GENERATOR=metalfx")
    checkEqual(invX.environment["LARP_FRAME_GENERATION"], "2x", "LARP_FRAME_GENERATION=2x")
    checkEqual(invX.environment["LARP_FG_HUDLESS"], "0", "LARP_FG_HUDLESS=0")
    checkEqual(invX.environment["LARP_FG_PACE_MADE"], "0", "LARP_FG_PACE_MADE=0")
    checkEqual(invX.environment["LARP_METALFX_REACTIVE"], "1", "Custom env enabled applied")
    checkEqual(invX.environment["LARP_UMA_INPLACE"], "override", "Custom env overrides built-in key")
    checkEqual(invX.environment["DISABLED_KEY"], nil, "Disabled custom env ignored")

    // Verify all 4 presets
    var p = LauncherConfig()
    p.apply(preset: .lowVramSafe)
    checkEqual(p.consoleModel, .seriesS, "Low-VRAM preset uses Series S")
    checkEqual(p.hardwareRayTracing, false, "Low-VRAM preset disables hardware RT")
    checkEqual(p.ambientLightMode, .skyDome, "Low-VRAM preset enables sky-dome ambient fallback")
    checkEqual(p.umaRamHeadroomMB, 3072, "Low-VRAM preset uses 3072 MiB headroom")
    checkEqual(p.resolution, .p936, "Low-VRAM preset uses 936p")
    checkEqual(p.textureDetail, .oneLevelDown, "Low-VRAM preset lowers texture detail")

    p.apply(preset: .profiling)
    checkEqual(p.perfOverlay, .medium, "Profiling preset enables F9 HUD")
    checkEqual(p.cardTimes, true, "Profiling preset enables LARP_CARD_TIMES=1")
    checkEqual(p.metalHUD, true, "Profiling preset enables MTL_HUD_ENABLED=1")

    p.apply(preset: .officialBaseline)
    checkEqual(p.buildVariant, .official, "Official preset selects --official")
    checkEqual(p.umaInplace, false, "Official preset disables UMA in-place")
    checkEqual(p.upscaler, .off, "Official preset disables upscaler override")
}

// 2. Config Persistence Round-Trip (External Disk Only)
runSection("LauncherConfig: JSON save/load round-trip") {
    let tmpDir = URL(fileURLWithPath: "\(LarpPaths.defaultRoot)/tmp/launcher-unit-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }

    var cfg = LauncherConfig()
    cfg.language = .en
    cfg.gameDirectory = "/Volumes/macOS/Games/MyGame"
    cfg.gameExecutable = "/Volumes/macOS/Games/MyGame/title.exe"
    cfg.umaRamHeadroomMB = 2560
    cfg.upscaler = .metalfxTemporal
    cfg.customEnv = [CustomEnvEntry(key: "MY_FLAG", value: "42", enabled: true)]

    let cfgURL = tmpDir.appendingPathComponent("config.json")
    try cfg.save(to: cfgURL)
    let reloaded = LauncherConfig.load(from: cfgURL)
    checkEqual(reloaded, cfg, "Config survives JSON round-trip identically")

    // Legacy config.json missing newly added keys keeps user paths & applies new defaults
    let legacyJSON = """
    {"gameDirectory":"/Volumes/Games/Legacy","gameExecutable":"/Volumes/Games/Legacy/game.exe","perfOverlay":"mini"}
    """
    let legacyURL = tmpDir.appendingPathComponent("legacy.json")
    try legacyJSON.write(to: legacyURL, atomically: true, encoding: .utf8)
    let migrated = LauncherConfig.load(from: legacyURL)
    checkEqual(migrated.gameDirectory, "/Volumes/Games/Legacy", "Legacy config preserves gameDirectory")
    checkEqual(migrated.gameExecutable, "/Volumes/Games/Legacy/game.exe", "Legacy config preserves gameExecutable")
    checkEqual(migrated.perfOverlay, .mini, "Legacy config preserves perfOverlay")
    checkEqual(migrated.victoryEncoderOrder, .chain, "Legacy config defaults victoryEncoderOrder to chain")
    checkEqual(migrated.hardwareRayTracing, true, "Legacy config defaults hardwareRayTracing to true")
    checkEqual(migrated.victoryPlacementHeaps, true, "Legacy config defaults victoryPlacementHeaps to true")
    checkEqual(migrated.ambientLightMode, .auto, "Legacy config defaults ambientLightMode to auto")
}

// 3. Windows PE Inspection against real official larp.exe
runSection("WindowsPEInspector: Real PE64 inspection") {
    let larpExe = LarpPaths.officialLarpExeURL()
    if FileManager.default.fileExists(atPath: larpExe.path) {
        let info = WindowsPEInspector.inspect(url: larpExe)
        check(info.isValidPE, "official larp.exe detected as valid PE")
        check(info.is64Bit, "official larp.exe detected as 64-bit")
        checkEqual(info.architecture, "x86_64 (AMD64)", "official larp.exe architecture is x86_64")
        check(info.importsCount > 0, "official larp.exe import table parsed (\(info.importsCount) DLLs)")
    } else {
        print("  (skipped: \(larpExe.path) absent)")
    }
}

// 4. LarpDiagnostics: Health audit, log classification & safe cache cleanup invariant
runSection("LarpDiagnostics: Health audit & save-safe cache cleanup") {
    let snap = LarpDiagnostics.inspectHealth()
    check(snap.isCoreReady, "Core runtime & Metal overlay artifacts present")
    check(snap.storage.volumeTotalBytes > 0, "External volume total capacity detected")
    check(snap.storage.volumeAvailableBytes > 0, "External volume available capacity detected")
    checkEqual(LarpDiagnostics.classifyLogLine("UMA zero-copy in-place title memory active"), .uma, "UMA highlight")
    checkEqual(LarpDiagnostics.classifyLogLine("victoryfx ready (spatial=true, temporal=true)"), .metal, "MetalFX highlight")
    checkEqual(LarpDiagnostics.classifyLogLine("2026-12-07T06:00:00Z times between presents over 60"), .frameTiming, "Frame timing highlight")
    checkEqual(LarpDiagnostics.classifyLogLine("ERROR: 0x887A0005 device removed"), .error, "Error highlight")
    checkEqual(LarpDiagnostics.classifyLogLine("larp: unhandled exception 0xc0000005 at +0x51363c4"), .error, "0xc0000005 error highlight")
    let diagAV = LarpDiagnostics.diagnoseExit(status: 5, output: String(repeating: "ok\n", count: 30_000) + "unhandled exception 0xc0000005", lang: .en)
    check(diagAV.contains("0xC0000005"), "0xc0000005 exit diagnosis detected in tail of large log")

    // Verify safe cache cleanup deletes cache but NEVER touches runtime/larp-data saves!
    let sandbox = URL(fileURLWithPath: "\(LarpPaths.defaultRoot)/tmp/cache-safety-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: sandbox) }
    let cacheFile = LarpPaths.larpCacheDir(sandbox.path).appendingPathComponent("shader.bin")
    let archiveFile = LarpPaths.metalArchivesDir(sandbox.path).appendingPathComponent("pso.metallib")
    let saveFile = LarpPaths.larpDataDir(sandbox.path).appendingPathComponent("savegame.sav")
    try FileManager.default.createDirectory(at: cacheFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: archiveFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: saveFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(repeating: 0xAA, count: 4096).write(to: cacheFile)
    try Data(repeating: 0xBB, count: 2048).write(to: archiveFile)
    try Data("IMPORTANT_SAVE".utf8).write(to: saveFile)

    let freed = try LarpDiagnostics.clearRebuildableCaches(larpMacRoot: sandbox.path)
    check(freed >= 6144, "Freed >= 6144 bytes of cache (\(freed))")
    check(!FileManager.default.fileExists(atPath: cacheFile.path), "larp-cache file removed")
    check(!FileManager.default.fileExists(atPath: archiveFile.path), "metal-archives file removed")
    check(FileManager.default.fileExists(atPath: saveFile.path), "PROTECTED savegame.sav in runtime/larp-data untouched!")
}

// 5. FrameReportRunner: Real invocation of tools/frame-report/frame_report.py + A/B comparison
runSection("FrameReportRunner: Auto-detect timestamps + real frame_report.py execution") {
    let tmpDir = URL(fileURLWithPath: "\(LarpPaths.defaultRoot)/tmp/frame-report-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }

    let sampleLogA = """
    2026-12-07T06:00:00Z INFO times between presents over 60 frames: median 20.0 ms, 95th percentile 24.5 ms, longest 31.0 ms
    2026-12-07T06:00:00Z INFO 50.0 fps, 20.00 ms/frame (3.20 ms preparing), 1800 draws/frame, dropped per frame: 0.00
    2026-12-07T06:00:00Z INFO the card's time by what ran (LARP_CARD_TIMES), per frame over 60 frames: graphics queue 14.50 ms in 5 kinds, behind a wait for the copy queue 1.80 ms
    2026-12-07T06:00:05Z INFO times between presents over 60 frames: median 19.5 ms, 95th percentile 23.5 ms, longest 29.0 ms
    2026-12-07T06:00:05Z INFO 51.3 fps, 19.50 ms/frame (3.00 ms preparing), 1750 draws/frame, dropped per frame: 0.00
    2026-12-07T06:00:05Z INFO the card's time by what ran (LARP_CARD_TIMES), per frame over 60 frames: graphics queue 14.00 ms in 5 kinds, behind a wait for the copy queue 1.60 ms
    """
    let logURL = tmpDir.appendingPathComponent("sample.log")
    try sampleLogA.write(to: logURL, atomically: true, encoding: .utf8)

    let range = FrameReportRunner.detectTimestampRange(in: logURL)
    check(range != nil, "Auto-detected timestamp range")
    checkEqual(range?.startISO, "2026-12-07T06:00:00Z", "Detected start timestamp")
    checkEqual(range?.endISO, "2026-12-07T06:00:06Z", "Detected exclusive end timestamp (+1s)")
    checkEqual(range?.windowCount, 2, "Detected 2 windows")

    let stem = "selftest-\(Int(Date().timeIntervalSince1970))-\(Int.random(in: 1000...9999))"
    let output = try FrameReportRunner.generate(
        logURL: logURL,
        startISO: range!.startISO,
        endISO: range!.endISO,
        outputName: stem
    )
    defer {
        try? FileManager.default.removeItem(at: output.jsonURL)
        try? FileManager.default.removeItem(at: output.csvURL)
    }
    checkEqual(output.summary.windows, 2, "frame_report.py parsed 2 windows")
    checkEqual(output.summary.frames, 120, "frame_report.py summed 120 frames")
    check(output.summary.fps > 50.0 && output.summary.fps < 52.0, "frame_report.py computed FPS ~50.63 (got \(output.summary.fps))")
    checkEqual(output.summary.gpu, 14.25, "frame_report.py parsed GPU queue avg 14.25 ms")
    check(FileManager.default.fileExists(atPath: output.csvURL.path), "CSV report created")
    check(FileManager.default.fileExists(atPath: output.jsonURL.path), "JSON report created")

    // Test A/B diff calculation
    let fakeImproved = FrameReportSummary(
        start: output.summary.start, end: output.summary.end, windows: 2, frames: 120,
        fps: 60.0, medianWindowP95: 19.0, worst: 24.0, ms: 16.67, prep: 2.5, draws: 1775,
        dropped: 0, gpu: 11.5, unsent: nil, queued: nil, copyWait: 0.5, bvh: nil
    )
    let diff = FrameReportRunner.compare(baseline: output.summary, candidate: fakeImproved)
    check(diff.fpsDelta > 8.0, "A/B FPS delta positive (\(diff.fpsDelta))")
    check(diff.p95Delta < 0.0, "A/B P95 delta negative / improved (\(diff.p95Delta))")
}

// 6. Real Backend Integration Test: Invoke `$LARP_MAC_ROOT/run-larp-metal.sh --version` and `config`
// It re-stages `runtime/larp-metal-bin`, so skip it while the runtime is in use or not built:
// `LARP_SKIP_INTEGRATION=1`.
if ProcessInfo.processInfo.environment["LARP_SKIP_INTEGRATION"] != "1" {
runSection("ProcessRunner Integration: Real run-larp-metal.sh --version & config") {
    var cfg = LauncherConfig()
    cfg.gameDirectory = "\(LarpPaths.defaultRoot)/tmp"

    // 6a. --version via one-shot runner
    let verInv = CommandBuilder.build(config: cfg, action: .version)
    let verRes = try ProcessRunner.runOneShot(invocation: verInv, logPrefix: "test-version", timeoutSeconds: 45)
    defer { try? FileManager.default.removeItem(at: verRes.logURL) }
    print("  [--version exit=\(verRes.exitStatus), \(String(format: "%.2fs", verRes.durationSeconds))] \(verRes.output.trimmingCharacters(in: .whitespacesAndNewlines))")
    checkEqual(verRes.exitStatus, 0, "run-larp-metal.sh --version exited 0")
    check(verRes.output.lowercased().contains("larp"), "run-larp-metal.sh --version output mentions larp")

    // 6b. config via streaming ProcessRunner (exercises FileLogTailer live streaming end-to-end!)
    let cfgInv = CommandBuilder.build(config: cfg, action: .showConfig)
    let runner = ProcessRunner()
    let doneSem = DispatchSemaphore(value: 0)
    var streamedChunks = ""
    var finishedResult: ProcessRunResult?
    let streamLogURL = try runner.startStreaming(
        invocation: cfgInv,
        title: "integration-config",
        logPrefix: "test-config",
        onOutput: { chunk in streamedChunks.append(chunk) },
        onExit: { res in
            finishedResult = res
            doneSem.signal()
        }
    )
    defer { try? FileManager.default.removeItem(at: streamLogURL) }

    // Pump main RunLoop while waiting so main-queue callbacks fire cleanly
    let deadline = Date().addingTimeInterval(45)
    while finishedResult == nil && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    check(finishedResult != nil, "Streaming config run finished within timeout")
    if let res = finishedResult {
        print("  [config exit=\(res.exitStatus), \(String(format: "%.2fs", res.durationSeconds))]")
        for line in res.output.components(separatedBy: .newlines).filter({ $0.contains("LARP_") || $0.contains("larp-") }) {
            print("    \(line)")
        }
        checkEqual(res.exitStatus, 0, "run-larp-metal.sh config exited 0")
        check(res.output.contains("LARP_CACHE_DIR") || res.output.contains("larp-cache"), "config output reports LARP_CACHE_DIR")
        check(res.output.contains("LARP_DATA_DIR") || res.output.contains("larp-data"), "config output reports LARP_DATA_DIR")
        check(!streamedChunks.isEmpty, "FileLogTailer delivered live chunks via main queue")
    }
}
}

print("\n========================================")
print("LarpLauncherTests summary: \(passed) passed, \(failed) failed")
print("========================================")
exit(failed == 0 ? 0 : 1)
