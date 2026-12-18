import AppKit

// 应用和菜单栏共用同一份 JL 矢量图。
let logo = NSImage(contentsOfFile: "../icon/JL.svg")!
func render(_ name: String, width: Int, height: Int, app: Bool) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let bounds = NSRect(x: 0, y: 0, width: width, height: height)
    NSColor.clear.setFill()
    bounds.fill(using: .copy)
    var frame = bounds
    if app {
        NSColor(srgbRed: 0.97, green: 0.96, blue: 0.95, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 72, dy: 72), xRadius: 200, yRadius: 200).fill()
        frame = NSRect(x: 152, y: 308, width: 720, height: 408)
    }
    logo.draw(in: frame)
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
}
try render("build/JL.png", width: 1024, height: 1024, app: true)
try render("build/JustLing.app/Contents/Resources/JLTemplate.png", width: 180, height: 102, app: false)
