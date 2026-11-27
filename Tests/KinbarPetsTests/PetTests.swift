import AppKit
import XCTest
import KinbarCore
@testable import KinbarPets

final class PetTests: XCTestCase {
    let library = PetLibrary()

    func testBundledPetsLoadWithoutErrors() {
        XCTAssertTrue(library.errors.isEmpty, "\(library.errors)")
        XCTAssertNotNil(library.pet(id: PetLibrary.defaultPetId))
        XCTAssertEqual(library.petOrDefault(id: "no-such-pet")?.id, PetLibrary.defaultPetId)
        XCTAssertEqual(library.petOrDefault(id: nil)?.id, PetLibrary.defaultPetId)
    }

    func testEveryBundledPetIsValid() throws {
        let dir = try XCTUnwrap(PetLibrary.bundledDirectory)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let sprite = try JSONDecoder().decode(PetSprite.self, from: Data(contentsOf: file))
            XCTAssertEqual(PetValidator.problems(in: sprite), [], file.lastPathComponent)
            XCTAssertEqual(file.deletingPathExtension().lastPathComponent, sprite.id, "file name must match the id")
        }
    }

    func testRhinoSideMatchesReference() throws {
        let rhino = try XCTUnwrap(library.pet(id: "rhino-side"))
        XCTAssertEqual(rhino.map.count, 11)
        XCTAssertEqual(rhino.mapWidth, 20)
        XCTAssertEqual(rhino.eyeOrigins, [Point(13, 5)])
        XCTAssertEqual(rhino.aspect, 27.5 / 17, accuracy: 0.0001)
        XCTAssertEqual(rhino.tail?.style, .rope)
        XCTAssertEqual(rhino.displayName(language: "id"), "Badak (samping)")
        XCTAssertEqual(rhino.displayName(language: "en"), "Rhino (side)")
    }

    func testAllThreePetsShipInMenuOrder() {
        XCTAssertEqual(library.pets.map(\.id), ["rhino-side", "rhino-front", "cat-white"])
    }

    func testCatFeatures() throws {
        let cat = try XCTUnwrap(library.pet(id: "cat-white"))
        XCTAssertEqual(cat.eyeOrigins.count, 2)
        XCTAssertEqual(cat.tail?.style, .fluffy)
        XCTAssertNotNil(cat.iris)
        XCTAssertEqual(cat.whiskers?.lines.count, 4)
        var plain = cat
        plain.iris = nil
        XCTAssertNotEqual(render(cat, .working, 0).tiffRepresentation, render(plain, .working, 0).tiffRepresentation)
        plain = cat
        plain.whiskers = nil
        XCTAssertNotEqual(render(cat, .waiting, 0).tiffRepresentation, render(plain, .waiting, 0).tiffRepresentation)
        plain = cat
        plain.tail = nil
        XCTAssertNotEqual(render(cat, .sleeping, 0).tiffRepresentation, render(plain, .sleeping, 0).tiffRepresentation)
    }

    func testFrontRhinoHornSitsOverTheCap() throws {
        let rhino = try XCTUnwrap(library.pet(id: "rhino-front"))
        XCTAssertEqual(rhino.accessories, .init(style: .front, onTop: ["H"]))
        XCTAssertNil(rhino.tail)
        XCTAssertNil(rhino.effects.dust)
    }

    func testValidatorChecksTailFieldsPerStyle() throws {
        var cat = try XCTUnwrap(library.pet(id: "cat-white"))
        cat.tail?.sleepTip = nil
        XCTAssertTrue(PetValidator.problems(in: cat).contains { $0.contains("fluffy tail") })
        cat.tail?.style = .rope
        XCTAssertTrue(PetValidator.problems(in: cat).contains { $0.contains("rope tail") })
    }

    // MARK: Validator

    func validSprite() throws -> PetSprite { try XCTUnwrap(library.pet(id: "rhino-side")) }

    func testValidatorCatchesUnknownPaletteKey() throws {
        var s = try validSprite()
        s.map[0] = "........ZZ........H."
        XCTAssertTrue(PetValidator.problems(in: s).contains { $0.contains("\"Z\"") })
    }

    func testValidatorCatchesRaggedRowsAndBrokenEyes() throws {
        var s = try validSprite()
        s.map[1] = "..."
        s.map[6] = ".BBBBBBFBBBBBEBBBBBD"
        let problems = PetValidator.problems(in: s)
        XCTAssertTrue(problems.contains { $0.contains("map row 1") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.contains("2×2") }, "\(problems)")
    }

    func testValidatorCatchesEffectsOutsideTheCanvas() throws {
        var s = try validSprite()
        s.effects.exclaim = Point(11.4, -6)
        s.effects.sparkles = [Point(0, 0)]
        let problems = PetValidator.problems(in: s)
        XCTAssertTrue(problems.contains { $0.contains("exclaim") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.contains("sparkles") }, "\(problems)")
    }

    func testValidatorCatchesBadIdLegsAndCanvas() throws {
        var s = try validSprite()
        s.id = "Rhino Side"
        s.legs.x = [1, 2]
        s.canvas.width = 10
        s.order.removeAll { $0 == "S" }
        let problems = PetValidator.problems(in: s)
        XCTAssertTrue(problems.contains { $0.contains("kebab-case") })
        XCTAssertTrue(problems.contains { $0.contains("legs.x") })
        XCTAssertTrue(problems.contains { $0.contains("canvas width") })
        XCTAssertTrue(problems.contains { $0.contains("missing from order") })
    }

    func testDecodingRejectsMalformedValues() {
        let bad = #"{"x": [1, 2, 3, 4, 5]}"#.data(using: .utf8)!
        struct Box: Decodable { var x: RGBA }
        XCTAssertThrowsError(try JSONDecoder().decode(Box.self, from: bad))
        struct PBox: Decodable { var x: Point }
        XCTAssertThrowsError(try JSONDecoder().decode(PBox.self, from: #"{"x": [1]}"#.data(using: .utf8)!))
    }

    func testLibraryReportsBrokenFiles() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pets-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "{ not json".write(to: dir.appendingPathComponent("broken.json"), atomically: true, encoding: .utf8)
        var invalid = try validSprite()
        invalid.id = "invalid-pet"
        invalid.legs.x = []
        try JSONEncoder().encode(invalid).write(to: dir.appendingPathComponent("invalid-pet.json"))
        let lib = PetLibrary(directory: dir)
        XCTAssertTrue(lib.pets.isEmpty)
        XCTAssertEqual(Set(lib.errors.keys), ["broken.json", "invalid-pet.json"])
    }

    // MARK: Rendering

    func testFrameIndices() {
        XCTAssertEqual(PetRenderer.frameIndex(.working, tick: 17), 0)
        XCTAssertEqual(PetRenderer.frameIndex(.waiting, tick: 9), 3)
        XCTAssertEqual(PetRenderer.frameIndex(.done, tick: 20), 2)
        XCTAssertEqual(PetRenderer.frameIndex(.sleeping, tick: 50), 1)
        XCTAssertEqual(PetRenderer.frameIndex(.error, tick: -5), 0)
        for pose in Pose.allCases {
            for tick in 0..<200 { XCTAssertLessThan(PetRenderer.frameIndex(pose, tick: tick), max(PetRenderer.frameCount(pose), 24)) }
        }
    }

    /// Renders a frame on a transparent bitmap.
    func render(_ s: PetSprite, _ pose: Pose, _ frame: Int, height: Int = 60) -> NSBitmapImageRep {
        let width = Int((CGFloat(height) * CGFloat(s.aspect)).rounded())
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
        ctx.cgContext.translateBy(x: 0, y: CGFloat(height))
        ctx.cgContext.scaleBy(x: 1, y: -1)
        PetRenderer.draw(s, pose: pose, frame: frame, in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    func alpha(_ rep: NSBitmapImageRep, _ x: Int, _ y: Int) -> CGFloat { rep.colorAt(x: x, y: y)?.alphaComponent ?? 0 }

    func testEveryFrameDrawsSomethingAndStaysInsideTheCanvas() throws {
        for pet in library.pets {
            for pose in Pose.allCases {
                for frame in 0..<PetRenderer.frameCount(pose) {
                    let rep = render(pet, pose, frame)
                    let w = rep.pixelsWide, h = rep.pixelsHigh
                    var opaque = 0
                    for y in 0..<h { for x in 0..<w where alpha(rep, x, y) > 0.1 { opaque += 1 } }
                    XCTAssertGreaterThan(opaque, w * h / 10, "\(pet.id) \(pose) \(frame) looks empty")
                    // Effects (`!`, `z`, sparkles, smoke, dust) must not touch the top or side edges,
                    // or they get clipped on the button. The bottom edge is the ground the feet stand on.
                    var edge = 0
                    for x in 0..<w where alpha(rep, x, 0) > 0.05 { edge += 1 }
                    for y in 0..<h { if alpha(rep, 0, y) > 0.05 { edge += 1 }; if alpha(rep, w - 1, y) > 0.05 { edge += 1 } }
                    XCTAssertEqual(edge, 0, "\(pet.id) \(pose) frame \(frame) touches the top or side edge")
                }
            }
        }
    }

    func testEmptyPoseIsGray() throws {
        let rhino = try validSprite()
        let rep = render(rhino, .empty, 0)
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.9 else { continue }
                XCTAssertEqual(c.redComponent, c.blueComponent, accuracy: 0.02, "empty pose must be grey at (\(x), \(y))")
            }
        }
    }

    func testPosesLookDifferent() throws {
        let rhino = try validSprite()
        let working = render(rhino, .working, 1).tiffRepresentation
        XCTAssertNotEqual(working, render(rhino, .sleeping, 0).tiffRepresentation)
        XCTAssertNotEqual(working, render(rhino, .working, 2).tiffRepresentation, "working is animated")
        XCTAssertNotEqual(render(rhino, .done, 6).tiffRepresentation, render(rhino, .done, 0).tiffRepresentation)
    }

    func testAccessoriesAppearOnlyInTheirPoses() throws {
        let rhino = try validSprite()
        var bare = rhino
        bare.accessories = nil
        XCTAssertNotEqual(render(rhino, .working, 0).tiffRepresentation, render(bare, .working, 0).tiffRepresentation,
                          "headphones while working")
        XCTAssertNotEqual(render(rhino, .sleeping, 0).tiffRepresentation, render(bare, .sleeping, 0).tiffRepresentation,
                          "nightcap while sleeping")
        XCTAssertEqual(render(rhino, .waiting, 0).tiffRepresentation, render(bare, .waiting, 0).tiffRepresentation)
        XCTAssertEqual(render(rhino, .empty, 0).tiffRepresentation, render(bare, .empty, 0).tiffRepresentation,
                       "no accessories without sessions")
    }

    func testFrontAccessoriesAndOnTopKeys() throws {
        var rhino = try validSprite()
        rhino.accessories = .init(style: .front, onTop: nil)
        let capped = render(rhino, .sleeping, 0).tiffRepresentation
        rhino.accessories = .init(style: .front, onTop: ["H"])
        XCTAssertNotEqual(capped, render(rhino, .sleeping, 0).tiffRepresentation, "horn is redrawn over the cap")
        rhino.accessories = .init(style: .front, onTop: ["Z"])
        XCTAssertTrue(PetValidator.problems(in: rhino).contains { $0.contains("accessories.onTop") })
    }

    func testImageCacheReusesImages() throws {
        let rhino = try validSprite()
        let cache = PetImageCache()
        let a = cache.image(rhino, pose: .working, tick: 0, height: 30)
        XCTAssertTrue(a === cache.image(rhino, pose: .working, tick: 1, height: 30), "ticks 0 and 1 share frame 0")
        XCTAssertFalse(a === cache.image(rhino, pose: .working, tick: 2, height: 30))
        XCTAssertEqual(a.size.height, 30)
        XCTAssertEqual(a.size.width, (30 * CGFloat(rhino.aspect)).rounded())
    }

    func testSpriteSheetRenders() throws {
        let data = SpriteSheet.png(for: try validSprite(), height: 30)
        XCTAssertGreaterThan(data.count, 1000)
        XCTAssertNotNil(NSImage(data: data))
    }
}
