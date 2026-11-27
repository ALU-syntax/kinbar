import AppKit
import KinbarCore

/// Draws the avatar for a pose. (Temporary placeholder shape until the pixel pet engine lands.)
enum Avatar {
    static let aspect: CGFloat = 1.4
    private static var cache: [String: NSImage] = [:]

    static func image(_ pose: Pose, tick: Int, height: CGFloat) -> NSImage {
        let blink = pose == .waiting && (tick / 3) % 2 == 1
        let key = "\(pose.rawValue)-\(blink)-\(height)"
        if let cached = cache[key] { return cached }
        let size = NSSize(width: (height * aspect).rounded(), height: height)
        let image = NSImage(size: size, flipped: true) { r in
            let color: NSColor
            switch pose {
            case .working: color = Look.coral
            case .waiting, .error: color = blink ? Look.waitBezel : .systemRed
            case .done: color = .systemGreen
            case .sleeping: color = NSColor(white: 0.65, alpha: 1)
            case .empty: color = NSColor(white: 0.40, alpha: 1)
            }
            let body = r.insetBy(dx: r.width * 0.12, dy: r.height * 0.2)
            color.setFill()
            NSBezierPath(roundedRect: body, xRadius: body.height * 0.3, yRadius: body.height * 0.3).fill()
            NSColor(white: 0.08, alpha: 1).setFill()
            let eye = body.height * 0.18
            for x in [body.minX + body.width * 0.3, body.maxX - body.width * 0.3 - eye] {
                let closed = pose == .sleeping || pose == .empty
                NSRect(x: x, y: body.minY + body.height * 0.35, width: eye, height: closed ? eye * 0.35 : eye).fill()
            }
            return true
        }
        cache[key] = image
        return image
    }
}
