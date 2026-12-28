import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AppIcon: View {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 200

        return cache
    }()

    let bundleURL: URL
    let side: CGFloat

    var body: some View {
        Image(nsImage: Self.icon(for: bundleURL, side: side))
            .resizable()
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }

    private static func icon(for bundleURL: URL, side: CGFloat) -> NSImage {
        let key = "\(bundleURL.path)@\(Int(side))" as NSString
        if let cachedIcon = cache.object(forKey: key) { return cachedIcon }

        let original =
            FileManager.default.fileExists(atPath: bundleURL.path)
            ? NSWorkspace.shared.icon(forFile: bundleURL.path) : NSWorkspace.shared.icon(for: .applicationBundle)
        let icon = smallCopy(of: original, side: side)
        cache.setObject(icon, forKey: key)

        return icon
    }

    private static func smallCopy(of image: NSImage, side: CGFloat) -> NSImage {
        let pixels = Int(side * 2)
        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap)
        else { return image }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()

        let copy = NSImage(size: NSSize(width: side, height: side))
        copy.addRepresentation(bitmap)

        return copy
    }
}
