# Homebrew cask

Kinbar is distributed through its own tap, [`ALU-syntax/homebrew-tap`](https://github.com/ALU-syntax/homebrew-tap):

```sh
brew install --cask alu-syntax/tap/kinbar
```

Each GitHub release attaches a ready-made `kinbar.rb` (rendered from `kinbar.rb.template` by
`scripts/render-cask.sh` with the release version and the zip's SHA-256). To publish a release
to the tap, copy it to `Casks/kinbar.rb` in the tap repository and commit.

Until Kinbar is signed with a Developer ID and notarized, the app is ad-hoc signed. Homebrew is
phasing out unsigned casks, so the release workflow signs and notarizes automatically once these
repository secrets exist:

| Secret | Purpose |
|---|---|
| `MACOS_CERTIFICATE` | Base64-encoded Developer ID Application `.p12` |
| `MACOS_CERTIFICATE_PASSWORD` | Password of the `.p12` |
| `MACOS_SIGN_IDENTITY` | e.g. `Developer ID Application: Ardian Iqbal (TEAMID)` |
| `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` | Notarization (app-specific password) |

Submitting to the official `homebrew/cask` repository needs a notable project (≥ 225 stars for
self-submission) and a notarized app.
