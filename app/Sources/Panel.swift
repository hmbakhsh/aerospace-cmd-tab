import AppKit

let labelHeight: CGFloat = 30
let cardPadding: CGFloat = 10
let cardGap: CGFloat = 10
let panelPadding: CGFloat = 18

// MARK: View

final class CardsView: NSView {
    var list: [Win] = []
    var selected = 0
    var columns = 1
    var thumbSize = NSSize(width: 260, height: 162)
    var onHover: ((Int) -> Void)?
    var onClick: ((Int) -> Void)?
    override var isFlipped: Bool { true }

    var style = Style.list
    var listWidth: CGFloat = 560

    var cardSize: NSSize {
        if style == .list { return NSSize(width: listWidth, height: Settings.row.height) }
        return NSSize(width: thumbSize.width + 2 * cardPadding, height: thumbSize.height + cardPadding + labelHeight)
    }

    func cardRect(_ i: Int) -> NSRect {
        let c = cardSize
        if style == .list {
            return NSRect(x: panelPadding / 2, y: panelPadding / 2 + CGFloat(i) * c.height, width: c.width, height: c.height)
        }
        // Last row centred.
        let row = i / columns, col = i % columns
        let inRow = min(columns, list.count - row * columns)
        let rowWidth = CGFloat(inRow) * c.width + CGFloat(inRow - 1) * cardGap
        let fullWidth = CGFloat(columns) * c.width + CGFloat(columns - 1) * cardGap
        let x = panelPadding + (fullWidth - rowWidth) / 2 + CGFloat(col) * (c.width + cardGap)
        return NSRect(x: x, y: panelPadding + CGFloat(row) * (c.height + cardGap), width: c.width, height: c.height)
    }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    func index(at p: NSPoint) -> Int? { list.indices.first { cardRect($0).contains(p) } }
    /// Where the cursor was when the panel opened: it only selects once it has
    /// really moved (AeroSpace parks it mid-screen, i.e. on some card).
    var openMouse = NSPoint.zero
    override func mouseMoved(with e: NSEvent) {
        let m = NSEvent.mouseLocation
        guard hypot(m.x - openMouse.x, m.y - openMouse.y) > 4 else { return }
        openMouse = NSPoint(x: -1e6, y: -1e6)
        if let i = index(at: convert(e.locationInWindow, from: nil)) { onHover?(i) }
    }
    override func mouseDown(with e: NSEvent) { if let i = index(at: convert(e.locationInWindow, from: nil)) { onClick?(i) } }

    func redraw(_ id: CGWindowID) {
        if let i = list.firstIndex(where: { $0.id == id }) { setNeedsDisplay(cardRect(i)) }
    }

