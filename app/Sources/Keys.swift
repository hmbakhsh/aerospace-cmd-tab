import AppKit

// MARK: Keys

let kTab: Int64 = 48, kEsc: Int64 = 53, kReturn: Int64 = 36
let kLeft: Int64 = 123, kRight: Int64 = 124, kDown: Int64 = 125, kUp: Int64 = 126

final class Keys {
    let switcher: Switcher
    var tap: CFMachPort?
    /// Set from the tap itself so the next event already sees the session.
    var session = false
    var swallowedUps = Set<Int64>()

    init(_ s: Switcher) { switcher = s }

    func start() -> Bool {
        if tap != nil { return true }
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: mask, callback: { _, type, event, ref in
            Unmanaged<Keys>.fromOpaque(ref!).takeUnretainedValue().handle(type, event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = t
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    func later(_ f: @escaping () -> Void) { DispatchQueue.main.async(execute: f) }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .keyDown:
            let key = event.getIntegerValueField(.keyboardEventKeycode)
            let flags = event.flags
            if !session {
                guard takesCmdTab, key == kTab, flags.contains(.maskCommand),
                      !flags.contains(.maskControl), !flags.contains(.maskAlternate) else { return pass }
                session = true
                swallowedUps.insert(key)
                let back = flags.contains(.maskShift)
                later { self.switcher.open(backward: back) }
                return nil
            }
            swallowedUps.insert(key)
            let cols = switcher.panel.cards.columns
            switch key {
            case kTab: let back = flags.contains(.maskShift); later { self.switcher.move(back ? -1 : 1) }
            case kRight: later { self.switcher.move(1) }
            case kLeft: later { self.switcher.move(-1) }
            case kDown: later { self.switcher.move(cols) }
            case kUp: later { self.switcher.move(-cols) }
            case kEsc: session = false; later { self.switcher.close() }
            case kReturn: session = false; later { self.switcher.commit() }
            default: break
            }
            return nil
        case .keyUp:
            let key = event.getIntegerValueField(.keyboardEventKeycode)
            if swallowedUps.remove(key) != nil { return nil }
        case .flagsChanged:
            if session, !event.flags.contains(.maskCommand) {
                session = false
                later { self.switcher.commit() }
            }
        default: break
        }
        return pass
    }
}
