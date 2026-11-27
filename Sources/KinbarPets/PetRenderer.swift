import AppKit
import KinbarCore

/// Draws a `PetSprite` in any pose. One engine for every animal.
///
/// The body is filled with one `NSBezierPath` per palette color (the union of that color's
/// pixels), never pixel by pixel: separate rects leave hairline seams between pixels.
/// Draw order: tail → legs → body → accessory (+ `onTop` keys again) → eyes → whiskers → effects.
public enum PetRenderer {
    /// Animation frame for a pose, from the app's 80 ms tick.
    public static func frameIndex(_ pose: Pose, tick: Int) -> Int {
        let t = max(0, tick)
        switch pose {
        case .working: return (t / 2) % 8
        case .waiting: return (t / 3) % 4
        case .done: return t % 18
        case .sleeping, .empty: return (t / 2) % 24
        case .error: return (t / 2) % 4
        }
    }

    public static func frameCount(_ pose: Pose) -> Int {
        switch pose {
        case .working: return 8
        case .waiting, .error: return 4
        case .done: return 18
        case .sleeping: return 24
        case .empty: return 1
        }
    }

    static let jump: [CGFloat] = [0, 0, -0.6, -1.5, -2.3, -2.8, -3.0, -2.8, -2.3, -1.5, -0.6, 0, 0.35, 0, 0, 0, 0, 0]

    // Shared effect colors.
    static let ink = NSColor(white: 0.06, alpha: 1)
    static let gold = NSColor(srgbRed: 1, green: 0.85, blue: 0.35, alpha: 1)
    static let phoneBand = NSColor(white: 0.16, alpha: 1)
    static let phoneCup = NSColor(white: 0.22, alpha: 1)
    static let phoneAccent = NSColor(srgbRed: 0xD9 / 255, green: 0x77 / 255, blue: 0x57 / 255, alpha: 1)
    static let capColor = NSColor(srgbRed: 0.42, green: 0.53, blue: 0.92, alpha: 1)
    static let capTrim = NSColor(white: 0.96, alpha: 1)

