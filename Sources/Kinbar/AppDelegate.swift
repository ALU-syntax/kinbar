import AppKit
import KinbarCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: SessionStore
    private var menuBar: MenuBarController!
    private var timers: [Timer] = []

    init(store: SessionStore) {
        self.store = store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBarController(store: store, focus: { [weak self] id in self?.focusSession(id) })
        poll()
        schedule(every: 1.0) { [weak self] in self?.poll() }
    }

    /// Timers run in `.common` mode so they keep firing while a menu is open.
    private func schedule(every interval: TimeInterval, _ body: @escaping () -> Void) {
        let t = Timer(timeInterval: interval, repeats: true) { _ in body() }
        RunLoop.main.add(t, forMode: .common)
        timers.append(t)
    }

    private func poll() {
        store.refresh()
        menuBar.render()
    }

    /// Brings the session's terminal tab to the front and clears its "done" badge.
    func focusSession(_ id: String) {
        guard let s = store.session(id: id) else { return }
        store.markSeen(id)
        if let tty = s.tty { TerminalFocus.focus(tty: tty) }
        menuBar.render()
    }
}
