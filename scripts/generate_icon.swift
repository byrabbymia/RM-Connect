import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: swift generate_icon.swift <app-icon-png> <output-iconset-dir>\n", stderr)
    exit(1)
}

let iconURL = URL(fileURLWithPath: CommandLine.arguments[1])
let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

guard let logoImage = NSImage(contentsOf: iconURL),
      let logoCG = logoImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Failed to load RM app icon image at \(iconURL.path)\n", stderr)
    exit(1)
}

func renderIcon(size: Int, outputURL: URL) throws {
    let pixelSize = size
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        throw NSError(domain: "IconGen", code: 2)
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    let s = CGFloat(pixelSize)

    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Ink Black backdrop + soft drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.05, color: CGColor(gray: 0, alpha: 0.45))
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(srgbRed: 8/255, green: 11/255, blue: 18/255, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip full-bleed Electric Blue halo RM artwork inside Apple squircle
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(logoCG, in: rect)

    // Subtle Apple frosted glass top sheen
    let sheenColors = [
        CGColor(srgbRed: 245/255, green: 246/255, blue: 250/255, alpha: 0.14),
        CGColor(srgbRed: 245/255, green: 246/255, blue: 250/255, alpha: 0.0)
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sheenColors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            sheen,
            start: CGPoint(x: s * 0.5, y: rect.maxY),
            end: CGPoint(x: s * 0.5, y: rect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    // Electric Blue + Cool White subtle specular glass rim
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(srgbRed: 114/255, green: 154/255, blue: 255/255, alpha: 0.34))
    ctx.setLineWidth(max(1.0, s * 0.014))
    ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    try pngData.write(to: outputURL)
}

let specs: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for (px, name) in specs {
    try renderIcon(size: px, outputURL: iconsetURL.appendingPathComponent(name))
}
