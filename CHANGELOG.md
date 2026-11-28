# Changelog

All notable changes to Kinbar are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Kinbar follows
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Menu bar app listing every running Claude Code session with live status, activity and duration;
  click a session to jump to its terminal tab.
- Touch Bar Control Strip button with an animated pixel pet and coloured counts, blinking when a
  session finishes or needs input, and a scrollable list of session cards with a progress outline.
- Claude Code plugin (`kinbar`) with a POSIX `sh` hook that records session state in
  `~/.claude/kinbar/`.
- Data-driven pixel pet engine with three pets (side-view rhino, front-view rhino, white cat),
  headphones while working and a nightcap while sleeping.
- Jump-to-tab support for iTerm2, Terminal.app, WezTerm, kitty and tmux, plus activating the app
  that owns the session in any other terminal.
- English and Bahasa Indonesia localization.
- In-app plugin setup: when the Claude Code plugin is missing, the menu offers to install it with
  the `claude` CLI (after asking) or to copy the commands; once installed it notes that running
  sessions report after their next prompt.
- CI, a release workflow (universal zip, checksum, optional signing and notarization) and a
  Homebrew cask template.
