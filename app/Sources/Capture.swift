import AppKit
import ScreenCaptureKit

let capturePixelWidth: CGFloat = 640

// MARK: Thumbnails

/// Some windows (e.g. fullscreen video) come back with neither image nor error,
/// which traps in the async version of this API. The callback version gives nil.
func captureImage(_ filter: SCContentFilter, _ config: SCStreamConfiguration) async -> CGImage? {
    await withCheckedContinuation { done in
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { image, _ in
            done.resume(returning: image)
        }
    }
}

/// True when nothing visible was captured (sampled at 16 x 16).
func isClear(_ image: CGImage) -> Bool {
    let n = 16
    var px = [UInt8](repeating: 0, count: n * n * 4)
    return px.withUnsafeMutableBytes { buf in
        guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        return stride(from: 3, to: buf.count, by: 4).allSatisfy { buf[$0] < 6 }
    }
}

/// Captures `ids` (in priority order: the first ones start first) and hands
/// each image to `deliver` on the main queue as it arrives.
func capture(_ ids: [CGWindowID], deliver: @escaping (CGWindowID, NSImage) -> Void) {
    guard !ids.isEmpty, CGPreflightScreenCaptureAccess() else { return }
    let rank = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    Task.detached(priority: .userInitiated) {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
        else { return }
        let windows = content.windows.filter { rank[$0.windowID] != nil }.sorted { rank[$0.windowID]! < rank[$1.windowID]! }
        await withTaskGroup(of: Void.self) { group in
            for w in windows {
                group.addTask {
                    let f = w.frame
                    guard f.width > 1, f.height > 1 else { return }
                    let config = SCStreamConfiguration()
                    config.width = Int(min(f.width * 2, capturePixelWidth))
                    config.height = Int(CGFloat(config.width) * f.height / f.width)
                    config.showsCursor = false
                    config.ignoreShadowsSingleWindow = true
                    let filter = SCContentFilter(desktopIndependentWindow: w)
                    guard let cg = await captureImage(filter, config)
                    else { return }
                    // Hidden Electron windows and the like capture as fully clear: keep the app icon.
                    guard !isClear(cg) else { return }
                    let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                    let id = w.windowID
                    DispatchQueue.main.async { thumbs[id] = image; thumbTimes[id] = Date(); deliver(id, image) }
                }
            }
        }
    }
}
