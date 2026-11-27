import Foundation

/// A pixel pet, decoded from `Resources/pets/<id>.json`.
///
/// Coordinates are in sprite pixels. The pixel `map` is drawn at (`canvas.offsetX`, `canvas.offsetY`)
/// inside a `canvas.width × canvas.height` grid; the extra room holds effects (`!`, `z`, sparkles)
/// and jumps. Pixels are square. See `CONTRIBUTING.md` → "Add a pet" for the full format.
public struct PetSprite: Codable, Equatable {
    public var id: String
    /// English display name.
    public var name: String
    /// Optional translations of `name`, keyed by language code (e.g. `"id"`).
    public var localizedNames: [String: String]?
    /// Position in the avatar menu (lower first).
    public var sortOrder: Int?
    /// Rows of the pixel map: `.` is empty, `E` marks a 2×2 eye, any other letter is a palette key.
    public var map: [String]
    public var palette: [String: RGBA]
    /// Drawing order of palette keys (later keys are drawn on top).
    public var order: [String]
    public var canvas: Canvas
    public var legs: Legs
    public var effects: Effects
    public var tail: Tail?
    /// Iris color for big colored eyes with a slit pupil (cats). Without it eyes are round and black.
    public var iris: RGBA?
    public var whiskers: Whiskers?
    /// Headphones (working) and nightcap (sleeping), if the pet wears them.
    public var accessories: Accessories?

    /// Accessory geometry is built into the renderer for two head shapes.
    public struct Accessories: Codable, Equatable {
        public enum Style: String, Codable {
            /// Head seen from the side, facing right (e.g. the side-view rhino).
            case side
            /// Head seen from the front, about 20 px wide.
            case front
        }
        public var style: Style
        /// Palette keys redrawn in front of the accessory (e.g. a horn poking through the cap).
        public var onTop: [String]?
    }

    public struct Canvas: Codable, Equatable {
        public var width: Double
        public var height: Double
        public var offsetX: Double
        public var offsetY: Double
    }

    /// Four legs, two pixels wide, hanging from `top`.
    public struct Legs: Codable, Equatable {
        public var x: [Double]
        public var top: Double
        public var length: Double
        public var color: ColorRef
        /// Paw color (bottom half pixel of each leg).
        public var pad: ColorRef
    }

    /// Anchors for pose effects, in map coordinates.
    public struct Effects: Codable, Equatable {
        /// Left and top of the red `!` (waiting).
        public var exclaim: Point
        /// First of the `…` dots (working).
        public var dots: Point
        /// Where the `z`s start (sleeping).
        public var z: Point
        /// Smoke puffs above the head (error).
        public var smoke: Point
        /// Dust kicked up behind the pet (working; side views only).
        public var dust: Point?
        /// Exactly four sparkle positions (done).
        public var sparkles: [Point]
    }

    /// A tail drawn behind the body.
    ///
    /// - `rope`: a thin line with a tuft (`color`, `tipUp`, `tipDown`, `tipRest`, `tipSleep`).
    /// - `fluffy`: a thick curve with an outline (`outline`, `fill`, `tip`, `swing`, `control`,
    ///   `sleepTip`, `sleepControl`); the tip moves by `swing × wag`.
    public struct Tail: Codable, Equatable {
        public enum Style: String, Codable { case rope, fluffy }
        public var style: Style
        public var base: Point
        // rope
        public var color: ColorRef?
        public var tipUp: Point?
        public var tipDown: Point?
        public var tipRest: Point?
        public var tipSleep: Point?
        // fluffy
        public var outline: ColorRef?
        public var fill: ColorRef?
        public var tip: Point?
        public var swing: Point?
        public var control: Point?
        public var sleepTip: Point?
        public var sleepControl: Point?
    }

    /// Optional whiskers: straight lines `[[x1, y1], [x2, y2]]`.
    public struct Whiskers: Codable, Equatable {
        public var color: RGBA
        public var width: Double
        public var lines: [[Point]]
    }
}

/// `[x, y]` in sprite pixels.
public struct Point: Codable, Equatable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }

    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        x = try c.decode(Double.self)
        y = try c.decode(Double.self)
        guard c.isAtEnd else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "A point is [x, y]")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(x)
        try c.encode(y)
    }
}

/// sRGB color as `[r, g, b]` or `[r, g, b, a]`, components 0…1.
public struct RGBA: Codable, Equatable {
    public var r, g, b, a: Double
    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var values: [Double] = []
        while !c.isAtEnd { values.append(try c.decode(Double.self)) }
        guard values.count == 3 || values.count == 4 else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "A color is [r, g, b] or [r, g, b, a]")
        }
        self.init(values[0], values[1], values[2], values.count == 4 ? values[3] : 1)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(contentsOf: a == 1 ? [r, g, b] : [r, g, b, a])
    }
}

/// Either a palette key (`"D"`) or a literal color (`[0.47, 0.50, 0.57]`).
public enum ColorRef: Codable, Equatable {
    case key(String)
    case color(RGBA)

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let key = try? c.decode(String.self) { self = .key(key) } else { self = .color(try c.decode(RGBA.self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .key(let k): try c.encode(k)
        case .color(let rgba): try c.encode(rgba)
        }
    }

    public func resolve(in palette: [String: RGBA]) -> RGBA? {
        switch self {
        case .key(let k): return palette[k]
        case .color(let rgba): return rgba
        }
    }
}

extension PetSprite {
    public var aspect: Double { canvas.width / canvas.height }
    public var mapWidth: Int { map.map(\.count).max() ?? 0 }

    /// Top-left corner of every 2×2 eye block.
    public var eyeOrigins: [Point] {
        let grid = map.map(Array.init)
        var out: [Point] = []
        for (y, row) in grid.enumerated() {
            for (x, ch) in row.enumerated() where ch == "E" {
                let left = x > 0 && row[x - 1] == "E"
                let up = y > 0 && x < grid[y - 1].count && grid[y - 1][x] == "E"
                if !left && !up { out.append(Point(Double(x), Double(y))) }
            }
        }
        return out
    }

    public func displayName(language: String?) -> String {
        guard let language, let names = localizedNames else { return name }
        return names[language] ?? names[String(language.prefix(2))] ?? name
    }
}
