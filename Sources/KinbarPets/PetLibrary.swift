import Foundation

/// All bundled pets, loaded from `Resources/pets/*.json`.
public final class PetLibrary {
    public static let shared = PetLibrary()
    public static let defaultPetId = "rhino-side"

    public private(set) var pets: [PetSprite] = []
    /// Files that failed to load or validate, with the reason (logged, never fatal).
    public private(set) var errors: [String: String] = [:]

    public init(directory: URL? = PetLibrary.bundledDirectory) {
        guard let directory else { return }
        load(from: directory)
    }

    public func load(from directory: URL) {
        let files = ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }
        var loaded: [PetSprite] = []
        for file in files {
            do {
                let sprite = try JSONDecoder().decode(PetSprite.self, from: Data(contentsOf: file))
                let problems = PetValidator.problems(in: sprite)
                if problems.isEmpty, !loaded.contains(where: { $0.id == sprite.id }) {
                    loaded.append(sprite)
                } else {
                    errors[file.lastPathComponent] = problems.isEmpty ? "duplicate id \(sprite.id)" : problems.joined(separator: "; ")
                }
            } catch {
                errors[file.lastPathComponent] = "\(error)"
            }
        }
        pets = loaded.sorted { ($0.sortOrder ?? 1000, $0.id) < ($1.sortOrder ?? 1000, $1.id) }
    }

    public func pet(id: String) -> PetSprite? { pets.first { $0.id == id } }

    /// The requested pet, else the default, else the first one available.
    public func petOrDefault(id: String?) -> PetSprite? {
        id.flatMap(pet(id:)) ?? pet(id: Self.defaultPetId) ?? pets.first
    }

    /// `Resources/pets` inside the SwiftPM resource bundle, wherever it was installed.
    public static var bundledDirectory: URL? {
        PetResources.bundle?.url(forResource: "pets", withExtension: nil)
    }
}

enum PetResources {
    static let bundleName = "Kinbar_KinbarPets.bundle"

    /// Looks in Contents/Resources of the app first (where scripts/bundle.sh puts it), then next
    /// to the executable (`swift run`), then falls back to SwiftPM's accessor (tests).
    static let bundle: Bundle? = {
        let candidates = [Bundle.main.resourceURL, Bundle.main.bundleURL,
                          Bundle.main.executableURL?.deletingLastPathComponent()]
        for dir in candidates.compactMap({ $0 }) {
            if let b = Bundle(url: dir.appendingPathComponent(bundleName)) { return b }
        }
        for b in Bundle.allBundles + Bundle.allFrameworks {
            if let url = b.resourceURL?.appendingPathComponent(bundleName), let found = Bundle(url: url) { return found }
        }
        return Bundle.module
    }()
}
