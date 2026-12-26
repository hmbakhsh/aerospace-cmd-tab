import AppKit

// MARK: Settings (menu bar item; also `defaults write com.hbak.aerospace-cmd-tab <key> <value>`)

enum Style: String, CaseIterable { case list, previews }
enum Size: String, CaseIterable { case small, medium, large }
enum Order: String, CaseIterable { case recent, number }

enum Settings {
    static let d = UserDefaults.standard
    static var style: Style { Style(rawValue: d.string(forKey: "style") ?? "") ?? .list }
    static var size: Size { Size(rawValue: d.string(forKey: "size") ?? "") ?? .medium }
    static var order: Order { Order(rawValue: d.string(forKey: "order") ?? "") ?? .recent }
    static var perRow: Int { let n = d.integer(forKey: "perRow"); return n == 0 ? 5 : n }
    static var showTitles: Bool { d.object(forKey: "showTitles") as? Bool ?? true }

    /// Workspaces whose windows are left out, e.g. `-array H Z`.
    static var hiddenWorkspaces: Set<String> { Set(d.stringArray(forKey: "hiddenWorkspaces") ?? []) }
    static var autoUpdate: Bool { d.object(forKey: "autoUpdate") as? Bool ?? true }

    static var thumbWidth: CGFloat { [.small: 200, .medium: 260, .large: 340][size]! }
    /// List mode: row height, type size, icon size, panel width.
    static var row: (height: CGFloat, font: CGFloat, icon: CGFloat, width: CGFloat) {
        switch size {
        case .small: return (30, 12, 16, 460)
        case .medium: return (38, 13, 20, 560)
        case .large: return (46, 15, 24, 680)
        }
    }
}
