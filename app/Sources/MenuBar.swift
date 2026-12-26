import AppKit

// MARK: Menu bar

final class MenuBar: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()

    override init() {
        super.init()
        item.autosaveName = label
        item.button?.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: appName)
        menu.delegate = self
        item.menu = menu
    }

    /// Rebuilt on every open so the checkmarks match the stored settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let header = NSMenuItem(title: "\(appName) \(appVersion)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        if !AXIsProcessTrusted() { action("Allow Accessibility…", #selector(allowAccessibility)) }
        if Settings.style == .previews, !CGPreflightScreenCaptureAccess() {
            action("Allow Screen Recording…", #selector(allowScreenRecording))
        }
        if let v = Updater.available { action("Update to \(v)", #selector(update)) }
        menu.addItem(.separator())
        add("Style", key: "style", Style.allCases.map { ($0.rawValue, $0.rawValue.capitalized) },
            current: Settings.style.rawValue)
        add("Size", key: "size", Size.allCases.map { ($0.rawValue, $0.rawValue.capitalized) },
            current: Settings.size.rawValue)
        add("Previews per row", key: "perRow", (3...8).map { (String($0), String($0)) },
            current: String(Settings.perRow), enabled: Settings.style == .previews)
        add("Order", key: "order", [("recent", "Most recent first"), ("number", "Workspace, then window")],
            current: Settings.order.rawValue)
        action("Show window titles", #selector(toggleTitles), on: Settings.showTitles)
        action("Update automatically", #selector(toggleAutoUpdate), on: Settings.autoUpdate)
        menu.addItem(.separator())
        action("Show switcher", #selector(preview))
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: ""))
    }

    func action(_ title: String, _ sel: Selector, on: Bool = false) {
        let mi = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        mi.target = self
        mi.state = on ? .on : .off
        menu.addItem(mi)
    }

    func add(_ title: String, key: String, _ options: [(value: String, label: String)], current: String, enabled: Bool = true) {
        let sub = NSMenu()
        for o in options {
            let mi = NSMenuItem(title: o.label, action: #selector(pick(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = [key, o.value]
            mi.state = o.value == current ? .on : .off
            sub.addItem(mi)
        }
        let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        top.submenu = sub
        top.isEnabled = enabled
        menu.addItem(top)
    }

    @objc func pick(_ sender: NSMenuItem) {
        guard let kv = sender.representedObject as? [String] else { return }
        if kv[0] == "perRow" { Settings.d.set(Int(kv[1]), forKey: kv[0]) } else { Settings.d.set(kv[1], forKey: kv[0]) }
        if kv[0] == "style" { requestScreenRecording() }
    }

    @objc func allowAccessibility() { requestAccessibility(); openPrivacyPane("Accessibility") }
    @objc func allowScreenRecording() { requestScreenRecording(); openPrivacyPane("ScreenCapture") }
    @objc func update() { Updater.check(manual: true) }
    @objc func toggleAutoUpdate() { Settings.d.set(!Settings.autoUpdate, forKey: "autoUpdate") }
    @objc func toggleTitles() { Settings.d.set(!Settings.showTitles, forKey: "showTitles") }

    /// Shows the switcher for 2.5s so a setting can be checked without ⌘Tab.
    @objc func preview() {
        switcher.open(backward: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { if !keys.session { switcher.close() } }
    }
}
