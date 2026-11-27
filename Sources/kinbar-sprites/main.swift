import AppKit
import KinbarCore
import KinbarPets

// Renders a sprite sheet PNG per pet: one row per pose, one column per animation frame.
//   swift run kinbar-sprites [output-dir] [--height 60] [--pets path/to/extra/pets]
// Default output: docs/assets/pets

var args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    let value = args[i + 1]
    args.removeSubrange(i...(i + 1))
    return value
}
let height = CGFloat(Double(option("--height") ?? "") ?? 60)
let library = PetLibrary()
if let extra = option("--pets") { library.load(from: URL(fileURLWithPath: extra)) }
let output = URL(fileURLWithPath: args.first ?? "docs/assets/pets", isDirectory: true)

for (file, error) in library.errors.sorted(by: { $0.key < $1.key }) {
    FileHandle.standardError.write("skipped \(file): \(error)\n".data(using: .utf8)!)
}
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for pet in library.pets {
    let png = SpriteSheet.png(for: pet, height: height)
    let url = output.appendingPathComponent("\(pet.id).png")
    try png.write(to: url)
    print("wrote \(url.path)")
}
