import AppKit
import CoreGraphics

// Generates a crisp macOS Apple Silicon / Metal-styled .icns icon using native CoreGraphics + iconutil.
guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift generate-icon.swift <output.icns>\n", stderr)
    exit(1)
}
let outPath = CommandLine.arguments[1]
let tmpBase = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory())
let iconset = tmpBase.appendingPathComponent("LarpMacLauncher-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

func renderIcon(px: Int) -> Data? {
    let size = CGFloat(px)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else { return nil }

    let inset = size * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = cardRect.width * 0.225
    let path = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Subtle outer shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.02), blur: size * 0.04, color: NSColor(white: 0, alpha: 0.35).cgColor)
    ctx.addPath(path)
    ctx.setFillColor(NSColor(red: 0.09, green: 0.11, blue: 0.18, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle & draw deep Apple Silicon Metal gradient
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 1.0).cgColor,
        NSColor(red: 0.13, green: 0.16, blue: 0.28, alpha: 1.0).cgColor,
        NSColor(red: 0.08, green: 0.20, blue: 0.28, alpha: 1.0).cgColor,
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: cardRect.minX, y: cardRect.maxY), end: CGPoint(x: cardRect.maxX, y: cardRect.minY), options: [])
    }

    // Glowing MetalFX / UMA radial aura
    let glowColors = [
        NSColor(red: 0.22, green: 0.85, blue: 0.88, alpha: 0.42).cgColor,
        NSColor(red: 0.56, green: 0.38, blue: 0.96, alpha: 0.20).cgColor,
        NSColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0).cgColor,
    ] as CFArray
    if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 0.5, 1.0]) {
        let center = CGPoint(x: size * 0.52, y: size * 0.56)
        ctx.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: size * 0.44, options: [])
    }

    // Metallic hexagonal silicon die frame
    let cx = size * 0.5, cy = size * 0.53, r = size * 0.27
    let hex = CGMutablePath()
    for i in 0..<6 {
        let angle = CGFloat(i) * (.pi / 3.0) - (.pi / 6.0)
        let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
        if i == 0 { hex.move(to: pt) } else { hex.addLine(to: pt) }
    }
    hex.closeSubpath()
    ctx.addPath(hex)
    ctx.setFillColor(NSColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 0.78).cgColor)
    ctx.fillPath()
    ctx.addPath(hex)
    ctx.setStrokeColor(NSColor(red: 0.42, green: 0.90, blue: 0.95, alpha: 0.85).cgColor)
    ctx.setLineWidth(max(1.5, size * 0.018))
    ctx.strokePath()

    // Forward Play / Metal Prism triangle inside the hexagon
    let play = CGMutablePath()
    play.move(to: CGPoint(x: cx - r * 0.30, y: cy + r * 0.42))
    play.addLine(to: CGPoint(x: cx + r * 0.48, y: cy))
    play.addLine(to: CGPoint(x: cx - r * 0.30, y: cy - r * 0.42))
    play.closeSubpath()

    ctx.saveGState()
    ctx.addPath(play)
    ctx.clip()
    let playColors = [
        NSColor(red: 0.35, green: 0.95, blue: 0.92, alpha: 1.0).cgColor,
        NSColor(red: 0.65, green: 0.50, blue: 1.00, alpha: 1.0).cgColor,
    ] as CFArray
    if let pGrad = CGGradient(colorsSpace: cs, colors: playColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(pGrad, start: CGPoint(x: cx - r * 0.3, y: cy + r * 0.42), end: CGPoint(x: cx + r * 0.48, y: cy - r * 0.42), options: [])
    }
    ctx.restoreGState()

    // Subtle glass top highlight rim
    ctx.addPath(path)
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.22).cgColor)
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()

    // Minimal "UMA" micro-badge at bottom if icon >= 128px
    if px >= 128 {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size * 0.085, weight: .bold),
            .foregroundColor: NSColor(white: 0.92, alpha: 0.86),
            .kern: size * 0.012,
        ]
        let label = NSAttributedString(string: "LARP · METAL", attributes: attrs)
        let sz = label.size()
        label.draw(at: CGPoint(x: (size - sz.width) / 2.0, y: cardRect.minY + size * 0.065))
    }

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in specs {
    guard let png = renderIcon(px: px) else {
        fputs("Failed to render \(name)\n", stderr)
        exit(1)
    }
    try png.write(to: iconset.appendingPathComponent(name))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path, "-o", outPath]
try proc.run()
proc.waitUntilExit()
exit(proc.terminationStatus)
