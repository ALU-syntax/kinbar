import AppKit
import KinbarCore
import KinbarPets

/// The pixel pet drawn on cards, the Control Strip button and the menu bar.
enum Avatar {
    static let library = PetLibrary.shared
    private static let defaultsKey = "avatar"

    /// The chosen pet id, saved in UserDefaults (default: side-view rhino).
    static var currentId: String {
        get { library.petOrDefault(id: UserDefaults.standard.string(forKey: defaultsKey))?.id ?? PetLibrary.defaultPetId }
        set { UserDefaults.standard.set(newValue, forKey: defaultsKey) }
    }

    static var sprite: PetSprite? { library.petOrDefault(id: currentId) }

    /// Width / height of the current pet's canvas.
    static var aspect: CGFloat { CGFloat(sprite?.aspect ?? 1.5) }

    static func image(_ pose: Pose, tick: Int, height: CGFloat) -> NSImage {
        guard let sprite else { return NSImage(size: NSSize(width: height * aspect, height: height)) }
        return PetImageCache.shared.image(sprite, pose: pose, tick: tick, height: height)
    }

    /// Pet name in the user's preferred language when the pet provides one.
    static func displayName(_ pet: PetSprite) -> String {
        pet.displayName(language: Locale.preferredLanguages.first.map { String($0.prefix(2)) })
    }
}
