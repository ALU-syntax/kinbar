# Kinbar

> Kinbar — pixel pets that keep an eye on your Claude Code sessions

Kinbar is a tiny macOS menu bar and Touch Bar companion that watches every running
Claude Code session in any terminal, so you always know which tab is working, which one
is waiting for your permission, and which one has just finished.

**Status:** early development.

## Build

```sh
swift build
swift test
scripts/bundle.sh          # builds build/Kinbar.app (universal arm64 + x86_64, ad-hoc signed)
```

## License

[MIT](LICENSE)
