import AppKit

let recordDelay = 1.5   // a capture lists every process on the Mac: not between switches

/// The CLI: Homebrew on Apple silicon or Intel, or `defaults write ... aerospacePath`.
let aerospacePath: String = {
    let known = ["/opt/homebrew/bin/aerospace", "/usr/local/bin/aerospace",
                 "/run/current-system/sw/bin/aerospace", NSHomeDirectory() + "/.nix-profile/bin/aerospace"]
    if let p = UserDefaults.standard.string(forKey: "aerospacePath") { return (p as NSString).expandingTildeInPath }
    return known.first { FileManager.default.isExecutableFile(atPath: $0) } ?? known[0]
}()

func aerospace(_ args: [String]) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: aerospacePath)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return "" }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
}


// MARK: AeroSpace events

var recordGeneration = 0
var focusedWorkspace = ""

/// Once switching settles, refresh the images of the focused workspace's
/// windows while they are on screen.
func scheduleRecord(_ ws: String) {
    recordGeneration += 1
    let gen = recordGeneration
    DispatchQueue.main.asyncAfter(deadline: .now() + recordDelay) {
        guard Settings.style == .previews, gen == recordGeneration, ws == focusedWorkspace, !Settings.hiddenWorkspaces.contains(ws) else { return }
        DispatchQueue.global(qos: .utility).async {
            let ids = aerospace(["list-windows", "--workspace", ws, "--format", "%{window-id}"])
                .split(separator: "\n").compactMap { UInt32($0) }
            DispatchQueue.main.async {
                guard gen == recordGeneration else { return }
                capture(ids) { id, _ in if switcher.active { switcher.panel.cards.redraw(id) } }
            }
        }
    }
}

func handleEvent(_ e: [String: Any]) {
    if e["_event"] as? String == "window-detected" { scheduleRefresh(); return }
    guard let type = e["_event"] as? String, let ws = e["workspace"] as? String else { return }
    switch type {
    case "focus-changed":
        if let id = e["windowId"] as? Int { touch(CGWindowID(id)) }
        fallthrough
    case "focused-workspace-changed":
        focusedWorkspace = ws
        scheduleRecord(ws)
    default: break
    }
}

var subscriber: Process?

func startSubscriber() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: aerospacePath)
    p.arguments = ["subscribe", "--no-send-initial", "focused-workspace-changed", "focus-changed", "window-detected"]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    var pending = Data()
    pipe.fileHandleForReading.readabilityHandler = { h in
        let chunk = h.availableData
        guard !chunk.isEmpty else { h.readabilityHandler = nil; return }
        pending.append(chunk)
        while let nl = pending.firstIndex(of: 0x0a) {
            let line = pending[pending.startIndex..<nl]
            pending.removeSubrange(pending.startIndex...nl)
            if let ev = try? JSONSerialization.jsonObject(with: line) as? [String: Any] {
                DispatchQueue.main.async { handleEvent(ev) }
            }
        }
    }
    p.terminationHandler = { _ in DispatchQueue.main.asyncAfter(deadline: .now() + 1) { startSubscriber() } }
    do { try p.run(); subscriber = p } catch {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { startSubscriber() }
    }
}
