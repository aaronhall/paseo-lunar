# Paseo Lunar: agent guide

This checkout is **Paseo Lunar**, a soft fork of [Paseo](https://github.com/getpaseo/paseo) that
tracks upstream stable releases and carries a small stack of extra commits. Upstream's
`CLAUDE.md` / `AGENTS.md` and `docs/` still apply to the code itself. Where they conflict with
this file (git workflow, builds, releases, daemon handling), this file wins.

The human is Aaron. The public overview of the fork is [`.github/README.md`](../.github/README.md).

## 1. Safety: do not kill the daemon you run on

You are most likely running as an agent hosted by the Paseo daemon on this machine
(`127.0.0.1:6767`, state in `~/.paseo`). Stopping or replacing it ends your own session and
every other running agent.

Never, unless Aaron explicitly asks in this conversation:

- run `paseo daemon stop`, `paseo daemon restart`, `paseo reload`, or kill the daemon's process;
- launch, quit, install, replace, or update `Paseo.app` or `Paseo Lunar.app` (don't copy builds
  into `/Applications`, and don't open the built app to "test" it);
- edit `~/.paseo/config.json` or anything else in `~/.paseo`, or bind port 6767.

Why launching an app is risky: a desktop app with **Manage built-in daemon** on stops and replaces
a desktop-started daemon whose version differs from its own (`shouldRestartForVersion` in
`packages/desktop/src/daemon/daemon-manager.ts`).

Allowed: read-only checks such as `paseo daemon status --json` and reading logs.

For dev work, use a separate dev daemon: `127.0.0.1:6768` with `<checkout>/.dev/paseo-home` in the
root checkout, or the ports Paseo allocates in a worktree. See `docs/development.md`.

## 2. Toolchain

- **Node 22.20.0** from `.tool-versions`, via mise shims. If `node -v` in this repo isn't 22 (for
  example, the daemon was started before mise was set up), prefix commands with
  `export PATH="$HOME/.local/share/mise/shims:$PATH"`.
- **npm, not pnpm.** Upstream uses npm workspaces and `package-lock.json`. Switching would make
  every rebase conflict and breaks electron-builder's packaging. Don't add pnpm files.
- Aaron's Mac has only the Xcode Command Line Tools (no full Xcode 26) and no Apple Developer ID.
  The fork setup commit handles both (prebuilt `.icns` icon, ad hoc signing).

## 3. Git layout

| Remote     | URL                                | Notes                                          |
| ---------- | ---------------------------------- | ---------------------------------------------- |
| `origin`   | `github.com/aaronhall/paseo-lunar` | Public, standalone (not a GitHub fork).        |
| `upstream` | `github.com/getpaseo/paseo`        | Push URL deliberately set to an invalid value. |

- Branch **`lunar`** (the default branch) is the latest upstream stable tag plus the Lunar commits.
  Find the current base with `git describe --tags --abbrev=0 lunar`.
- There is deliberately **no local `main`**. Upstream's `main` is unreleased work; read it as
  `upstream/main` if needed, but never base Lunar work on it or push it to `origin`.
- `rerere` is enabled (git remembers conflict resolutions across rebases).
- **GitHub Actions are disabled on `origin`.** Keep them off: upstream's workflows (CI, releases,
  deploys) would run against the fork.

## 4. Patch conventions

- Every Lunar commit subject starts with `lunar:`. One commit per feature.
- To change an existing Lunar commit: `git commit --fixup <sha>`, then
  `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash <base-tag>`, then
  `git push --force-with-lease origin lunar`.
- Put new code in new files where possible: `lunar/` for scripts and docs, and a `lunar/`
  folder inside a package for app code (for example `packages/app/src/lunar/`).
- Keep edits to upstream files small. Mark each one with a `Paseo Lunar:` comment.
  `git grep -n "Paseo Lunar:"` lists every touch point.
  `git diff $(git describe --tags --abbrev=0 lunar)..lunar --stat` shows the whole fork delta.
- Keep upstream tests green rather than editing them. For example, the updater is disabled with a
  gate that stays open under Vitest.
- **Don't change version numbers.** The desktop app restarts a daemon it manages when the app and
  daemon versions differ.
- Commits run upstream's lefthook pre-commit (format check, lint, full typecheck, ~30–50 s).
  Run `npm run format:files -- <files>` first (upstream: use npm scripts, not `npx` tools).
  Markdown is format-checked too.

## 5. Build and verify

```bash
npm ci                       # first time, or after package-lock.json changes
npm run build:server         # typecheck needs built workspace packages (dist/)
npm run typecheck            # or: npm run typecheck --workspace=@getpaseo/desktop
lunar/build-mac.sh           # full macOS build (~4 min)
lunar/build-mac.sh --pack    # re-package only (~20 s), reusing the last build output
```

- Output: `packages/desktop/release/mac-arm64/Paseo Lunar.app`. The script verifies the signature
  and that the bundled `paseo` CLI runs. Don't launch or install the app (see §1).
