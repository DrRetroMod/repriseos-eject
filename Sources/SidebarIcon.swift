// Build-time only. Finder uses these template images for the sidebar
// instead of falling back to the containing application's logo.
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let symbol = NSImage(systemSymbolName: "externaldrive", accessibilityDescription: nil)!
for size in [16, 18, 32] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = NSSize(width: size, height: size)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let bounds = NSRect(origin: .zero, size: bitmap.size)
        let height = CGFloat(size) * symbol.size.height / symbol.size.width
        symbol.draw(in: NSRect(x: 0, y: (CGFloat(size) - height) / 2, width: CGFloat(size), height: height))
        NSColor.black.setFill()
        bounds.fill(using: .sourceIn)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let name = "sidebar_\(size)x\(size)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    }
}
