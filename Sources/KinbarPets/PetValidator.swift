import Foundation

/// Checks a sprite for mistakes a contributor is likely to make. Returns human-readable problems.
public enum PetValidator {
    public static func problems(in s: PetSprite) -> [String] {
        var out: [String] = []
        func check(_ ok: Bool, _ message: @autoclosure () -> String) { if !ok { out.append(message()) } }

        check(s.id.range(of: #"^[a-z0-9]+(-[a-z0-9]+)*$"#, options: .regularExpression) != nil,
              "id \"\(s.id)\" must be kebab-case (a-z, 0-9, -)")
        check(!s.name.trimmingCharacters(in: .whitespaces).isEmpty, "name is empty")

        // Map
        check(!s.map.isEmpty, "map is empty")
        let width = s.mapWidth
        for (y, row) in s.map.enumerated() {
            check(row.count == width, "map row \(y) has \(row.count) pixels, expected \(width)")
            for ch in row where ch != "." && ch != "E" {
                check(s.palette[String(ch)] != nil, "map row \(y) uses \"\(ch)\", which is not in the palette")
            }
        }
        for key in s.palette.keys {
            check(key.count == 1 && key != "." && key != "E", "palette key \"\(key)\" must be one letter other than . and E")
        }
        let used = Set(s.map.joined().map(String.init)).subtracting([".", "E"])
        for key in used { check(s.order.contains(key), "palette key \"\(key)\" is used in the map but missing from order") }
        for key in s.order { check(s.palette[key] != nil, "order lists \"\(key)\", which is not in the palette") }
        check(!s.order.isEmpty, "order is empty (the first key also fills the eye area)")

        // Eyes: complete 2×2 blocks only.
        let eyes = s.eyeOrigins
        check(!eyes.isEmpty, "map has no eyes (mark each eye with a 2×2 block of E)")
        let grid = s.map.map(Array.init)
        var eyeCells = 0
        for e in eyes {
            let x = Int(e.x), y = Int(e.y)
            func isEye(_ dx: Int, _ dy: Int) -> Bool {
                let yy = y + dy, xx = x + dx
                guard yy < grid.count, xx < grid[yy].count else { return false }
                return grid[yy][xx] == "E"
            }
            let complete = isEye(0, 0) && isEye(1, 0) && isEye(0, 1) && isEye(1, 1)
            check(complete, "eye at (\(x), \(y)) is not a full 2×2 block of E")
        }
        for row in grid { eyeCells += row.filter { $0 == "E" }.count }
        check(eyeCells == eyes.count * 4, "E pixels must form separate 2×2 blocks")

        // Canvas
        let c = s.canvas
        check(c.width > 0 && c.height > 0, "canvas size must be positive")
        check(c.offsetX >= 0 && c.offsetY >= 0, "canvas offsets must not be negative")
        check(c.offsetX + Double(width) <= c.width, "map does not fit the canvas width")
        check(c.offsetY + max(Double(s.map.count), s.legs.top + s.legs.length) <= c.height,
              "map and legs do not fit the canvas height")

        // Legs
        check(s.legs.x.count == 4, "legs.x needs exactly 4 positions")
        check(s.legs.length > 0, "legs.length must be positive")
        check(s.legs.color.resolve(in: s.palette) != nil, "legs.color refers to an unknown palette key")
        check(s.legs.pad.resolve(in: s.palette) != nil, "legs.pad refers to an unknown palette key")

        // Effects must stay inside the canvas (they get clipped at the button edge otherwise).
        let e = s.effects
        check(e.sparkles.count == 4, "effects.sparkles needs exactly 4 points")
        var anchors: [(String, Point)] = [("exclaim", e.exclaim), ("dots", e.dots), ("z", e.z), ("smoke", e.smoke)]
        if let dust = e.dust { anchors.append(("dust", dust)) }
        anchors += e.sparkles.enumerated().map { ("sparkles[\($0.offset)]", $0.element) }
        for (name, p) in anchors {
            let x = p.x + c.offsetX, y = p.y + c.offsetY
            check(x >= 0 && x <= c.width && y >= 0 && y <= c.height, "effects.\(name) is outside the canvas")
        }
        // The `!` is 3.3 px tall; the `…` dots and z need a little room too.
        check(e.exclaim.y + c.offsetY >= 0.5, "effects.exclaim is too close to the top edge")
        check(e.exclaim.x + c.offsetX + 1.2 <= c.width, "effects.exclaim is too close to the right edge")
        check(e.dots.x + c.offsetX + 5 <= c.width, "effects.dots needs room for three dots")
        check(e.z.x + c.offsetX + 4.5 <= c.width, "effects.z needs room to float right (4.5 px incl. stroke)")
        check(e.z.y + c.offsetY - 4.3 >= 0, "effects.z needs room to float up (4.3 px incl. stroke)")
        check(e.smoke.y + c.offsetY - 3.3 >= 0, "effects.smoke needs room above it (3.3 px)")
        for (i, q) in e.sparkles.enumerated() {
            let x = q.x + c.offsetX, y = q.y + c.offsetY
            check(x - 1.6 >= 0 && x + 1.6 <= c.width && y - 1.6 >= 0,
                  "effects.sparkles[\(i)] needs 1.6 px of room around it")
        }

        for key in s.accessories?.onTop ?? [] {
            check(s.palette[key] != nil, "accessories.onTop lists \"\(key)\", which is not in the palette")
        }
        if let t = s.tail {
            func known(_ ref: ColorRef?, _ name: String) {
                check(ref?.resolve(in: s.palette) != nil, "tail.\(name) is missing or refers to an unknown palette key")
            }
            switch t.style {
            case .rope:
                known(t.color, "color")
                check(t.tipUp != nil && t.tipDown != nil && t.tipRest != nil && t.tipSleep != nil,
                      "a rope tail needs tipUp, tipDown, tipRest and tipSleep")
            case .fluffy:
                known(t.outline, "outline")
                known(t.fill, "fill")
                check(t.tip != nil && t.swing != nil && t.control != nil && t.sleepTip != nil && t.sleepControl != nil,
                      "a fluffy tail needs tip, swing, control, sleepTip and sleepControl")
            }
        }
        if let w = s.whiskers {
            check(w.width > 0, "whiskers.width must be positive")
            check(w.lines.allSatisfy { $0.count == 2 }, "each whisker is [[x1, y1], [x2, y2]]")
        }
        return out
    }
}
