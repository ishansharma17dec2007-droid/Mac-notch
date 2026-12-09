import AppKit

let outDir = CommandLine.arguments[1]
let sizes: [(Int, String)] = [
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

for (px, filename) in sizes {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(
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
    )!

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let bounds = NSRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.08
    let iconRect = bounds.insetBy(dx: inset, dy: inset)
    let radius = iconRect.width * 0.22

    // Rounded square squircle background with deep slate-indigo gradient
    let bgPath = NSBezierPath(roundedRect: iconRect, xRadius: radius, yRadius: radius)
    let grad = NSGradient(colors: [
        NSColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 1.0),
        NSColor(red: 0.22, green: 0.28, blue: 0.48, alpha: 1.0),
        NSColor(red: 0.36, green: 0.25, blue: 0.56, alpha: 1.0)
    ])!
    grad.draw(in: bgPath, angle: 65)

    // Subtle top display screen glow inside icon
    let screenRect = iconRect.insetBy(dx: iconRect.width * 0.1, dy: iconRect.height * 0.14)
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: screenRect.width * 0.1, yRadius: screenRect.width * 0.1)
    NSColor(red: 0.08, green: 0.10, blue: 0.16, alpha: 0.7).setFill()
    screenPath.fill()
    NSColor.white.withAlphaComponent(0.18).setStroke()
    screenPath.lineWidth = max(1, s * 0.012)
    screenPath.stroke()

    // Iconic black MacBook notch hanging from top of the inner screen
    let notchW = screenRect.width * 0.44
    let notchH = screenRect.height * 0.20
    let notchRect = NSRect(
        x: screenRect.midX - notchW / 2,
        y: screenRect.maxY - notchH,
        width: notchW,
        height: notchH
    )
    let notchPath = NSBezierPath()
    let br = notchH * 0.45
    notchPath.move(to: NSPoint(x: notchRect.minX, y: notchRect.maxY))
    notchPath.line(to: NSPoint(x: notchRect.minX, y: notchRect.minY + br))
    notchPath.curve(
        to: NSPoint(x: notchRect.minX + br, y: notchRect.minY),
        controlPoint1: NSPoint(x: notchRect.minX, y: notchRect.minY + br * 0.4),
        controlPoint2: NSPoint(x: notchRect.minX + br * 0.4, y: notchRect.minY)
    )
    notchPath.line(to: NSPoint(x: notchRect.maxX - br, y: notchRect.minY))
    notchPath.curve(
        to: NSPoint(x: notchRect.maxX, y: notchRect.minY + br),
        controlPoint1: NSPoint(x: notchRect.maxX - br * 0.4, y: notchRect.minY),
        controlPoint2: NSPoint(x: notchRect.maxX, y: notchRect.minY + br * 0.4)
    )
    notchPath.line(to: NSPoint(x: notchRect.maxX, y: notchRect.maxY))
    notchPath.close()
    NSColor.black.setFill()
    notchPath.fill()

    // Tiny blue camera glint dot inside notch
    let camSize = max(2, notchH * 0.34)
    let camRect = NSRect(
        x: notchRect.midX - camSize / 2,
        y: notchRect.midY - camSize / 2,
        width: camSize,
        height: camSize
    )
    NSColor(red: 0.25, green: 0.50, blue: 0.85, alpha: 0.9).setFill()
    NSBezierPath(ovalIn: camRect).fill()

    NSGraphicsContext.restoreGraphicsState()

    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(filename))
}
