# Paseo Lunar

An actively maintained soft fork of [Paseo](https://github.com/getpaseo/paseo),
tracking upstream releases, with an open plugin system you can hack on.

> **Unofficial.** Not affiliated with or endorsed by Paseo or its maintainer.
> Paseo is licensed under Apache-2.0; so is this fork. See [`LICENSE`](../LICENSE).
> Upstream's own README is at [`README.md`](../README.md).

## How this fork works

- The `lunar` branch is upstream's latest stable release tag plus a small
  stack of Lunar commits. Each commit subject starts with `lunar:`.
- When upstream ships a release, the stack is rebased onto the new tag:

  ```bash
  git fetch upstream --tags
  git rebase --onto <new-tag> <old-tag> lunar
  ```

  Release tags are not on upstream `main` (each has a release commit on a
  side branch), so `--onto` replays only the Lunar commits.

- Lunar code lives in new files where possible, and edits to upstream files are
  kept small and marked with a `Paseo Lunar:` comment.

## Differences from upstream

| Area             | Change                                                                                                                                                        |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Desktop identity | App is `Paseo Lunar` (`com.aaronhall.paseo-lunar`), so it installs and runs next to official Paseo with its own settings folder.                              |
| Updates          | The desktop auto-updater is disabled; upstream's update feed would replace this build with official Paseo.                                                    |
| macOS build      | Ad hoc signed, hardened runtime and notarization off (no Apple Developer ID needed). App icon uses the prebuilt `icon.icns`, so full Xcode 26 isn't required. |
| Bundled CLI      | `bin/paseo` finds the Electron helper by the app's executable name instead of hard-coding `Paseo Helper`.                                                     |
| CLI              | `paseo open` prefers `Paseo Lunar.app` when installed.                                                                                                        |

Planned: an open plugin system (plugins can replace UI components and reach
app state), with features like vertical tabs shipped as plugins.

## Building (macOS)

Uses the Node version from `.tool-versions` (22.x; e.g. via mise) and npm, like upstream.

```bash
npm ci
lunar/build-mac.sh          # full build; --pack re-packages only
```

The app lands in `packages/desktop/release/mac-arm64/Paseo Lunar.app`.
Installing it into `/Applications` is a manual step.

The version number is intentionally left equal to upstream's: the desktop app
restarts a daemon it manages when the app and daemon versions differ.
