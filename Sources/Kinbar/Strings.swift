import Foundation
import KinbarCore

/// Localized UI strings (Resources/<lang>.lproj/Localizable.strings; English is the fallback).
enum L10n {
    /// `Contents/Resources` of the .app, or SwiftPM's resource bundle when run with `swift run`.
    /// (SwiftPM's generated `Bundle.module` is avoided: it looks next to the .app, not inside it.)
    private static let resources: Bundle = {
        if Bundle.main.path(forResource: "Localizable", ofType: "strings") != nil { return Bundle.main }
        let dev = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("Kinbar_Kinbar.bundle")
        return dev.flatMap(Bundle.init(url:)) ?? Bundle.main
    }()

    /// The language the UI is shown in (e.g. "en", "id"), chosen from the user's preferences.
    /// Picked explicitly: a secondary bundle would otherwise follow the main bundle's language.
    static let language: String = {
        let available = resources.localizations.filter { $0 != "Base" }
        return Bundle.preferredLocalizations(from: available, forPreferences: nil).first ?? "en"
    }()

    /// The `<language>.lproj` folder holding the string table.
    private static let table: Bundle = {
        resources.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? resources
    }()

    static func tr(_ key: String, _ english: String) -> String {
        table.localizedString(forKey: key, value: english, table: nil)
    }

    /// Routes Core's strings (activity labels) through the same table.
    static func install() {
        KinbarLocalization.lookup = { key, english in tr(key, english) }
    }
}

enum Strings {
    static var appTagline: String { L10n.tr("app.tagline", "Kinbar — pixel pets that keep an eye on your Claude Code sessions") }
    static var noSessions: String { L10n.tr("menu.noSessions", "No active Claude Code sessions") }
    static var quit: String { L10n.tr("menu.quit", "Quit Kinbar") }
    static var avatar: String { L10n.tr("menu.avatar", "Avatar") }
    static var clearDone: String { L10n.tr("touchbar.clearDone", "Mark all as seen") }

    static func status(_ state: DisplayState) -> String {
        switch state {
        case .working: return L10n.tr("status.working", "Working…")
        case .waiting: return L10n.tr("status.waiting", "Needs input")
        case .error: return L10n.tr("status.error", "Error")
        case .done: return L10n.tr("status.done", "Done")
        case .idle: return L10n.tr("status.idle", "Idle")
        }
    }

    static func icon(_ state: DisplayState) -> String {
        switch state {
        case .working: return "⏳"
        case .waiting, .error: return "❗"
        case .done: return "✅"
        case .idle: return "💤"
        }
    }
}
