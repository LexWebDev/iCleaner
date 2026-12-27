// swift dmg-background.swift <файл.png>
import AppKit

let size = NSSize(width: 640, height: 420)
let scale = 2
let iconCenters = [NSPoint(x: 170, y: 192), NSPoint(x: 470, y: 192)]

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawGlow(_ tint: NSColor, center: NSPoint, radius: CGFloat) {
    NSGradient(starting: tint, ending: tint.withAlphaComponent(0))?
        .draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
}

func drawText(_ text: String, font: NSFont, tint: NSColor, centerY: CGFloat) {
    let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: tint])
    let lineSize = line.size()

    line.draw(at: NSPoint(x: (size.width - lineSize.width) / 2, y: centerY - lineSize.height / 2))
}

func drawPlate(around center: NSPoint) {
    let frame = NSRect(x: center.x - 92, y: center.y - 108, width: 184, height: 188)
    let plate = NSBezierPath(roundedRect: frame, xRadius: 26, yRadius: 26)

    NSGradient(starting: color(0x3E8F82), ending: color(0x5F9FA8))?.draw(in: plate, angle: -90)
    color(0xFFFFFF, 0.28).setStroke()
    plate.lineWidth = 1
    plate.stroke()
}

func drawArrow() {
    for (index, opacity) in [0.35, 0.65, 1.0].enumerated() {
        let tip = NSPoint(x: 304 + CGFloat(index) * 20, y: 192)
        let chevron = NSBezierPath()
        chevron.lineWidth = 6
        chevron.lineCapStyle = .round
        chevron.lineJoinStyle = .round
        chevron.move(to: NSPoint(x: tip.x - 11, y: tip.y + 17))
        chevron.line(to: tip)
        chevron.line(to: NSPoint(x: tip.x - 11, y: tip.y - 17))

        color(0x57DDB8, opacity).setStroke()
        chevron.stroke()
    }
}

func drawBackground() {
    let whole = NSRect(origin: .zero, size: size)

    NSGradient(starting: color(0x0A2A33), ending: color(0x0B2440))?.draw(in: whole, angle: -50)
    drawGlow(color(0x1F8A6B, 0.75), center: NSPoint(x: 90, y: 420), radius: 380)
    drawGlow(color(0x1F5F96, 0.7), center: NSPoint(x: 600, y: 0), radius: 360)

    drawText("iCleaner", font: .systemFont(ofSize: 30, weight: .semibold), tint: .white, centerY: 368)
    drawText(
        "Перетягни до «Програм»  ·  Drag to Applications", font: .systemFont(ofSize: 13),
        tint: color(0xFFFFFF, 0.72), centerY: 336)

    iconCenters.forEach(drawPlate)
    drawArrow()
}

guard
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)
else { fatalError("No bitmap") }

bitmap.size = size
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
drawBackground()

guard let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("No PNG") }
try png.write(to: URL(filePath: CommandLine.arguments[1]))
