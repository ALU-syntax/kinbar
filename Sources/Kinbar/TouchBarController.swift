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
    private let trayOutline = ProgressOutline()
    private let modalBar = NSTouchBar()
    private let stack = NSStackView()
    private var cards: [String: SessionCard] = [:]
    private var layoutKey: String?
    private var lastTrayKey: String?
    private var lastTrayImage: NSImage?
    private var flashUntil = Date.distantPast
    private var flashColor = Look.doneBezelFlash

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
        trayOutline.attach(to: trayButton)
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
            let card = SessionCard(sessionId: s.id, avatarAspect: Avatar.aspect, target: self, action: #selector(tapCard(_:)))
            cards[s.id] = card
            stack.addArrangedSubview(card)
        }
    }

    /// The avatar's aspect ratio changed: rebuild cards and redraw the button.
    func avatarChanged() {
        lastTrayImage = nil
        rebuildCardsIfNeeded(force: true)
        render(tick: 0)
    }

    /// Blinks the Control Strip button for 4 seconds (green: finished, red: needs input).
    func flash(needsInput: Bool) {
        flashColor = needsInput ? Look.waitFlash : Look.doneBezelFlash
        flashUntil = Date().addingTimeInterval(4)
    }

    func render(tick: Int) {
        let summary = store.summary
        let flashing = Date() < flashUntil
        let flashOn = flashing && (tick / 4) % 2 == 0

        // Control Strip: avatar + coloured counts (white while blinking).
        let image = Avatar.image(summary.pose, tick: tick, height: SessionCard.avatarHeight)
        if image !== lastTrayImage { trayButton.image = image; lastTrayImage = image }
        let trayKey = summary.countText + (flashOn ? "#on" : "")
        if trayKey != lastTrayKey {
            lastTrayKey = trayKey
            let title = NSMutableAttributedString()
            for (i, part) in summary.countParts.enumerated() {
                let color: NSColor
                switch part.kind {
                case .working: color = Look.coral
                case .needsInput: color = Look.waitText
                case .done: color = Look.doneText
                }
                title.append(NSAttributedString(string: (i > 0 ? " " : "") + part.text, attributes: [
                    .foregroundColor: flashOn ? NSColor.white : color,
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold),
                ]))
            }
            trayButton.attributedTitle = title
            trayButton.imagePosition = title.length == 0 ? .imageOnly : .imageLeading
        }
        let bezel = flashOn ? flashColor : Look.idleBezel
        if trayButton.bezelColor != bezel { trayButton.bezelColor = bezel }
        // Outline while any session works, except while blinking.
        trayOutline.isHidden = summary.working == 0 || flashing
        if !trayOutline.isHidden { trayOutline.setPhase(ProgressOutline.phase(tick: tick)) }

        // Cards. A per-session offset keeps the avatars from moving in lockstep.
        for s in store.sessions {
            guard let card = cards[s.id] else { continue }
            let state = store.display(s)
            let offset = Int(s.pid ?? 0) % 7
            card.update(topText: "\(s.name)  \(ShortDuration.since(s.since))",
                        bottomText: Self.detail(for: s, state: state),
                        image: Avatar.image(state.pose, tick: tick + offset, height: SessionCard.avatarHeight),
                        tint: Self.tint(for: state),
                        progress: state == .working ? ProgressOutline.phase(tick: tick + offset * 3) : nil)
        }
    }

    static func detail(for s: Session, state: DisplayState) -> String {
        switch state {
        case .working, .waiting, .error: return s.activity ?? Strings.status(state)
        case .done: return "✓ " + Strings.status(.done)
        case .idle: return Strings.status(.idle)
        }
    }

    static func tint(for state: DisplayState) -> NSColor {
        switch state {
        case .waiting, .error: return Look.waitBezel
        case .done: return Look.doneBezel
        case .working, .idle: return Look.idleBezel
        }
    }

    // MARK: Actions

    @objc private func tapCard(_ sender: SessionCard) {
        focus(sender.sessionId)   // focuses the terminal tab and marks the session seen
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
    static let waitBezel = NSColor(srgbRed: 0.42, green: 0.11, blue: 0.11, alpha: 1)
    static let doneBezel = NSColor(srgbRed: 0.10, green: 0.32, blue: 0.17, alpha: 1)
    static let waitText = NSColor.systemRed
    static let doneText = NSColor.systemGreen
    static let waitFlash = NSColor.systemRed
    static let doneBezelFlash = NSColor.systemGreen
}
