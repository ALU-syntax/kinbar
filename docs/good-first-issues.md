# Good first issues

Ideas that are well scoped for a first contribution. Open an issue (or comment on an existing one)
before starting, so two people do not build the same thing.

## New pets

Pets are JSON only — see [Add a pet](../CONTRIBUTING.md#add-a-pet).

- Capybara (side view)
- Penguin (front view)
- Red panda with a striped fluffy tail
- Orange tabby cat (reuse the white cat's shape with a new palette and stripes)
- Komodo dragon or orangutan (Indonesian wildlife, to sit next to the rhino)

## Terminal support

- Ghostty: focus the exact tab once it offers a scripting or IPC interface (today Kinbar activates
  the app only).
- Alacritty: focus the right window.
- Warp: investigate whether a tab can be selected by TTY.
- VS Code / Cursor: a small extension or URI handler to reveal the integrated terminal that owns a
  TTY.
- tmux inside iTerm2's tmux integration mode (`tmux -CC`).

## Translations

- Add a language: copy `Sources/Kinbar/Resources/en.lproj` (see
  [Add a translation](../CONTRIBUTING.md#add-a-translation)). Japanese, Spanish, German,
  Portuguese and Malay would be great starts.

## App

- A global hotkey that opens the Touch Bar list (the distributed notification already exists).
- "Launch at login" toggle in the menu (`SMAppService`).
- Optional macOS notification when a session needs input.
- An "About Kinbar" item showing the version.
