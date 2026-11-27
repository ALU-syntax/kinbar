import AppKit

/// An indeterminate progress outline: a glowing coral "comet" that circles the button over a
/// faint track. Claude Code reports no percentage, so it is driven by the app's animation tick.
final class ProgressOutline: NSView {
    private let track = CAShapeLayer()
    private let comet = CAShapeLayer()
    private var perimeter: CGFloat = 1
    var cornerRadius: CGFloat = 6

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for l in [track, comet] {
            l.fillColor = nil
            l.lineCap = .round
            layer?.addSublayer(l)
        }
        track.strokeColor = Look.coral.withAlphaComponent(0.28).cgColor
        track.lineWidth = 1
        comet.strokeColor = Look.coral.cgColor
        comet.lineWidth = 2
        comet.shadowColor = Look.coral.cgColor
        comet.shadowRadius = 3
        comet.shadowOpacity = 1
        comet.shadowOffset = .zero
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Never takes touches; taps go to the button underneath.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        let r = bounds.insetBy(dx: 1, dy: 1)
        guard r.width > 0, r.height > 0 else { return }
        let radius = min(cornerRadius, r.height / 2)
        let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
        perimeter = 2 * (r.width + r.height) - (8 - 2 * .pi) * radius
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for l in [track, comet] { l.frame = bounds; l.path = path }
        let segment = perimeter * 0.22
        comet.lineDashPattern = [NSNumber(value: Double(segment)), NSNumber(value: Double(perimeter - segment))]
        CATransaction.commit()
    }

    /// `t` in 0…1: the comet's position around the outline.
    func setPhase(_ t: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        comet.lineDashPhase = -t * perimeter
        CATransaction.commit()
    }

    /// One lap every 20 ticks (≈ 1.6 s at 80 ms per tick).
    static func phase(tick: Int) -> CGFloat { CGFloat(((tick % 20) + 20) % 20) / 20 }

    /// Pins the outline to all edges of `view`.
    func attach(to view: NSView) {
        translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(self)
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: view.leadingAnchor),
            trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topAnchor.constraint(equalTo: view.topAnchor),
            bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }
}
