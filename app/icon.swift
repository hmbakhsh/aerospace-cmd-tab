// Draws the 1024px app icon: a list with one row picked.
import AppKit

let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(red: 0.20, green: 0.22, blue: 0.27, alpha: 1),
           ending: NSColor(red: 0.09, green: 0.10, blue: 0.13, alpha: 1))!.draw(in: tile, angle: -90)
for (i, width) in [CGFloat(330), 400, 270].enumerated() {
    let y = 712 - CGFloat(i) * 200
    let picked = i == 1
    if picked {
        NSColor(red: 0.20, green: 0.50, blue: 1, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 180, y: y - 88, width: 664, height: 176), xRadius: 52, yRadius: 52).fill()
    }
    NSColor.white.withAlphaComponent(picked ? 1 : 0.55).setFill()
    NSBezierPath(roundedRect: NSRect(x: 240, y: y - 44, width: 88, height: 88), xRadius: 26, yRadius: 26).fill()
    NSBezierPath(roundedRect: NSRect(x: 376, y: y - 26, width: width, height: 52), xRadius: 26, yRadius: 26).fill()
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
