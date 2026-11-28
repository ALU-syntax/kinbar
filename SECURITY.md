# Security Policy

## Supported versions

Only the latest release of Kinbar receives security fixes.

## Reporting a vulnerability

Please **do not** open a public issue. Report it privately through GitHub:
**Security → Report a vulnerability** on https://github.com/ALU-syntax/kinbar
(private vulnerability reporting). Include the Kinbar and macOS versions, steps to reproduce and
the impact you see. You should get a first answer within a week.

## What Kinbar touches

Useful context when assessing a report:

- The hook (`hooks/kinbar-hook`) runs inside every Claude Code session. It reads the event
  payload from stdin and writes only to `~/.claude/kinbar/`, rejecting session ids that contain
  `/` or start with `.`. It never runs anything from the payload.
- The app reads `~/.claude/kinbar/` and `~/.claude/sessions/*.json`, makes no network requests,
  and runs `osascript`, `wezterm`, `kitty` or `tmux` only to focus a terminal tab. TTYs are
  validated (`/dev/tty…`) before they are put into a script or command.
- The Touch Bar integration uses private macOS APIs, loaded at runtime.
