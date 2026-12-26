// AeroSpace Cmd-Tab: a Cmd-Tab window switcher for AeroSpace.
//
// Hold Command, press Tab: every window on every workspace, most recently
// focused first, each with its app icon, title and workspace. Tab / Shift-Tab
// or the arrow keys move, release Command to switch (`aerospace focus
// --window-id`), Esc cancels, click picks.
//
// Focus order comes from `aerospace subscribe` (focus-changed carries the
// window id). Previews come from ScreenCaptureKit, which still captures
// windows AeroSpace parks off screen. A capture lists every process on the
// Mac, so they are cached: refreshed for the focused workspace once switching
// settles, and on open only for windows with no or a stale image, after the
// panel is already on screen.
import AppKit

let arguments = CommandLine.arguments
if arguments.contains("--version") { print(appVersion); exit(0) }
if arguments.contains("--can-record") { exit(CGPreflightScreenCaptureAccess() ? 0 : 1) }

if let i = arguments.firstIndex(of: "--screenshot"), i + 1 < arguments.count { renderSample(to: arguments[i + 1]); exit(0) }

// `--show` opens the switcher once for 3 s beside the real instance: no menu
// bar item, no event tap, system Cmd-Tab untouched.
let debugShow = arguments.contains("--show")
if !debugShow { handOverToLaunchd() }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
let switcher = Switcher()
let keys = Keys(switcher)
let menuBar: MenuBar? = debugShow ? nil : MenuBar()

// Seed: focus order from the last run (unknown windows go after it in
// workspace order), the window list, and an image of every window so the
// first open has previews.
focusedWorkspace = aerospace(["list-workspaces", "--focused"]).trimmingCharacters(in: .whitespacesAndNewlines)
mru = (UserDefaults.standard.array(forKey: "mru") as? [Int] ?? []).map { CGWindowID($0) }
refreshWindows { if Settings.style == .previews { capture(windowCache.map(\.id)) { _, _ in } } }
startSubscriber()

var signalSources: [DispatchSourceSignal] = []
if debugShow {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { switcher.open(backward: false) }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { switcher.close(); exit(0) }
} else {
    log("started \(appVersion)")
    atexit { systemSwitcher(true) }
    for sig in [SIGTERM, SIGINT, SIGHUP] {
        signal(sig, SIG_IGN)
        let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
        src.setEventHandler { exit(0) }   // atexit restores the system switcher
        src.resume()
        signalSources.append(src)
    }
    watchAeroSpace()
    if AXIsProcessTrusted(), keys.start() {
        updateCmdTab()
    } else {
        log("waiting for Accessibility")
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if AXIsProcessTrusted(), keys.start() { t.invalidate(); updateCmdTab(); log("Accessibility allowed") }
        }
        DispatchQueue.main.async { requestAccessibility() }
    }
    requestScreenRecording()
    Updater.start()
}
app.run()
