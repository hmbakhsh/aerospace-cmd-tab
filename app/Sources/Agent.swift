import AppKit

// The app runs as a LaunchAgent: starts at login, comes back after a crash,
// stays closed after Quit (exit 0).

let label = "com.hbak.aerospace-cmd-tab"
let appName = "AeroSpace Cmd-Tab"
let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
let underLaunchd = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] == label
let agentTarget = "gui/\(getuid())/\(label)"
let logPath = NSHomeDirectory() + "/Library/Logs/aerospace-cmd-tab.log"

func log(_ s: String) {
    FileHandle.standardError.write(Data("\(ISO8601DateFormatter().string(from: Date())) \(s)\n".utf8))
}

@discardableResult
func launchctl(_ args: String...) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = args
    p.standardError = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    p.waitUntilExit()
    return p.terminationStatus == 0
}

/// Opened from Finder or an installer: point the LaunchAgent at this copy,
/// start it and leave. Returns only when this process should be the app itself.
func handOverToLaunchd() {
    guard !underLaunchd, let exe = Bundle.main.executablePath,
          exe.hasPrefix("/Applications/") || exe.hasPrefix(NSHomeDirectory() + "/Applications/") else { return }
    let plist = URL(fileURLWithPath: NSHomeDirectory() + "/Library/LaunchAgents/\(label).plist")
    let want: NSDictionary = [
        "Label": label,
        "ProgramArguments": [exe],
        "RunAtLoad": true,
        "KeepAlive": ["SuccessfulExit": false],
        "AbandonProcessGroup": true,   // the updater outlives the app it replaces
        "ProcessType": "Interactive",
        "LimitLoadToSessionType": "Aqua",
        "StandardErrorPath": logPath,
    ]
    if NSDictionary(contentsOf: plist) != want {
        launchctl("bootout", agentTarget)
        try? FileManager.default.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        do { try want.write(to: plist) } catch { log("cannot write \(plist.path): \(error)"); return }
    }
    // A bootout just before this can still be finishing.
    for _ in 0..<10 where !launchctl("print", agentTarget) {
        if launchctl("bootstrap", "gui/\(getuid())", plist.path) { break }
        usleep(300_000)
    }
    if launchctl("kickstart", agentTarget) { exit(0) }
    log("launchd refused; running directly")
}

/// Exit non-zero, so launchd starts us again (the new version, after an update).
func restart() {
    if underLaunchd { exit(75) }
    if let exe = Bundle.main.executableURL { _ = try? Process.run(exe, arguments: []) }
    exit(0)
}
