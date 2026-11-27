import AppKit
import KinbarCore
import KinbarPets

/// The pixel pet drawn on cards, the Control Strip button and the menu bar.
enum Avatar {
    static let library = PetLibrary.shared

    static var sprite: PetSprite? { library.petOrDefault(id: nil) }

    /// Width / height of the current pet's canvas.
    static var aspect: CGFloat { CGFloat(sprite?.aspect ?? 1.5) }

    static func image(_ pose: Pose, tick: Int, height: CGFloat) -> NSImage {
        guard let sprite else { return NSImage(size: NSSize(width: height * aspect, height: height)) }
        return PetImageCache.shared.image(sprite, pose: pose, tick: tick, height: height)
    }
}
