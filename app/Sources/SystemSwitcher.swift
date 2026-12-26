import AppKit

// The Dock's app switcher is a symbolic hotkey the window server handles
// ahead of event taps. Turn it off only while ours can answer (event tap up and
// AeroSpace running), so Cmd-Tab always does something; back on when we quit.
@_silgen_name("CGSSetSymbolicHotKeyEnabled") func CGSSetSymbolicHotKeyEnabled(_ key: Int32, _ on: Bool) -> CGError
let systemSwitcherKeys: [Int32] = [1, 2]   // Cmd-Tab, Cmd-Shift-Tab
func systemSwitcher(_ on: Bool) { for k in systemSwitcherKeys { _ = CGSSetSymbolicHotKeyEnabled(k, on) } }

let aerospaceBundleIds: Set<String> = ["bobko.aerospace", "bobko.aerospace.debug"]
/// Read by the event tap: false passes Cmd-Tab through to macOS.
var takesCmdTab = false

func updateCmdTab() {
    let running = NSWorkspace.shared.runningApplications.contains { aerospaceBundleIds.contains($0.bundleIdentifier ?? "") }
    takesCmdTab = keys.tap != nil && running
    systemSwitcher(!takesCmdTab)
}

func watchAeroSpace() {
    let nc = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
        nc.addObserver(forName: name, object: nil, queue: .main) { n in
            let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard aerospaceBundleIds.contains(a?.bundleIdentifier ?? "") else { return }
            updateCmdTab()
            if takesCmdTab { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { refreshWindows() } }
        }
    }
}
