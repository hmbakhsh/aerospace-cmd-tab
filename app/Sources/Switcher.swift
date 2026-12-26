import AppKit

let staleAfter: TimeInterval = 30   // on open, recapture images older than this

// MARK: Switcher

final class Switcher {
    let panel = Panel()
    var list: [Win] = []
    var current: CGWindowID = 0
    var selected = 0
    var active = false

    init() {
        panel.cards.onHover = { [weak self] i in self?.select(i) }
        panel.cards.onClick = { [weak self] i in self?.select(i); self?.commit() }
    }

    func open(backward: Bool) {
        let t0 = Date()
        if !cacheReady { windowCache = fetchWindows().wins; cacheReady = true }   // only before the first fetch
        current = mru.first ?? 0
        list = arrange(windowCache)
        guard !list.isEmpty else { return }
        active = true
        // Start one step from the focused window (recent order: the previous one).
        if let ci = list.firstIndex(where: { $0.id == current }) {
            selected = ((ci + (backward ? -1 : 1)) % list.count + list.count) % list.count
        } else {
            selected = backward ? list.count - 1 : 0
        }
        panel.show(list, selected: selected)
        let n = list.count
        DispatchQueue.main.async {   // after this pass has drawn the panel
            log(String(format: "open: %d windows, %.0f ms to panel", n, Date().timeIntervalSince(t0) * 1000))
        }
        // The cache can miss a closed window or a new title: fetch, then patch the panel.
        refreshWindows { [weak self] in self?.refreshed() }
        captureStale()
    }

    /// After the panel is up: missing or stale images, plus the focused
    /// window (on screen, so its image is current), in card order.
    func captureStale() {
        guard Settings.style == .previews else { return }
        let now = Date()
        let want = list.map(\.id).filter { id in
            id == current || thumbs[id] == nil || now.timeIntervalSince(thumbTimes[id] ?? .distantPast) > staleAfter
        }
        DispatchQueue.main.async {
            capture(want) { [weak self] id, _ in
                if self?.active == true { self?.panel.cards.redraw(id) }
            }
        }
    }

    func refreshed() {
        guard active else { return }
        let fresh = arrange(windowCache)
        guard fresh.map(\.id) != list.map(\.id) || fresh.map(\.title) != list.map(\.title) else { return }
        guard !fresh.isEmpty else { close(); return }
        let selectedId = list[selected].id
        let resized = fresh.count != list.count
        list = fresh
        selected = list.firstIndex { $0.id == selectedId } ?? min(selected, list.count - 1)
        if resized {
            let mouse = panel.cards.openMouse
            panel.show(list, selected: selected)
            panel.cards.openMouse = mouse
            if Settings.style == .previews { capture(list.map(\.id).filter { thumbs[$0] == nil }) { [weak self] id, _ in
                if self?.active == true { self?.panel.cards.redraw(id) } } }
        } else {
            panel.cards.list = list
            panel.cards.selected = selected
            panel.cards.needsDisplay = true
        }
    }

    func move(_ delta: Int) {
        guard active, !list.isEmpty else { return }
        select(((selected + delta) % list.count + list.count) % list.count)
    }

    func select(_ i: Int) {
        guard active, list.indices.contains(i), i != selected else { return }
        selected = i
        panel.cards.selected = i
        panel.cards.needsDisplay = true
    }

    func commit() {
        guard active else { return }
        let target = list[selected].id
        close()
        guard target != current else { return }
        touch(target)
        DispatchQueue.global(qos: .userInteractive).async { _ = aerospace(["focus", "--window-id", String(target)]) }
    }

    func close() {
        active = false
        panel.orderOut(nil)
        list = []
    }
}
