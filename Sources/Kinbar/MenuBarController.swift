import AppKit
import KinbarCore
import KinbarPets

/// The status item and its menu. Fully usable on Macs without a Touch Bar.
final class MenuBarController: NSObject, NSMenuDelegate {
    private let store: SessionStore
    private let focus: (String) -> Void
    /// Called after the user picks another avatar (card widths change).
    var avatarChanged: (() -> Void)?
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var lastTitle: String?
    private var lastImage: NSImage?
    static let avatarHeight: CGFloat = 20

    init(store: SessionStore, focus: @escaping (String) -> Void) {
        self.store = store
        self.focus = focus
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.toolTip = Strings.appTagline
    }

    /// Avatar (same animation as the Touch Bar) followed by the counts.
    func render(tick: Int) {
        let summary = store.summary
        let image = Avatar.image(summary.pose, tick: tick, height: Self.avatarHeight)
        if image !== lastImage {
            lastImage = image
            statusItem.button?.image = image
            statusItem.button?.imagePosition = .imageLeading
        }
        let counts = summary.countText
        let title = counts.isEmpty ? "" : " " + counts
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
        // Without the plugin Kinbar only sees a coarse status; say so up front.
        switch store.pluginSetupState() {
        case .missing:
            let setup = NSMenuItem(title: Strings.setupMenuItem, action: #selector(setUpPlugin), keyEquivalent: "")
            setup.target = self
            setup.toolTip = Strings.setupMessage
            menu.addItem(setup)
            menu.addItem(.separator())
        case .installedWaiting where !store.sessions.isEmpty:
            menu.addItem(NSMenuItem(title: Strings.setupWaiting, action: nil, keyEquivalent: ""))
            menu.addItem(.separator())
        default:
            break
        }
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
        let avatars = NSMenu()
        for pet in Avatar.library.pets {
            let item = NSMenuItem(title: Avatar.displayName(pet), action: #selector(pickAvatar(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pet.id
            item.state = pet.id == Avatar.currentId ? .on : .off
            item.image = Avatar.library.pet(id: pet.id).map {
                PetImageCache.shared.image($0, pose: .sleeping, tick: 0, height: 16)
            }
            avatars.addItem(item)
        }
        let avatarItem = NSMenuItem(title: Strings.avatar, action: nil, keyEquivalent: "")
        avatarItem.submenu = avatars
        menu.addItem(avatarItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: Strings.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func setUpPlugin() {
        PluginSetupPrompt.show()
    }

    @objc private func pickAvatar(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String, id != Avatar.currentId else { return }
        Avatar.currentId = id
        lastImage = nil
        avatarChanged?()
    }

    @objc private func pickSession(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String else { return }
        focus(id)
    }
}
