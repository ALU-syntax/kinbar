import AppKit
import KinbarCore

/// The status item and its menu. Fully usable on Macs without a Touch Bar.
final class MenuBarController: NSObject, NSMenuDelegate {
    private let store: SessionStore
    private let focus: (String) -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var lastTitle: String?

    init(store: SessionStore, focus: @escaping (String) -> Void) {
        self.store = store
        self.focus = focus
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.toolTip = Strings.appTagline
    }

    func render() {
        let counts = store.summary.countText
        let title = counts.isEmpty ? Kinbar.name : "\(Kinbar.name) \(counts)"
        if title != lastTitle {
            lastTitle = title
            statusItem.button?.title = title
        }
    }

    /// `<icon> <name> — <activity or status> · <duration>  [<tty>]`
    static func title(for s: Session, state: DisplayState, now: Date = Date()) -> String {
        let detail = s.activity ?? Strings.status(state)
        let tty = s.tty.map { ($0 as NSString).lastPathComponent } ?? "?"
        return "\(Strings.icon(state)) \(s.name) — \(detail) · \(ShortDuration.since(s.since, now: now))  [\(tty)]"
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for s in store.sessions {
            let item = NSMenuItem(title: Self.title(for: s, state: store.display(s)),
                                  action: #selector(pickSession(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = s.id
            item.toolTip = s.cwd
            menu.addItem(item)
        }
        if store.sessions.isEmpty {
            menu.addItem(NSMenuItem(title: Strings.noSessions, action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: Strings.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func pickSession(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String else { return }
        focus(id)
    }
}
