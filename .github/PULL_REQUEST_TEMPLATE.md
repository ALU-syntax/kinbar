## What and why

<!-- What does this change, and why? Link the issue if there is one. -->

## How I tested it

<!-- e.g. swift test, scripts/test-hook.sh, Kinbar --list, a Touch Bar screenshot -->

## Checklist

- [ ] `swift build` and `swift test` pass
- [ ] New UI strings are in both `en.lproj` and `id.lproj`
- [ ] New pets pass `swift test --filter PetTests` and include the sprite sheet from `scripts/render-sprites.sh`
- [ ] The hook stays POSIX `sh`, silent and always exits 0 (if touched)
- [ ] CHANGELOG.md updated (for user-facing changes)