- Targeted tests only: `cd packages/<pkg> && npx vitest run <files> --bail=1`. Upstream forbids
  running full suites locally and sends full verification to CI, but **CI is off on this fork**
  (§3), so targeted tests plus typecheck and the build are the bar.
- `spctl --assess` reports "rejected" for ad hoc builds. That's expected; Gatekeeper only enforces
  it on downloaded (quarantined) apps.

## 6. Updating to a new upstream release

Track **stable release tags, not `main`**. Upstream lands ~50 commits a day, mostly in
`packages/app`. Each release tag sits on a short release branch (a release commit on top of `main`),
so a plain `git rebase <tag>` would try to replay the old release commit. Always use `--onto`.

```bash
git fetch upstream --tags
NEW=$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -1)
OLD=$(git describe --tags --abbrev=0 lunar)
git branch "lunar-$OLD" lunar                    # restore point
git rebase --onto "$NEW" "$OLD" lunar
```

1. Resolve conflicts by **intent**, not text. The intent of each change is in its commit message,
   the table in `.github/README.md`, and the `Paseo Lunar:` comments.
2. Verify: `npm ci`, `npm run build:server`, `npm run typecheck`, targeted tests for touched areas,
   and `lunar/build-mac.sh`.
3. Review: `git range-diff "$OLD..lunar-$OLD" "$NEW..lunar"` shows how each Lunar commit changed.
4. Report the range-diff and verification results to Aaron. **Push only after he approves**:
   `git push --force-with-lease origin lunar && git push origin "$NEW"`.

## 7. Development workflow

- Develop in **Paseo worktrees**. Upstream's `paseo.json` defines `daemon`, `app`, and `desktop`
  services with allocated ports and a per-worktree `.dev/paseo-home`, and dev Electron gets its own
  settings folder per worktree. Several worktrees can run their own dev Paseo at once.
- Avoid `npm run dev:desktop` in the root checkout. There it uses the default settings folder and
  single-instance lock, which can collide with an installed Paseo Lunar. Use a worktree, or set
  `PASEO_ELECTRON_USER_DATA_DIR`.
- For UI work, the browser dev app (`npm run dev:app`) reloads fastest. Check desktop-only details
  (title bar, window controls) in dev Electron before shipping.
- `PASEO_DEV_SEED_HOME=~/.paseo` copies real agent and project records into a dev home (resume is
  disabled). Copied agents still point at real provider sessions: never prompt them from dev.
- Plugins are installed per daemon, so install them into the dev daemon separately.

## 8. Runtime setup on Aaron's machine

Target setup: **one shared daemon** (`~/.paseo`, port 6767) that official Paseo, Paseo Lunar, and
dev UIs all connect to as clients, each with **Manage built-in daemon** turned off. The daemon is
started from the CLI (`paseo daemon start`), so it isn't "desktop-managed" and no app will stop or
replace it.

Facts from the desktop code (`packages/desktop/src/daemon/`):

- On quit, an app stops the daemon only if it started that daemon in the current session and
  **Keep running after quit** is off.
- Turning **Manage built-in daemon** off in an app doesn't stop a daemon that app didn't start.

Status (2026-12-01): the daemon is still started by official Paseo (desktop-managed, v0.18.2).
Aaron will move it to a CLI-started daemon himself. Update this line when that changes.

## 9. Decisions and their reasons

| Decision                                                               | Reason                                                                                                    |
| ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| Standalone public repo, not a GitHub fork                              | Not tied to getpaseo. Rebasing doesn't need fork features ("Sync fork" merges, which we avoid).           |
| Rebased commit stack on release tags                                   | Keeps the fork's delta obvious and reviewable (`range-diff`); `main` changes too fast.                    |
| App renamed (`productName`, `mac.executableName`, `APP_NAME`, `appId`) | Separate bundle, settings folder, and single-instance lock, so it runs next to official Paseo.            |
| `bin/paseo` derives the helper name                                    | electron-builder names helpers after the product, and upstream hard-coded `Paseo Helper`.                 |
| `after-pack.js` uses the real bundle name                              | Otherwise native-module pruning (~340 MB) silently skips.                                                 |
| Updater gated off except under Vitest                                  | Upstream's feed would replace Lunar with official Paseo; the gate keeps upstream's updater tests passing. |
| Ad hoc signing, hardened runtime and notarization off                  | No Developer ID. Ad hoc signing fails to launch with hardened runtime on.                                 |
| Fork overview in `.github/README.md`                                   | GitHub shows it on the repo page; upstream's `README.md` stays untouched (no conflicts).                  |
| "Unofficial" disclaimer                                                | Apache-2.0 doesn't grant use of the Paseo name.                                                           |

## 10. Roadmap

- **Open plugin system:** a deliberately chosen set of extension points (replace UI components,
  read and write app state, add routes) that Lunar keeps stable across rebases. Shipping features as
  plugins keeps the patch stack small. Read upstream's `docs/plugins.md` first.
- **Vertical tabs:** the first feature, built as a plugin on top of that system. The upstream tab
  strip is `packages/app/src/screens/workspace/workspace-desktop-tabs-row.tsx`, rendered from
  `workspace-screen.tsx`.
