import AppKit
import Darwin

/// Private Touch Bar APIs (the technique used by Pock and MTMR) that keep an item in the
/// Control Strip whatever app is frontmost. Everything is looked up at runtime, so on a Mac
/// without a Touch Bar, or if Apple removes a symbol, these calls simply do nothing.
///
/// Using private API means Kinbar cannot ship on the Mac App Store; notarization still works.
enum TouchBarPrivate {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    private typealias SetPresenceFn = @convention(c) (CFString, Bool) -> Void
    private typealias ShowCloseBoxFn = @convention(c) (Bool) -> Void

    static var isAvailable: Bool {
        dfr != nil && dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") != nil
            && (NSTouchBarItem.self as AnyObject).responds(to: NSSelectorFromString("addSystemTrayItem:"))
    }

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ present: Bool) {
        guard let dfr, let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        unsafeBitCast(sym, to: SetPresenceFn.self)(id.rawValue as CFString, present)
    }

    static func showsCloseBoxWhenFrontmost(_ show: Bool) {
        guard let dfr, let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(sym, to: ShowCloseBoxFn.self)(show)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        let cls = NSTouchBarItem.self as AnyObject
        let sel = NSSelectorFromString("addSystemTrayItem:")
        guard cls.responds(to: sel) else { return }
        _ = cls.perform(sel, with: item)
    }

    static func presentSystemModal(_ bar: NSTouchBar, trayId: NSTouchBarItem.Identifier) {
        let cls = NSTouchBar.self as AnyObject
        for name in ["presentSystemModalTouchBar:systemTrayItemIdentifier:",
                     "presentSystemModalFunctionBar:systemTrayItemIdentifier:"] { // < 10.14
            let sel = NSSelectorFromString(name)
            if cls.responds(to: sel) { _ = cls.perform(sel, with: bar, with: trayId.rawValue); return }
        }
    }

    static func minimizeSystemModal(_ bar: NSTouchBar) {
        let cls = NSTouchBar.self as AnyObject
        for name in ["minimizeSystemModalTouchBar:", "minimizeSystemModalFunctionBar:"] {
            let sel = NSSelectorFromString(name)
            if cls.responds(to: sel) { _ = cls.perform(sel, with: bar); return }
        }
    }
}
