// Usage: swift scripts/make-icon.swift App/Resources/Assets.xcassets/AppIcon.appiconset

import AppKit

let canvasSide: CGFloat = 1024
let plate = CGRect(x: 100, y: 100, width: 824, height: 824)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func roundedPath(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func drawLight(_ hex: UInt32, center: CGPoint, radius: CGFloat, in context: CGContext) {
    let colors = [color(hex), color(hex, 0.5), color(hex, 0)] as CFArray
    guard let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.4, 1]) else { return }

    context.drawRadialGradient(
        gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}

func drawPlate(in context: CGContext) {
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, 0.35))
    context.addPath(roundedPath(plate, 186))
    context.setFillColor(color(0x082938))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(roundedPath(plate, 186))
    context.clip()
    drawLight(0x1C8A78, center: CGPoint(x: 220, y: 860), radius: 760, in: context)
    drawLight(0x1B6A9C, center: CGPoint(x: 860, y: 160), radius: 640, in: context)
    context.restoreGState()
}

func drawTiles(in context: CGContext) {
    let tiles: [(center: CGPoint, side: CGFloat, alpha: CGFloat)] = [
        (CGPoint(x: 430, y: 430), 350, 1),
        (CGPoint(x: 684, y: 600), 124, 0.85),
        (CGPoint(x: 606, y: 726), 92, 0.6),
        (CGPoint(x: 762, y: 728), 66, 0.42),
        (CGPoint(x: 700, y: 818), 42, 0.28),
    ]

    for tile in tiles {
        let half = tile.side / 2
        let rect = CGRect(x: tile.center.x - half, y: tile.center.y - half, width: tile.side, height: tile.side)
        context.saveGState()
        context.setAlpha(tile.alpha)
        context.addPath(roundedPath(rect, tile.side * 0.27))
        context.clip()
        let colors = [color(0xD9FFF3), color(0x4FD8B4)] as CFArray
        if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 1]) {
            context.drawLinearGradient(
                gradient, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY),
                options: [])
        }
        context.restoreGState()
    }
}

func icon(pixels: Int) -> Data? {
    guard
        let context = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.interpolationQuality = .high
    context.scaleBy(x: CGFloat(pixels) / canvasSide, y: CGFloat(pixels) / canvasSide)
    drawPlate(in: context)
    drawTiles(in: context)

    return context.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
}

guard let folder = CommandLine.arguments.dropFirst().first else { fatalError("Pass the .appiconset folder") }
var images: [[String: String]] = []

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon-\(points)@\(scale)x.png"
        try icon(pixels: points * scale)?.write(to: URL(filePath: folder).appending(path: name))
        images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)"])
    }
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: URL(filePath: folder).appending(path: "Contents.json"))