    /// Draws into the current graphics context. `rect` must be in a flipped (top-left origin) view.
    public static func draw(_ sp: PetSprite, pose: Pose, frame f: Int, in rect: NSRect) {
        let p = min(rect.width / sp.canvas.width, rect.height / sp.canvas.height)
        let ox = CGFloat(sp.canvas.offsetX), oy = CGFloat(sp.canvas.offsetY)
        var dx: CGFloat = 0, dy: CGFloat = 0
        let gray = pose == .empty

        func color(_ c: RGBA) -> NSColor {
            let ns = NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a)
            guard gray else { return ns }
            return NSColor(white: (ns.usingColorSpace(.sRGB)?.brightnessComponent ?? 0.5) * 0.62, alpha: 1)
        }
        func color(_ ref: ColorRef) -> NSColor { color(ref.resolve(in: sp.palette) ?? RGBA(0.5, 0.5, 0.5)) }
        func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + (x + ox + dx) * p, y: rect.minY + (y + oy + dy) * p)
        }
        func pt(_ q: Point) -> NSPoint { pt(CGFloat(q.x), CGFloat(q.y)) }
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
            NSRect(origin: pt(x, y), size: NSSize(width: w * p, height: h * p))
        }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor) { c.setFill(); r(x, y, w, h).fill() }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor) {
            c.setFill(); NSBezierPath(ovalIn: r(x, y, w, h)).fill()
        }
        func stroke(_ pts: [NSPoint], _ c: NSColor, _ w: CGFloat) {
            let path = NSBezierPath()
            for (i, q) in pts.enumerated() { i == 0 ? path.move(to: q) : path.line(to: q) }
            path.lineWidth = w * p; path.lineCapStyle = .round; path.lineJoinStyle = .round
            c.setStroke(); path.stroke()
        }
        func line(_ pts: [(CGFloat, CGFloat)], _ c: NSColor, _ w: CGFloat) { stroke(pts.map { pt($0.0, $0.1) }, c, w) }
        func curve(_ a: Point, _ c1: Point, _ b: Point, _ c: NSColor, _ w: CGFloat) {
            let path = NSBezierPath()
            path.move(to: pt(a))
            path.curve(to: pt(b), controlPoint1: pt(c1), controlPoint2: pt(c1))
            path.lineWidth = w * p; path.lineCapStyle = .round
            c.setStroke(); path.stroke()
        }
        func sparkle(_ q: Point, _ s: CGFloat, _ c: NSColor) {
            let x = CGFloat(q.x), y = CGFloat(q.y)
            line([(x - s, y), (x + s, y)], c, 0.5); line([(x, y - s), (x, y + s)], c, 0.5)
        }
        func puff(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ a: CGFloat) {
            oval(x - s / 2, y - s / 2, s, s, NSColor(white: 0.82, alpha: a))
        }
        /// Effects that must not follow the body's bounce/shake.
        func fixed(_ body: () -> Void) { let saved = (dx, dy); dx = 0; dy = 0; body(); (dx, dy) = saved }

        enum Eye { case open(look: CGFloat), closed, happy, cross }
        var legH = Array(repeating: CGFloat(sp.legs.length), count: 4)
        var legLift: [CGFloat] = [0, 0, 0, 0]
        var eye = Eye.open(look: 0)
        var wag: CGFloat = 0           // -1…1 tail swing
        var tailDown = false
        var effects: [() -> Void] = []
        var accessory: (() -> Void)?
        let fx = sp.effects

        let headphones: (PetSprite.Accessories.Style) -> Void = { style in
            switch style {
            case .side:
                line([(10.6, 3.8), (10.2, 1.6), (11.0, 1.0), (12.6, 1.4)], phoneBand, 0.75)
                oval(9.2, 3.3, 2.6, 3.2, phoneCup)
                oval(9.8, 4.0, 1.4, 1.8, phoneAccent)
            case .front:
                let band = NSBezierPath()
                band.move(to: pt(1.0, 5.8))
                band.curve(to: pt(19.0, 5.8), controlPoint1: pt(0.6, -3.2), controlPoint2: pt(19.4, -3.2))
                band.lineWidth = 0.8 * p; band.lineCapStyle = .round
                phoneBand.setStroke(); band.stroke()
                for x: CGFloat in [-0.3, 18.3] {
                    oval(x, 4.4, 2.0, 3.6, phoneCup)
                    oval(x + 0.45, 5.2, 1.1, 2.0, phoneAccent)
                }
            }
        }
        let nightcap: (PetSprite.Accessories.Style) -> Void = { style in
            let cap = NSBezierPath()
            switch style {
            case .side:
                cap.move(to: pt(6.4, 2.5))
                cap.curve(to: pt(3.0, 0.6), controlPoint1: pt(6.8, -0.8), controlPoint2: pt(4.6, -1.4))
                cap.curve(to: pt(13.6, 2.5), controlPoint1: pt(5.8, -2.4), controlPoint2: pt(12.6, -1.2))
                cap.close()
                capColor.setFill(); cap.fill()
                box(6.0, 1.9, 7.9, 1.0, capTrim)
                oval(2.0, -0.2, 1.9, 1.9, capTrim)
            case .front:
                cap.move(to: pt(4.0, 2.6))
                cap.curve(to: pt(19.4, 1.4), controlPoint1: pt(5.0, -2.8), controlPoint2: pt(14.5, -3.4))
                cap.curve(to: pt(16.0, 2.6), controlPoint1: pt(18.0, 0.6), controlPoint2: pt(16.6, 1.4))
                cap.close()
                capColor.setFill(); cap.fill()
                box(3.6, 1.9, 12.8, 1.0, capTrim)
                oval(18.6, 0.5, 1.9, 1.9, capTrim)
            }
        }
        let isSideView = fx.dust != nil

        switch pose {
        case .working:   // trot in place, tail wagging fast, dust, "…", glancing eyes
            let s = f % 4
            dy = s % 2 == 1 ? -0.6 : 0
            legLift = s % 2 == 0 ? [0.8, 0, 0, 0.8] : [0, 0.8, 0.8, 0]
            legH = legLift.map { CGFloat(sp.legs.length) - $0 * 0.6 }
            eye = .open(look: isSideView && f >= 4 ? 0.35 : 0)
            wag = s % 2 == 0 ? 1 : -1
            if let style = sp.accessories?.style { accessory = { headphones(style) } }
            let dots = f % 4
            effects.append {
                fixed {
                    if let d = fx.dust {
                        for k in 0..<2 {
                            let t = (CGFloat(f % 8) / 8 + CGFloat(k) * 0.5).truncatingRemainder(dividingBy: 1)
                            puff(CGFloat(d.x) - t * 3, CGFloat(d.y) - t * 1.4, 1.2 + t * 1.6, 0.55 * (1 - t))
                        }
                    }
                    for i in 0..<dots {
                        box(CGFloat(fx.dots.x) + CGFloat(i) * 2, CGFloat(fx.dots.y), 1, 1, NSColor(white: 0.93, alpha: 1))
                    }
                }
            }
        case .waiting:   // stamping front feet, tail tip twitching, blinking red "!"
            let s = f % 4
            legLift = [0, 0, s % 2 == 0 ? 1 : 0, s % 2 == 1 ? 1 : 0]
            legH = legLift.map { CGFloat(sp.legs.length) - $0 * 0.4 }
            dy = s % 2 == 1 ? -0.3 : 0
            wag = s % 2 == 0 ? 0.4 : -0.2
            let red = NSColor(srgbRed: 1, green: 0.32, blue: 0.3, alpha: s % 2 == 0 ? 1 : 0.55)
            effects.append {
                fixed {
                    box(CGFloat(fx.exclaim.x), CGFloat(fx.exclaim.y), 1.2, 2.1, red)
                    box(CGFloat(fx.exclaim.x), CGFloat(fx.exclaim.y) + 2.5, 1.2, 0.8, red)
                }
            }
        case .done:      // happy jump, tail wagging, ^ ^ eyes, sparkles
            dy = jump[f % jump.count]
            if dy < -0.4 { legLift = [0.3, -0.2, -0.2, 0.3] }
            if f == 12 { legH = legH.map { $0 * 0.6 } }   // landing: knees bend
            eye = .happy
            wag = f % 2 == 0 ? 1 : -1
            if (3...11).contains(f) {
                let big: CGFloat = f % 2 == 0 ? 1.1 : 0.6
                effects.append {
                    fixed {
                        let s = fx.sparkles
                        sparkle(s[0], big, gold); sparkle(s[1], 1.7 - big, .white)
                        sparkle(s[2], 1.7 - big, gold); sparkle(s[3], big * 0.8, .white)
                    }
                }
            }
        case .sleeping, .empty:   // lying down and breathing, eyes closed, floating z's
            dy = f < 12 ? 1.6 : 1.4
            legH = [0, 0, 0, 0]
            eye = .closed
            tailDown = true
            if pose == .sleeping {
                if let style = sp.accessories?.style { accessory = { nightcap(style) } }
                effects.append {
                    fixed {
                        for k in 0..<2 {
                            let t = (CGFloat(f) / 24 + CGFloat(k) * 0.5).truncatingRemainder(dividingBy: 1)
                            let size = 1.2 + t * 1.0, x = CGFloat(fx.z.x) + t * 2.0, y = CGFloat(fx.z.y) - t * 4.2
                            line([(x, y), (x + size, y), (x, y + size), (x + size, y + size)],
                                 NSColor(white: 0.9, alpha: 1 - t * 0.8), 0.45)
                        }
                    }
                }
            }
        case .error:     // shaking, X eyes, smoke above the head
            dx = f % 2 == 0 ? -0.5 : 0.5
            eye = .cross
            effects.append {
                fixed {
                    let sx = CGFloat(fx.smoke.x), sy = CGFloat(fx.smoke.y)
                    puff(sx + CGFloat(f % 2), sy, 1.6, 0.6)
                    puff(sx + 1.5, sy - 1.6 - CGFloat(f % 2) * 0.5, 2.1, 0.45)
                }
            }
        }

        // 1. Tail (behind the body).
        if let tail = sp.tail {
            switch tail.style {
            case .rope:
                if let tip = tailDown ? tail.tipSleep : wag > 0 ? tail.tipUp : wag < 0 ? tail.tipDown : tail.tipRest,
                   let ref = tail.color {
                    let c = color(ref)
                    stroke([pt(tail.base), pt(tip)], c, 0.55)
                    oval(CGFloat(tip.x) - 0.5, CGFloat(tip.y) - 0.5, 1.0, 1.0, c)
                }
            case .fluffy:
                if let tip0 = tail.tip, let swing = tail.swing, let control = tail.control,
                   let sleepTip = tail.sleepTip, let sleepControl = tail.sleepControl,
                   let outline = tail.outline, let fill = tail.fill {
                    let w = Double(wag)
                    let tip = tailDown ? sleepTip : Point(tip0.x + w * swing.x, tip0.y + abs(w) * swing.y)
                    let ctrl = tailDown ? sleepControl : control
                    curve(tail.base, ctrl, tip, color(outline), 1.9)
                    curve(tail.base, ctrl, tip, color(fill), 1.25)
                }
            }
        }

        // 2. Legs with paws.
        for (i, x) in sp.legs.x.prefix(4).enumerated() where legH[i] > 0 {
            let top = CGFloat(sp.legs.top) - legLift[i] * 0.5
            box(CGFloat(x), top, 2, legH[i], color(sp.legs.color))
            box(CGFloat(x), top + legH[i] - 0.5, 2, 0.5, color(sp.legs.pad))
        }

        // 3. Body: one path per color. Eye pixels take the first (base) color.
        let base = sp.order.first ?? ""
        var paths: [String: NSBezierPath] = [:]
        for (y, row) in sp.map.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                let key = ch == "E" ? base : String(ch)
                let path = paths[key] ?? NSBezierPath()
                path.appendRect(r(CGFloat(x), CGFloat(y), 1, 1))
                paths[key] = path
            }
        }
        for key in sp.order {
            guard let path = paths[key], let c = sp.palette[key] else { continue }
            color(c).setFill(); path.fill()
        }

        // 4. Accessory, then any keys that must sit in front of it (a horn through the cap).
        if let accessory {
            accessory()
            for key in sp.accessories?.onTop ?? [] {
                if let path = paths[key], let c = sp.palette[key] { color(c).setFill(); path.fill() }
            }
        }

        // 5. Eyes.
        for e in sp.eyeOrigins {
            let ex = CGFloat(e.x), ey = CGFloat(e.y)
            switch eye {
            case .open(let look):
                if let iris = sp.iris {
                    box(ex, ey, 2, 2, color(iris))
                    box(ex + 0.72 + look, ey + 0.15, 0.56, 1.7, ink)        // slit pupil
                    box(ex + 0.18, ey + 0.2, 0.55, 0.55, .white)            // glint
                } else {
                    box(ex, ey, 2, 2, ink)
                    box(ex + 0.25 + look, ey + 0.25, 0.7, 0.7, .white)
                    box(ex + 1.25 + look * 0.5, ey + 1.2, 0.4, 0.4, NSColor(white: 1, alpha: 0.8))
                }
            case .closed:
                line([(ex - 0.1, ey + 1.0), (ex + 1.0, ey + 1.5), (ex + 2.1, ey + 1.0)], ink, 0.5)
            case .happy:
                line([(ex - 0.1, ey + 1.6), (ex + 1.0, ey + 0.4), (ex + 2.1, ey + 1.6)], ink, 0.55)
            case .cross:
                line([(ex, ey), (ex + 2, ey + 2)], ink, 0.5)
                line([(ex + 2, ey), (ex, ey + 2)], ink, 0.5)
            }
        }

        // 6. Whiskers.
        if let w = sp.whiskers {
            let c = color(w.color)
            for segment in w.lines where segment.count == 2 { stroke([pt(segment[0]), pt(segment[1])], c, CGFloat(w.width)) }
        }

        // 7. Effects.
        effects.forEach { $0() }
    }
}

/// Cached `NSImage`s per (pet, pose, frame, height).
public final class PetImageCache {
    public static let shared = PetImageCache()
    private var cache: [String: NSImage] = [:]

    public init() {}

    public func image(_ sprite: PetSprite, pose: Pose, tick: Int, height: CGFloat) -> NSImage {
        let frame = PetRenderer.frameIndex(pose, tick: tick)
        let key = "\(sprite.id)|\(pose.rawValue)|\(frame)|\(height)"
        if let cached = cache[key] { return cached }
        let size = NSSize(width: (height * CGFloat(sprite.aspect)).rounded(), height: height)
        let image = NSImage(size: size, flipped: true) { rect in
            PetRenderer.draw(sprite, pose: pose, frame: frame, in: rect)
            return true
        }
        if cache.count > 2000 { cache.removeAll() }
        cache[key] = image
        return image
    }
}
