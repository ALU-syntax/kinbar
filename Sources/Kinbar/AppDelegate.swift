import AppKit
import KinbarCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: SessionStore
    private var menuBar: MenuBarController!
    private var touchBar: TouchBarController!
    private var tick = 0
    private var timers: [Timer] = []

    init(store: SessionStore) {
        self.store = store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBarController(store: store, focus: { [weak self] id in self?.focusSession(id) })
        touchBar = TouchBarController(store: store, focus: { [weak self] id in self?.focusSession(id) })
        menuBar.avatarChanged = { [weak self] in
            guard let self else { return }
            self.touchBar.avatarChanged()
            self.menuBar.render(tick: self.tick)
        }
        poll()
        schedule(every: 1.0) { [weak self] in self?.poll() }
        schedule(every: 0.08) { [weak self] in self?.animate() }
        schedule(every: 10) { [weak self] in self?.touchBar.reassertPresence() }

        // Open/close the session list from outside, for tests and global hotkeys:
        //   Kinbar --post open    /    Kinbar --post close
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: .init(Kinbar.openNotification), object: nil, queue: .main) { [weak self] _ in
            self?.touchBar.openModal()
        }
        center.addObserver(forName: .init(Kinbar.closeNotification), object: nil, queue: .main) { [weak self] _ in
            self?.touchBar.closeModal()
        }
    }

    private func animate() {
        tick &+= 1
        touchBar.render(tick: tick)
    }

    /// Timers run in `.common` mode so they keep firing while a menu is open.
    private func schedule(every interval: TimeInterval, _ body: @escaping () -> Void) {
        let t = Timer(timeInterval: interval, repeats: true) { _ in body() }
        RunLoop.main.add(t, forMode: .common)
        timers.append(t)
    }

    private func poll() {
        let changes = store.refresh()
        if !changes.finished.isEmpty { touchBar.flash(needsInput: false) }
        if !changes.needsInput.isEmpty { touchBar.flash(needsInput: true) }
        touchBar.rebuildCardsIfNeeded()
        touchBar.render(tick: tick)
        menuBar.render(tick: tick)
    }

    /// Brings the session's terminal tab to the front and clears its "done" badge.
    func focusSession(_ id: String) {
        guard let s = store.session(id: id) else { return }
        store.markSeen(id)
        if let tty = s.tty { TerminalFocus.focus(tty: tty, pid: s.pid) }
        menuBar.render(tick: tick)
        touchBar.render(tick: tick)
    }
}
