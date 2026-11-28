# Contributing to Kinbar

Thanks for helping! Kinbar is small on purpose: plain Swift Package, no third-party dependencies,
and a POSIX `sh` hook. Please keep it that way unless a dependency is really needed.

## Getting started

```sh
git clone https://github.com/ALU-syntax/kinbar
cd kinbar
swift build && swift test    # also runs the hook script tests
swift run Kinbar             # runs the app from the command line
```

Useful while developing:

- `swift run Kinbar --list` prints the sessions Kinbar sees; `--dump-menu` prints the menu.
- `KINBAR_STATE_DIR=/tmp/fake swift run Kinbar` reads hook state from another folder, so you can
  hand-write session files without touching `~/.claude`. `KINBAR_HOME` swaps the whole home folder.
- `swift run Kinbar --post open` opens the Touch Bar list of a running Kinbar (no touching needed);
  `screencapture -x -b touchbar.png` captures the Touch Bar. The Touch Bar goes dark when the
  keyboard is idle, so open the list first.
- To try your local hook in Claude Code: `/plugin marketplace add /path/to/kinbar`, then
  `/plugin install kinbar@kinbar`.

## Project layout

| Path | What |
|---|---|
| `Sources/KinbarCore` | Session model, hook/registry readers, status merge, terminal focusing. Pure Foundation, fully tested. |
| `Sources/KinbarPets` | Pixel pet engine: sprite format, validator, renderer. Pets live in `Resources/pets/*.json`. |
| `Sources/Kinbar` | The app: menu bar, Touch Bar (private API wrapper), localization. |
| `Sources/kinbar-sprites` | Renders sprite sheets (`scripts/render-sprites.sh`). |
| `hooks/`, `.claude-plugin/` | The Claude Code plugin (hook script and manifests). |
| `scripts/` | Bundling, hook tests, release packaging. |

## Pull requests

- One topic per PR, with tests for logic changes (`swift test` must pass; CI runs it on macOS).
- Code, comments, UI and docs in English. Add new UI strings to **both**
  `Sources/Kinbar/Resources/en.lproj` and `id.lproj` (a test checks that the tables match).
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/)
  (`feat(avatar): …`, `fix(hook): …`, `docs: …`).
- The hook must stay POSIX `sh`, silent, fast (`scripts/test-hook.sh` checks < 150 ms) and must
  always exit 0.

## Add a pet

Pets are data. You can add one without writing Swift.

1. Copy `Sources/KinbarPets/Resources/pets/rhino-side.json` to `<your-pet-id>.json`. The file
   name must equal the `id` (kebab-case).
2. Draw the `map`: one string per row, all rows the same width (about 20 px wide, 11–12 rows).
   - `.` is transparent.
   - `E` marks an eye: each eye is a full **2×2** block of `E`.
   - Any other letter is a key in `palette`.
3. Fill in the rest:

   | Field | Meaning |
   |---|---|
   | `name`, `localizedNames` | Menu name, plus translations (`{"id": "…"}`) |
   | `sortOrder` | Position in the Avatar menu |
   | `palette` | `"K": [r, g, b]` or `[r, g, b, alpha]`, sRGB 0…1 |
   | `order` | Drawing order of palette keys; the first one also fills under the eyes |
   | `canvas` | `width`, `height` of the grid and where the map sits in it (`offsetX`, `offsetY`). Leave room above for `!`, `z` and the happy jump (≈ 3 px), and to the right for the floating `z`. |
   | `legs` | Four legs, 2 px wide: `x` positions, `top`, `length`, `color`, `pad` (paw) — colors are a palette key or an `[r, g, b]` |
   | `effects` | Anchors in map coordinates: `exclaim` (red `!`), `dots` (working `…`), `z`, `smoke`, optional `dust` (side views), four `sparkles` |
   | `tail` (optional) | `rope` (line + tuft: `color`, `tipUp`, `tipDown`, `tipRest`, `tipSleep`) or `fluffy` (`outline`, `fill`, `tip`, `swing`, `control`, `sleepTip`, `sleepControl`) |
   | `iris` (optional) | Colored eyes with a slit pupil instead of round black ones |
   | `whiskers` (optional) | `color`, `width`, `lines: [[[x1, y1], [x2, y2]], …]` |
   | `accessories` (optional) | `{"style": "side" | "front", "onTop": ["H"]}` — headphones while working, nightcap while sleeping. `onTop` keys are redrawn over the accessory (a horn through the cap). |

4. Check it:

   ```sh
   swift test --filter PetTests      # validates every bundled pet and renders every frame
   scripts/render-sprites.sh         # writes docs/assets/pets/<id>.png
   ```

   The validator explains problems in plain words ("map row 3 uses "Z", which is not in the
   palette", "effects.z needs room to float right", …). The render test fails if an effect touches
   the top or side edge, because it would be clipped on the Touch Bar button.
5. Open a PR with the JSON and the sprite sheet PNG. Original designs only, please: no
   copyrighted characters or mascots.

You can also preview pets that are not bundled yet:
`swift run kinbar-sprites /tmp/out --pets path/to/your/pets`.

## Add a terminal

Focusing lives in `Sources/KinbarCore/Focus/`. Implement `TerminalFocuser` (see `WezTermFocuser`
for a CLI-based example), add it to `TerminalFocusChain.standard`, and test the CLI output parsing
and the chain with `FakeRunner` / `FakeEnvironment` in `Tests/KinbarCoreTests/FocusTests.swift`.

## Add a translation

Copy `Sources/Kinbar/Resources/en.lproj` to `<language>.lproj`, translate the values (keep the
`%@` placeholders and keep activity labels short — cards show about 30 characters), add the
language to `CFBundleLocalizations` in `scripts/bundle.sh`, and add `localizedNames` to the pets.
