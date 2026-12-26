import AppKit

// Accessibility: the Cmd-Tab event tap. Screen Recording: previews only, so it
// is never asked for in list style.

func openPrivacyPane(_ pane: String) {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)!)
}

/// macOS 27.3 stopped showing its own Accessibility prompt and moved apps like
/// this one to another pane, so say where to go.
func requestAccessibility() {
    guard !AXIsProcessTrusted() else { return }
    let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
    guard #available(macOS 27.3, *) else { return }
    let a = NSAlert()
    a.messageText = "Allow \(appName) to use ⌘Tab"
    a.informativeText = "In System Settings, open Privacy & Security, then System & App Protection Override, and turn on \(appName)."
    a.addButton(withTitle: "Open System Settings")
    a.addButton(withTitle: "Later")
    NSApp.activate(ignoringOtherApps: true)
    if a.runModal() == .alertFirstButtonReturn { openPrivacyPane("Accessibility") }
}

var screenTimer: Timer?

/// A process keeps the Screen Recording answer it started with, so previews
/// stay blank after the user allows it. Ask a fresh copy of ourselves, and
/// restart once it says yes.
func requestScreenRecording() {
    guard Settings.style == .previews, !CGPreflightScreenCaptureAccess() else { return }
    CGRequestScreenCaptureAccess()
    guard screenTimer == nil else { return }
    screenTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { t in
        guard Settings.style == .previews else { t.invalidate(); screenTimer = nil; return }
        DispatchQueue.global(qos: .utility).async {
            let p = Process()
            p.executableURL = Bundle.main.executableURL
            p.arguments = ["--can-record"]
            guard (try? p.run()) != nil else { return }
            p.waitUntilExit()
            guard p.terminationStatus == 0 else { return }
            DispatchQueue.main.async { log("screen recording allowed"); restart() }
        }
    }
}
