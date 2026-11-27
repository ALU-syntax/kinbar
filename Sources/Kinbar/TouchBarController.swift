import AppKit
import KinbarCore

/// The Control Strip button and the session list it opens (a system-modal Touch Bar).
final class TouchBarController: NSObject, NSTouchBarDelegate {
    static let trayId = NSTouchBarItem.Identifier("io.github.alu-syntax.kinbar.tray")
    static let listId = NSTouchBarItem.Identifier("io.github.alu-syntax.kinbar.list")
    static let clearId = NSTouchBarItem.Identifier("io.github.alu-syntax.kinbar.clear")
    static let listWidth: CGFloat = 500

    private let store: SessionStore
    private let focus: (String) -> Void
    private let trayItem = NSCustomTouchBarItem(identifier: trayId)
    private var trayButton: NSButton!
    private let modalBar = NSTouchBar()
    private let stack = NSStackView()
    private var cards: [String: NSButton] = [:]
    private var layoutKey: String?

    init(store: SessionStore, focus: @escaping (String) -> Void) {
        self.store = store
        self.focus = focus
        super.init()
        modalBar.delegate = self
        modalBar.defaultItemIdentifiers = [Self.listId, .flexibleSpace, Self.clearId]

        trayButton = NSButton(title: Kinbar.name, target: self, action: #selector(openModal))
        trayButton.bezelColor = Look.idleBezel
        trayButton.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        trayButton.imagePosition = .imageLeading
        trayButton.imageHugsTitle = true
        trayItem.view = trayButton

        guard TouchBarPrivate.isAvailable else { return }
        TouchBarPrivate.showsCloseBoxWhenFrontmost(true)
        TouchBarPrivate.addSystemTrayItem(trayItem)
        TouchBarPrivate.setControlStripPresence(Self.trayId, true)
    }

    /// The system sometimes resets the Control Strip; call this periodically.
    func reassertPresence() {
        guard TouchBarPrivate.isAvailable else { return }
        TouchBarPrivate.setControlStripPresence(Self.trayId, true)
    }

    @objc func openModal() {
        rebuildCardsIfNeeded(force: true)
        render(tick: 0)
        TouchBarPrivate.presentSystemModal(modalBar, trayId: Self.trayId)
    }

    func closeModal() {
        TouchBarPrivate.minimizeSystemModal(modalBar)
    }

    // MARK: Rendering

    /// Rebuilds the cards only when the set of sessions changes.
    func rebuildCardsIfNeeded(force: Bool = false) {
        let key = store.sessions.map(\.id).joined(separator: ",")
        guard force || key != layoutKey else { return }
        layoutKey = key
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        cards.removeAll()
        if store.sessions.isEmpty {
            stack.addArrangedSubview(NSTextField(labelWithString: Strings.noSessions))
        }
        for s in store.sessions {
            let card = NSButton(title: s.name, target: self, action: #selector(tapCard(_:)))
            card.identifier = NSUserInterfaceItemIdentifier(s.id)
            cards[s.id] = card
            stack.addArrangedSubview(card)
        }
    }

    func render(tick: Int) {
        let summary = store.summary
        let title = summary.countText.isEmpty ? Kinbar.name : summary.countText
        if trayButton.title != title { trayButton.title = title }
        for s in store.sessions {
            guard let card = cards[s.id] else { continue }
            let title = "\(s.name)  \(ShortDuration.since(s.since))"
            if card.title != title { card.title = title }
        }
    }

    // MARK: Actions

    @objc private func tapCard(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        focus(id)
        closeModal()
    }

    @objc private func clearAll() {
        store.markAllSeen()
        render(tick: 0)
    }

    // MARK: NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: id)
        switch id {
        case Self.clearId:
            let button = NSButton(title: "✓", target: self, action: #selector(clearAll))
            button.toolTip = Strings.clearDone
            item.view = button
            item.customizationLabel = Strings.clearDone
        case Self.listId:
            // A fixed-width scroll view: items that are too wide get hidden by the system.
            let scroll = NSScrollView()
            scroll.drawsBackground = false
            scroll.hasHorizontalScroller = false
            scroll.hasVerticalScroller = false
            stack.orientation = .horizontal
            stack.spacing = 6
            stack.translatesAutoresizingMaskIntoConstraints = false
            scroll.documentView = stack
            let clip = scroll.contentView
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
                stack.topAnchor.constraint(equalTo: clip.topAnchor),
                stack.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
                scroll.widthAnchor.constraint(equalToConstant: Self.listWidth),
            ])
            item.view = scroll
        default:
            return nil
        }
        return item
    }
}

/// Shared colors.
enum Look {
    static let coral = NSColor(srgbRed: 0xD9 / 255, green: 0x77 / 255, blue: 0x57 / 255, alpha: 1)
    static let idleBezel = NSColor(white: 0.20, alpha: 1)
}
