import AppKit

/// `--screenshot out.png`: draws the list with sample windows, for the README.
func renderSample(to path: String) {
    NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    let rows = [
        ("1", "com.apple.Safari", "Safari", "AeroSpace Guide"),
        ("2", "com.apple.Terminal", "Terminal", "~/projects/website"),
        ("2", "com.apple.dt.Xcode", "Xcode", "Switcher.swift"),
        ("3", "com.apple.MobileSMS", "Messages", "Messages"),
        ("4", "com.apple.iCal", "Calendar", "December 2026"),
        ("M", "com.apple.Music", "Music", "Music"),
    ]
    let view = CardsView()
    view.list = rows.enumerated().map { i, r in Win(id: CGWindowID(i + 1), workspace: r.0, bundleId: r.1, app: r.2, title: r.3) }
    view.selected = 1
    view.style = .list
    view.listWidth = 560
    let size = NSSize(width: 560 + panelPadding, height: CGFloat(rows.count) * 38 + panelPadding)
    view.frame = NSRect(origin: .zero, size: size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor(white: 0.13, alpha: 1).setFill()
    NSBezierPath(roundedRect: view.bounds, xRadius: 14, yRadius: 14).fill()
    NSGraphicsContext.restoreGraphicsState()
    view.cacheDisplay(in: view.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
}
