import Foundation

/// Polls the state directories and keeps the current session list.
public final class SessionStore {
    public let hookReader: HookStateReader
    public let registryReader: RegistryReader
    public var merger: SessionMerger
    public let tracker = SessionTracker()
    public private(set) var sessions: [Session] = []
    /// True once the Kinbar hook has written any state (i.e. the plugin is working).
    public private(set) var hasHookData = false
    private let home: URL

    /// - Parameter stateDirectory: overrides `~/.claude/kinbar/` (used by tests and `KINBAR_STATE_DIR`).
    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                stateDirectory: URL? = nil,
                processes: ProcessInspecting = SystemProcessInspector()) {
        self.home = home
        hookReader = HookStateReader(directory: stateDirectory ?? Kinbar.stateDirectory(home: home))
        registryReader = RegistryReader(directory: Kinbar.registryDirectory(home: home))
        merger = SessionMerger(processes: processes)
    }

    @discardableResult
    public func refresh(now: Date = Date()) -> SessionChanges {
        let hooks = hookReader.read()
        hasHookData = !hooks.isEmpty
        sessions = merger.merge(hooks: hooks, registry: registryReader.read(), now: now)
        return tracker.update(sessions)
    }

    public func session(id: String) -> Session? { sessions.first { $0.id == id } }

    public func display(_ s: Session) -> DisplayState {
        DisplayState(status: s.status, unseenDone: tracker.isUnseenDone(s.id))
    }

    public var summary: SessionSummary {
        SessionSummary(states: sessions.map(display))
    }

    /// Whether the plugin is set up. Reads a small Claude Code file, so call it when needed
    /// (e.g. when the menu opens), not every frame.
    public func pluginSetupState() -> PluginSetupState {
        PluginSetup.state(hasHookData: hasHookData, pluginInstalled: hasHookData || PluginSetup.isInstalled(home: home))
    }

    public func markSeen(_ id: String) { tracker.markSeen(id) }
    public func markAllSeen() { tracker.markAllSeen() }
}