    override func draw(_ dirty: NSRect) {
        for (i, w) in list.enumerated() {
            let card = cardRect(i)
            guard card.intersects(dirty) else { continue }
            if style == .list {
                if i == selected {
                    NSColor.controlAccentColor.withAlphaComponent(0.55).setFill()
                    NSBezierPath(roundedRect: card, xRadius: 8, yRadius: 8).fill()
                }
                let r = Settings.row
                drawListRow(w, in: card.insetBy(dx: 12, dy: 0), font: r.font, iconSize: r.icon)
                continue
            }
            if i == selected {
                let path = NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12)
                NSColor.controlAccentColor.withAlphaComponent(0.35).setFill(); path.fill()
                NSColor.controlAccentColor.setStroke(); path.lineWidth = 2; path.stroke()
            }
            let thumb = NSRect(x: card.minX + cardPadding, y: card.minY + cardPadding,
                               width: thumbSize.width, height: thumbSize.height)
            drawPreview(w, in: thumb)
            drawLabel(w, in: NSRect(x: thumb.minX, y: thumb.maxY + 2, width: thumb.width, height: labelHeight - 6))
        }
    }

    func drawPreview(_ w: Win, in rect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let clip = NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8)
        NSColor.black.withAlphaComponent(0.18).setFill(); clip.fill()
        clip.addClip()
        if let img = thumbs[w.id] {
            img.draw(in: fit(img.size, in: rect.insetBy(dx: 4, dy: 4)), from: .zero, operation: .sourceOver, fraction: 1,
                     respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
        } else {
            let s: CGFloat = min(64, rect.height * 0.6)
            icon(w.bundleId).draw(in: NSRect(x: rect.midX - s / 2, y: rect.midY - s / 2, width: s, height: s))
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Workspace name in a small rounded badge; returns its width.
    @discardableResult
    func drawBadge(_ name: String, at x: CGFloat, midY: CGFloat, font: NSFont, minWidth: CGFloat = 0) -> CGFloat {
        let text = NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: NSColor.labelColor])
        let ts = text.size()
        let h = ceil(font.ascender - font.descender) + 2
        let w = max(ts.width + 10, h, minWidth)
        let r = NSRect(x: x, y: midY - h / 2, width: w, height: h)
        NSColor.labelColor.withAlphaComponent(0.16).setFill()
        NSBezierPath(roundedRect: r, xRadius: h / 2, yRadius: h / 2).fill()
        text.draw(at: NSPoint(x: r.midX - ts.width / 2, y: r.midY - ts.height / 2))
        return w
    }

    func drawTitle(_ w: Win, from x: CGFloat, to maxX: CGFloat, midY: CGFloat, font: NSFont) {
        let style = NSMutableParagraphStyle(); style.lineBreakMode = .byTruncatingTail
        let title = NSAttributedString(string: Settings.showTitles ? shortTitle(w) : w.app, attributes: [
            .font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: style])
        let h = ceil(font.ascender - font.descender)
        // Flipped view: a string drawn at y has its baseline at y + ascender.
        let y = midY + font.capHeight / 2 - font.ascender
        title.draw(with: NSRect(x: x, y: y, width: maxX - x, height: h),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    /// Preview card label: app icon, title, workspace badge on the right.
    func drawLabel(_ w: Win, in rect: NSRect) {
        let size: CGFloat = 13, iconSize: CGFloat = 16
        let badgeFont = NSFont.monospacedDigitSystemFont(ofSize: size - 2, weight: .semibold)
        let midY = rect.midY
        icon(w.bundleId).draw(in: NSRect(x: rect.minX + 2, y: midY - iconSize / 2, width: iconSize, height: iconSize))
        let bw = NSAttributedString(string: w.workspace, attributes: [.font: badgeFont]).size().width + 10
        let badgeX = rect.maxX - max(bw, ceil(badgeFont.ascender - badgeFont.descender) + 2) - 2
        drawBadge(w.workspace, at: badgeX, midY: midY, font: badgeFont)
        drawTitle(w, from: rect.minX + 2 + iconSize + 6, to: badgeX - 6, midY: midY,
                  font: NSFont.systemFont(ofSize: size, weight: .medium))
    }

    /// List row: workspace badge (fixed width, so rows line up), app icon, title.
    func drawListRow(_ w: Win, in rect: NSRect, font size: CGFloat, iconSize: CGFloat) {
        let badgeFont = NSFont.monospacedDigitSystemFont(ofSize: size - 1, weight: .semibold)
        let slot = ("10" as NSString).size(withAttributes: [.font: badgeFont]).width + 12
        let midY = rect.midY
        drawBadge(w.workspace, at: rect.minX, midY: midY, font: badgeFont, minWidth: slot)
        var x = rect.minX + slot + 10
        icon(w.bundleId).draw(in: NSRect(x: x, y: midY - iconSize / 2, width: iconSize, height: iconSize))
        x += iconSize + 8
        drawTitle(w, from: x, to: rect.maxX - 2, midY: midY, font: NSFont.systemFont(ofSize: size, weight: .medium))
    }

    /// "Page - Helium – 36 Labs" -> "Page"; empty or app-only titles -> app name.
    func shortTitle(_ w: Win) -> String {
        var t = w.title
        for sep in [" - ", " – ", " — "] {
            if let r = t.range(of: sep + w.app, options: .backwards) { t = String(t[..<r.lowerBound]) }
        }
        t = t.trimmingCharacters(in: .whitespaces)
        return t.isEmpty || t == w.app ? w.app : t
    }

    func fit(_ size: NSSize, in r: NSRect) -> NSRect {
        guard size.width > 0, size.height > 0 else { return r }
        let s = min(r.width / size.width, r.height / size.height)
        let w = size.width * s, h = size.height * s
        return NSRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h)
    }
}

