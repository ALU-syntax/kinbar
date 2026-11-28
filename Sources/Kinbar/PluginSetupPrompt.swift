import AppKit
import KinbarCore

/// Explains why the Claude Code plugin is needed and, only if the user agrees, installs it with
/// the `claude` CLI. Otherwise the commands can be copied and pasted into Claude Code.
enum PluginSetupPrompt {
    private static let queue = DispatchQueue(label: "io.github.alu-syntax.kinbar.plugin-setup", qos: .userInitiated)
    private static var running = false

    static func show() {
        guard !running else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = Strings.setupTitle
        alert.informativeText = Strings.setupMessage + "\n\n" + PluginSetup.slashCommands
        alert.addButton(withTitle: Strings.setupInstall)
        alert.addButton(withTitle: Strings.setupCopy)
        alert.addButton(withTitle: Strings.cancel)
        switch alert.runModal() {
        case .alertFirstButtonReturn: install()
        case .alertSecondButtonReturn: copyCommands()
        default: break
        }
    }

    private static func copyCommands() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(PluginSetup.slashCommands, forType: .string)
    }

    private static func install() {
        guard let claude = PluginSetup.findClaude(isExecutable: FileManager.default.isExecutableFile(atPath:)) else {
            copyCommands()
            inform(Strings.setupNoCLITitle, Strings.setupNoCLIMessage)
            return
        }
        running = true
        let runner = ProcessCommandRunner(includeErrorOutput: true,
                                          environment: ["PATH": ProcessCommandRunner.toolPath()])
        queue.async {
            let result = PluginSetup.install(claude: claude, runner: runner)
            DispatchQueue.main.async {
                running = false
                if result.succeeded {
                    inform(Strings.setupDoneTitle, Strings.setupDoneMessage)
                } else {
                    copyCommands()
                    inform(Strings.setupFailedTitle, Strings.setupFailedMessage + "\n\n" + String(result.log.suffix(1500)))
                }
            }
        }
    }

    private static func inform(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
