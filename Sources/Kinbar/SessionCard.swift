import AppKit
import KinbarCore

/// A stack view that ignores touches, so taps fall through to the card button underneath.
final class PassthroughStack: NSStackView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// One session in the Touch Bar list: avatar + `name  duration` over the live activity.
/// Two custom labels instead of a two-line attributedTitle (NSButton clips the second line).
final class SessionCard: NSButton {
    static let avatarHeight: CGFloat = 30
    let sessionId: String
    private let icon = NSImageView()
    private let top = SessionCard.label(size: 11, weight: .semibold, color: .white)
    private let bottom = SessionCard.label(size: 10, weight: .regular, color: NSColor(white: 1, alpha: 0.85))
    private var lastImage: NSImage?
    private let outline = ProgressOutline()

    init(sessionId: String, avatarAspect: CGFloat, target: AnyObject, action: Selector) {
        self.sessionId = sessionId
        super.init(frame: .zero)
        title = ""
        bezelStyle = .rounded
        self.target = target
        self.action = action
        icon.imageScaling = .scaleProportionallyDown

        let texts = NSStackView(views: [top, bottom])
        texts.orientation = .vertical
        texts.alignment = .leading
        texts.spacing = -1
        let row = PassthroughStack(views: [icon, texts])
        row.orientation = .horizontal
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: (Self.avatarHeight * avatarAspect).rounded()),
            icon.heightAnchor.constraint(equalToConstant: Self.avatarHeight),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        outline.attach(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private static func label(size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSTextField {
        let l = NSTextField(labelWithString: "")
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = color
        l.lineBreakMode = .byTruncatingTail
        l.widthAnchor.constraint(lessThanOrEqualToConstant: 190).isActive = true
        return l
    }

    /// Cheap to call every frame: only touches views whose content changed.
    /// `progress`: comet position 0…1 while working, `nil` hides the outline.
    func update(topText: String, bottomText: String, image: NSImage, tint: NSColor, progress: CGFloat?) {
        outline.isHidden = progress == nil
        if let progress { outline.setPhase(progress) }
        if top.stringValue != topText { top.stringValue = topText }
        if bottom.stringValue != bottomText { bottom.stringValue = bottomText }
        if image !== lastImage { icon.image = image; lastImage = image }
        if bezelColor != tint { bezelColor = tint }
    }
}
