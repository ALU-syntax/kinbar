import Foundation

/// Core builds a few user-visible strings (activity labels). The app plugs its string table in
/// here; without it (tests, CLI) the English text is used.
public enum KinbarLocalization {
    public static var lookup: (_ key: String, _ english: String) -> String = { _, english in english }
}

/// Localized string for `key`, falling back to `english`.
func L(_ key: String, _ english: String) -> String { KinbarLocalization.lookup(key, english) }

/// Localized format string for `key` filled with `argument`.
func L(_ key: String, _ english: String, _ argument: String) -> String {
    String(format: KinbarLocalization.lookup(key, english), argument)
}
