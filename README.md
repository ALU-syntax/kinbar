# Kinbar

> Kinbar — pixel pets that keep an eye on your Claude Code sessions

[![CI](https://github.com/ALU-syntax/kinbar/actions/workflows/ci.yml/badge.svg)](https://github.com/ALU-syntax/kinbar/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Kinbar is a tiny macOS menu bar and Touch Bar companion for **Claude Code**. It watches every
running Claude Code session, in any terminal, so you never lose track of which tab is working,
which one is waiting for your permission and which one has just finished.

![Kinbar on the Touch Bar: a session waiting for permission, one that just finished, and one running tests](docs/assets/touchbar-demo.gif)

## Features

- **Always-visible Control Strip button** (Touch Bar Macs): an animated pixel pet plus coloured
  counts — working (coral), needs input (red `!N`) and finished-but-unseen (green `✓N`). The button
  blinks for a few seconds when a session finishes or starts waiting for you.
- **Session cards**: tap the button to see one card per session — name, how long it has been
  working, and what it is doing right now (`Edit OrderController.php`, `Run unit tests`,
  `Permission: Run feature tests`). Tap a card to jump to that terminal tab.
- **Menu bar** with the same pet and counts, a list of sessions (click to focus the tab) and an
  avatar picker. Kinbar is fully usable on Macs **without** a Touch Bar.
- **Three pets**, drawn and animated in code: a side-view rhino (default), a front-view rhino and
  a white blue-eyed cat. They wear headphones while working and a nightcap while asleep. Pets are
  plain JSON, so you can [add your own](CONTRIBUTING.md#add-a-pet).
- **Private by design**: Kinbar only reads small files under `~/.claude/`. No network access.
- English and Bahasa Indonesia.

| Working | Needs input | Done | Sleeping | Error |
|---|---|---|---|---|
| headphones, trotting, `…` | stamping, blinking `!` | happy jump, sparkles | nightcap, floating `z` | X eyes, smoke |

![Every pose of the side-view rhino](docs/assets/pets/rhino-side.png)

## Requirements

- macOS 11 Big Sur or later, Apple silicon or Intel (universal binary).
- Claude Code with plugin support.
- For the Touch Bar features: a MacBook Pro with a Touch Bar and the Control Strip visible
  (*System Settings → Keyboard → Touch Bar Settings → Show Control Strip*).

## Install

### 1. The app

```sh
brew install --cask alu-syntax/tap/kinbar
```

Or download `Kinbar-<version>.zip` from [Releases](https://github.com/ALU-syntax/kinbar/releases),
unzip it and move `Kinbar.app` to `/Applications`.

#### First launch: "Apple cannot check it for malicious software"

Kinbar is not notarized by Apple yet (that needs a paid Apple Developer ID, which is planned).
Because of that, the first time you open it macOS blocks it with:

> “Kinbar” can’t be opened because Apple cannot check it for malicious software.

The app is fine; macOS only needs your OK once per version. Use **one** of these:

1. **Finder:** open *Applications*, **right-click** (or Control-click) **Kinbar** → **Open**, then
   click **Open** again in the dialog.
2. **System Settings:** try to open Kinbar once, then go to *System Settings → Privacy & Security*,
   scroll down to *“Kinbar” was blocked…* and click **Open Anyway**.
3. **Terminal:** remove the download quarantine flag, then open it:

   ```sh
   xattr -dr com.apple.quarantine /Applications/Kinbar.app
   open /Applications/Kinbar.app
   ```

After that, Kinbar opens normally. Each new version is a new download, so until releases are
notarized you need to do this once more after updating (e.g. after `brew upgrade`). If you would rather check
what you run, every release lists the SHA-256 of its zip, and you can always
[build Kinbar from source](#build-from-source).

### 2. The Claude Code plugin

Kinbar learns what each session is doing from a small hook that ships as a Claude Code plugin.
In Claude Code:

```text
/plugin marketplace add ALU-syntax/kinbar
/plugin install kinbar@kinbar
```

(On recent Claude Code versions `/plugin install kinbar --marketplace ALU-syntax/kinbar` does both
in one step.) Running sessions start reporting after their next prompt.

> **Installed only the app (e.g. with Homebrew)?** Kinbar notices that the plugin is missing and
> shows **⚠️ Set Up the Claude Code Plugin…** at the top of its menu. It explains what the plugin is
> for and, only if you click **Install Plugin**, runs the two commands above with the `claude` CLI
> (or copies them for you to paste). Without the plugin Kinbar still lists your sessions, but only
> as busy or idle, without the live activity, permission prompts or errors.

The first time you jump to a tab, macOS asks whether Kinbar may control iTerm2 or Terminal; this
is what lets it select the right tab.

## How it works

```
Claude Code ──hook (every event)──▶ ~/.claude/kinbar/<session>.json ◀──polled every second── Kinbar
                                     ~/.claude/sessions/<pid>.json  (optional, Claude Code's own)
```

1. The **hook** (`hooks/kinbar-hook`, POSIX `sh`, no `jq`) runs on `UserPromptSubmit`, `PreToolUse`,
   `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `Notification`, `Stop`, `StopFailure`,
   `SessionStart` and `SessionEnd`. It writes the latest event of each session, the PID and TTY of
   the `claude` process and the start of the current turn — atomically, silently, in about 40 ms,
   and it always exits 0 so it can never block Claude.
2. The **app** merges that with Claude Code's own session registry when it exists (for nicer
   session names, and to notice when you press Esc), drops sessions whose process has exited, and
   maps events to a status: working, needs input, idle or error.
3. A session that goes from working to idle is **done** until you look at it (tap its card, click
   it in the menu, or press ✓).
4. **Jumping to a tab** matches the session's TTY against your terminal's tabs.

## Terminal support

Status monitoring works in **every** terminal, including the integrated terminals of VS Code and
Cursor. Jumping to the exact tab depends on the terminal:

| Terminal | Jump to tab | How |
|---|---|---|
| iTerm2 | ✅ | AppleScript, matched by TTY |
| Terminal.app | ✅ | AppleScript, matched by TTY |
| WezTerm | ✅ | `wezterm cli list` / `activate-pane` |
| kitty | ✅ | `kitty @ ls` / `focus-window` (needs `allow_remote_control`) |
| tmux | ✅ | selects the pane, then focuses the terminal showing the client |
| Anything else (VS Code, Cursor, Ghostty, Alacritty, …) | app only | activates the app that owns the session |

## Privacy

- Kinbar reads `~/.claude/kinbar/` (written by its hook) and, if present, `~/.claude/sessions/*.json`.
  It never reads `*.key` files, transcripts or project files.
- The hook stores the raw payload of the **latest** event per session (it can include a tool's
  input, such as a command or a file path) only in `~/.claude/kinbar/`, and deletes it on
  `SessionEnd`.
- No network access, analytics or telemetry. "Done" markers live in memory only.

## Limitations

- The Control Strip button uses **private Touch Bar APIs** (the same technique as Pock and MTMR).
  That rules out the Mac App Store, and a future macOS update could break it; the menu bar keeps
  working regardless.
- Touch Bar features need a Mac with a Touch Bar.
- The optional registry in `~/.claude/sessions/` is an undocumented Claude Code internal; Kinbar
  works without it.

## Build from source

```sh
swift build && swift test
scripts/test-hook.sh       # hook script tests (temporary HOME, never touches yours)
scripts/bundle.sh          # build/Kinbar.app — universal, ad-hoc signed
scripts/render-sprites.sh  # sprite sheets in docs/assets/pets/
```

Handy flags for debugging: `Kinbar --list`, `--dump-menu`, `--pets`, `--focus /dev/ttys004`,
`--post open|close` (opens/closes the Touch Bar list of a running Kinbar through the
`io.github.alu-syntax.kinbar.open` / `.close` distributed notifications — bind them to a hotkey if
you like). `KINBAR_STATE_DIR` and `KINBAR_HOME` point Kinbar at other state folders.

## Contributing

New pets, terminals and translations are very welcome — see [CONTRIBUTING.md](CONTRIBUTING.md)
and the [good first issues](docs/good-first-issues.md). Please follow the
[Code of Conduct](CODE_OF_CONDUCT.md) and report vulnerabilities as described in
[SECURITY.md](SECURITY.md).

Kinbar is an independent project and is not affiliated with Anthropic. "Claude" and "Claude Code"
are trademarks of Anthropic.

## License

[MIT](LICENSE) © 2026 Ardian Iqbal
