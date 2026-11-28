import AppKit
import KinbarCore

L10n.install()
let environment = ProcessInfo.processInfo.environment
// KINBAR_HOME replaces the home folder (both ~/.claude/kinbar and ~/.claude/sessions), for demos;
// KINBAR_STATE_DIR replaces only the hook state directory.
let store = SessionStore(
    home: environment["KINBAR_HOME"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default.homeDirectoryForCurrentUser,
    stateDirectory: environment["KINBAR_STATE_DIR"].map { URL(fileURLWithPath: $0) })

// `Kinbar --list` prints the sessions as the menu shows them, then exits (handy for debugging).
if CommandLine.arguments.contains("--list") {
    store.refresh()
    if store.sessions.isEmpty { print(Strings.noSessions) }
    for s in store.sessions { print(MenuBarController.title(for: s, state: store.display(s))) }
    exit(0)
}

// `Kinbar --pets` lists the pets that loaded (and any file that failed validation).
if CommandLine.arguments.contains("--pets") {
    for pet in Avatar.library.pets { print("\(pet.id)\t\(pet.name)") }
    for (file, error) in Avatar.library.errors { print("error: \(file): \(error)") }
    exit(0)
}

// `Kinbar --focus /dev/ttys004` focuses that terminal tab, prints which terminal handled it
// (or "miss"), then exits.
if let i = CommandLine.arguments.firstIndex(of: "--focus"), i + 1 < CommandLine.arguments.count {
    let tty = CommandLine.arguments[i + 1]
    store.refresh()
    let pid = store.sessions.first(where: { $0.tty == tty })?.pid
    TerminalFocus.focus(tty: tty, pid: pid) { focuser in
        print(focuser.map { "ok (\($0))" } ?? "miss")
        exit(0)
    }
    RunLoop.main.run()
}

// `Kinbar --post open|close` opens or closes the Touch Bar session list of a running Kinbar.
if let i = CommandLine.arguments.firstIndex(of: "--post"), i + 1 < CommandLine.arguments.count {
    let name = CommandLine.arguments[i + 1] == "close" ? Kinbar.closeNotification : Kinbar.openNotification
    DistributedNotificationCenter.default().postNotificationName(.init(name), object: nil, userInfo: nil,
                                                                 deliverImmediately: true)
    exit(0)
}

let app = NSApplication.shared

// `Kinbar --dump-menu` builds the real status menu once and prints its items.
if CommandLine.arguments.contains("--dump-menu") {
    store.refresh()
    let controller = MenuBarController(store: store, focus: { _ in })
    let menu = NSMenu()
    controller.menuNeedsUpdate(menu)
    for item in menu.items { print(item.isSeparatorItem ? "---" : item.title + (item.submenu.map { " ▸ " + $0.items.map(\.title).joined(separator: " | ") } ?? "")) }
    exit(0)
}

let delegate = AppDelegate(store: store)
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
