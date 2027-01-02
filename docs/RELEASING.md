# Publishing a Klaw release

Klaw 3.2.0 checks GitHub Releases and installs a newer build. Do not publish a release until the owner approves it.

## What the updater expects

- Repository: `benzz9769/klaw`
- Latest release endpoint: `https://api.github.com/repos/benzz9769/klaw/releases/latest`
- Tag: `vMAJOR.MINOR.PATCH`, for example `v3.2.0`. A tag without the `v` also works.
- The release must not be a draft or a prerelease. GitHub's "latest" endpoint ignores those.
- Asset name must be exactly `Klaw.app.zip`.
- The zip must contain `Klaw.app` at the top level (`ditto -c -k --keepParent Klaw.app Klaw.app.zip`).
- `Klaw.app/Contents/Info.plist` `CFBundleShortVersionString` must match the tag, for example `3.2.0`.
- The new version must be numerically greater than the installed `CFBundleShortVersionString`.

## How to publish after approval

```bash
bash scripts/package-release.sh
# then, only after approval:
# gh release create v3.2.0 dist/Klaw.app.zip --title "Klaw v3.2.0" --notes "..."
```

The GitHub Actions workflow builds the same zip as an artifact. It does not create a public release.

## Why 3.0.0 never updated itself

Klaw 3.0.0 has no updater. It never contacts GitHub, so publishing a newer release cannot change an installed 3.0.0 copy. Users need to install 3.1.0 once by hand. After that, **ตรวจหาอัปเดต** can download `Klaw.app.zip`, replace the app, and relaunch.

## Limits

- The app is ad-hoc signed, not notarized. The updater clears the quarantine flag on the replacement bundle. The first launch of a manually downloaded build can still need right-click → Open.
- The running app must live in a folder the user can write, such as `/Applications` for an admin user or `~/Applications`.
- If replacement fails, Klaw shows the error and can open the GitHub release page.
