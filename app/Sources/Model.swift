import AppKit

// MARK: Model

struct Win { let id: CGWindowID; let workspace: String; let bundleId: String; let app: String; let title: String }

/// Window ids, most recently focused first.
var mru: [CGWindowID] = []
var thumbs: [CGWindowID: NSImage] = [:]
var thumbTimes: [CGWindowID: Date] = [:]
var icons: [String: NSImage] = [:]

func touch(_ id: CGWindowID) {
    guard mru.first != id else { return }
    mru.removeAll { $0 == id }
    mru.insert(id, at: 0)
    // Survives restarts (rebuilds); window ids are stable while the window lives.
    UserDefaults.standard.set(mru.prefix(100).map { Int($0) }, forKey: "mru")
}

func icon(_ bundleId: String) -> NSImage {
    if let i = icons[bundleId] { return i }
    let i: NSImage
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
        i = NSWorkspace.shared.icon(forFile: url.path)
    } else {
        i = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil) ?? NSImage()
    }
    icons[bundleId] = i
    return i
}

/// "3" < "10" < "A": numbers numerically, then letters.
func workspaceOrder(_ a: String, _ b: String) -> Bool {
    switch (Int(a), Int(b)) {
    case let (x?, y?): return x < y
    case (_?, nil): return true
    case (nil, _?): return false
    default: return a < b
    }
}

/// Window-server sizes, excluding fully transparent overlays.
func windowSizes(_ ids: [CGWindowID]) -> [CGWindowID: CGSize] {
    guard !ids.isEmpty else { return [:] }
    // The array holds raw window ids, not NSNumbers.
    let values = UnsafeMutablePointer<UnsafeRawPointer?>.allocate(capacity: ids.count)
    defer { values.deallocate() }
    for (i, id) in ids.enumerated() { values[i] = UnsafeRawPointer(bitPattern: UInt(id)) }
    guard let arr = CFArrayCreate(nil, values, ids.count, nil),
          let info = CGWindowListCreateDescriptionFromArray(arr) as? [[String: Any]] else { return [:] }
    var out: [CGWindowID: CGSize] = [:]
    for w in info {
        guard let n = w[kCGWindowNumber as String] as? UInt32, let b = w[kCGWindowBounds as String],
              let r = CGRect(dictionaryRepresentation: b as! CFDictionary) else { continue }
        // Grok Bot's “Sand” overlays have full display bounds even when invisible.
        if (w[kCGWindowLayer as String] as? Int ?? 0) > 0,
           (w[kCGWindowAlpha as String] as? Double) == 0 { continue }
        out[n] = r.size
    }
    return out
}

/// Every real window AeroSpace lists outside the hidden workspaces, in AeroSpace's order
/// (workspace, then tree), plus the focused window's id (0 if none).
/// Blocking: two `aerospace` calls, so keep it off the open path.
func fetchWindows() -> (wins: [Win], focused: CGWindowID) {
    var focused: CGWindowID = 0
    let group = DispatchGroup()
    group.enter()
    DispatchQueue.global(qos: .userInteractive).async {
        focused = UInt32(aerospace(["list-windows", "--focused", "--format", "%{window-id}"])
            .trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        group.leave()
    }
    let out = aerospace(["list-windows", "--all", "--format",
                         "%{window-id}\t%{workspace}\t%{app-bundle-id}\t%{app-name}\t%{window-title}"])
    group.wait()

    let hidden = Settings.hiddenWorkspaces
    var wins: [Win] = []
    for line in out.split(separator: "\n") {
        let f = line.split(separator: "\t", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
        guard f.count == 5, let id = UInt32(f[0]), !hidden.contains(f[1]) else { continue }
        wins.append(Win(id: id, workspace: f[1], bundleId: f[2], app: f[3], title: f[4]))
    }
    // Skip missing windows, transparent overlays and negligible sizes.
    let sizes = windowSizes(wins.map(\.id))
    wins.removeAll { w in sizes[w.id].map { $0.width <= 1 || $0.height <= 1 } ?? true }
    return (wins, focused)
}

/// Last fetch. Spawning `aerospace` while Cmd-Tab is down takes ~100 ms, so
/// the switcher opens from this and refreshes it right after.
var windowCache: [Win] = []
var cacheReady = false
var refreshGeneration = 0

/// Fetches in the background; `done` runs on main with the fresh list.
func refreshWindows(_ done: (() -> Void)? = nil) {
    refreshGeneration += 1
    let gen = refreshGeneration
    DispatchQueue.global(qos: .userInitiated).async {
        let r = fetchWindows()
        DispatchQueue.main.async {
            if gen == refreshGeneration || !cacheReady {
                windowCache = r.wins
                cacheReady = true
                if r.focused != 0, mru.first != r.focused { touch(r.focused) }
                // Forget closed windows.
                let live = Set(r.wins.map(\.id))
                for id in thumbs.keys where !live.contains(id) { thumbs[id] = nil; thumbTimes[id] = nil }
                if mru.count > 100 { mru = mru.filter { live.contains($0) } }
            }
            done?()
        }
    }
}

var refreshPending = false
/// Coalesces bursts of AeroSpace events into one fetch.
func scheduleRefresh() {
    guard !refreshPending else { return }
    refreshPending = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { refreshPending = false; refreshWindows() }
}

/// Switcher order: recent (MRU, unknown windows after in workspace order) or
/// by workspace then window.
func arrange(_ wins: [Win]) -> [Win] {
    let pos = Dictionary(wins.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
    func byNumber(_ a: Win, _ b: Win) -> Bool {
        a.workspace != b.workspace ? workspaceOrder(a.workspace, b.workspace) : pos[a.id]! < pos[b.id]!
    }
    if Settings.order == .number { return wins.sorted(by: byNumber) }
    let rank = Dictionary(mru.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    return wins.sorted { a, b in
        let ra = rank[a.id] ?? Int.max, rb = rank[b.id] ?? Int.max
        return ra != rb ? ra < rb : byNumber(a, b)
    }
}