final class Panel: NSPanel {
    let effect = NSVisualEffectView()
    let cards = CardsView()

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        effect.material = .hudWindow
        effect.state = .active
        effect.blendingMode = .behindWindow
        effect.maskImage = Panel.mask(radius: 20)
        contentView = effect
        effect.addSubview(cards)
    }

    // Behind-window blur ignores layer corner radii; shape it with a mask.
    static func mask(radius: CGFloat) -> NSImage {
        let e = radius * 2 + 1
        let img = NSImage(size: NSSize(width: e, height: e), flipped: false) { r in
            NSColor.black.setFill(); NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill(); return true
        }
        img.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        img.resizingMode = .stretch
        return img
    }

    func show(_ list: [Win], selected: Int) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        else { return }
        let sf = screen.frame, vf = screen.visibleFrame
        cards.style = Settings.style
        cards.list = list
        cards.selected = selected
        cards.openMouse = mouse
        let size: NSSize
        if cards.style == .list {
            cards.columns = 1
            cards.listWidth = min(Settings.row.width, vf.width * 0.9)
            size = NSSize(width: cards.listWidth + panelPadding,
                          height: CGFloat(list.count) * Settings.row.height + panelPadding)
            effect.maskImage = Panel.mask(radius: 14)
        } else {
            var tw = Settings.thumbWidth
            let maxWidth = vf.width * 0.92 - 2 * panelPadding
            let maxHeight = vf.height * 0.92 - 2 * panelPadding
            let aspect = sf.height / sf.width
            // Up to perRow cards per row; fewer (then smaller) if they don't fit.
            var cols = min(list.count, Settings.perRow)
            while cols > 1, CGFloat(cols) * (tw + 2 * cardPadding) + CGFloat(cols - 1) * cardGap > maxWidth { cols -= 1 }
            if CGFloat(cols) * (tw + 2 * cardPadding) > maxWidth { tw = maxWidth / CGFloat(cols) - 2 * cardPadding }
            cols = max(cols, 1)
            // Many windows: more columns of smaller cards until every row fits on screen.
            func height(_ tw: CGFloat, _ cols: Int) -> CGFloat {
                let rows = CGFloat((list.count + cols - 1) / cols)
                return rows * (tw * aspect + cardPadding + labelHeight) + (rows - 1) * cardGap
            }
            while height(tw, cols) > maxHeight, tw > 120 {
                let wider = cols + 1
                let fitTw = (maxWidth - CGFloat(wider - 1) * cardGap) / CGFloat(wider) - 2 * cardPadding
                if wider <= list.count, fitTw >= 120 { cols = wider; tw = min(tw, fitTw) } else { tw -= 10 }
            }
            cards.columns = cols
            cards.thumbSize = NSSize(width: tw, height: tw * aspect)
            let rows = (list.count + cards.columns - 1) / cards.columns
            let c = cards.cardSize
            size = NSSize(width: CGFloat(cards.columns) * c.width + CGFloat(cards.columns - 1) * cardGap + 2 * panelPadding,
                          height: CGFloat(rows) * c.height + CGFloat(rows - 1) * cardGap + 2 * panelPadding)
            effect.maskImage = Panel.mask(radius: 20)
        }
        setFrame(NSRect(x: vf.midX - size.width / 2, y: vf.midY - size.height / 2, width: size.width, height: size.height),
                 display: false)
        cards.frame = NSRect(origin: .zero, size: size)
        cards.needsDisplay = true
        orderFrontRegardless()
    }
}
