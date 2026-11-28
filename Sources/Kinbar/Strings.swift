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
    static var cancel: String { L10n.tr("common.cancel", "Cancel") }

    // Plugin setup
    static var setupMenuItem: String { L10n.tr("setup.menuItem", "⚠️ Set Up the Claude Code Plugin…") }
    static var setupWaiting: String { L10n.tr("setup.waiting", "Plugin installed — sessions report after their next prompt") }
    static var setupTitle: String { L10n.tr("setup.title", "Set up the Kinbar plugin for Claude Code") }
    static var setupMessage: String {
        L10n.tr("setup.message", "Kinbar learns what each session is doing (editing a file, running tests, waiting for permission) from a small Claude Code plugin. Without it, Kinbar only shows whether a session is busy or idle.\n\nKinbar can install it for you with the claude command line tool, or you can paste these commands into Claude Code:")
    }
    static var setupInstall: String { L10n.tr("setup.install", "Install Plugin") }
    static var setupCopy: String { L10n.tr("setup.copy", "Copy Commands") }
    static var setupDoneTitle: String { L10n.tr("setup.doneTitle", "Plugin installed") }
    static var setupDoneMessage: String {
        L10n.tr("setup.doneMessage", "Running Claude Code sessions start reporting after their next prompt. New sessions report right away.")
    }
    static var setupFailedTitle: String { L10n.tr("setup.failedTitle", "Could not install the plugin") }
    static var setupFailedMessage: String {
        L10n.tr("setup.failedMessage", "The commands were copied to the clipboard; paste them into Claude Code instead. Details:")
    }
    static var setupNoCLITitle: String { L10n.tr("setup.noCLITitle", "Claude Code command line tool not found") }
    static var setupNoCLIMessage: String {
        L10n.tr("setup.noCLIMessage", "The setup commands were copied to the clipboard. Paste them into Claude Code to install the plugin.")
    }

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
