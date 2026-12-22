# Personal fork build

> Fork only (`Max-Stephan/vorssaint-utils`). This folder lives on the
> `fork/tooling` branch and is never part of an upstream pull request.

**TL;DR:** The official Vorssaint is replaced by a personal build,
**Vorssaint (Developer)** (`com.vorssaint.utils.dev`). Every Monday at 08:30 a
LaunchAgent rebuilds it from the latest upstream `main` plus the fork's own
feature branches and reinstalls it. Upstream updates keep arriving; the fork's
features are on top until upstream merges them.

## How it works

| Piece | What it does |
|---|---|
| [`personal-update.sh`](personal-update.sh) | Fetches `upstream` and `origin`, rebuilds the local branch `personal` = `upstream/main` + every branch in [`branches`](branches), builds with `VORSSAINT_FORK_OPTIMIZE=1 ./build.sh --dev --install`, relaunches the app, sends a notification. |
| [`branches`](branches) | The fork branches to merge, each with its upstream PR number. A branch whose PR is merged upstream is skipped. Read from `origin/fork/tooling`, so push changes to it. |
| [`de.kalkuel.vorssaint-fork-update.plist`](de.kalkuel.vorssaint-fork-update.plist) | Weekly LaunchAgent, installed at `~/Library/LaunchAgents/`. |
| `build.sh` (`VORSSAINT_FORK_OPTIMIZE`) | Builds the Developer variant optimized (`-O`) instead of `-Onone`. |

- **Build clone:** `~/.local/share/vorssaint-fork/build`, a clone of its own.
  It must stay outside `~/Desktop`: macOS refuses background jobs access there,
  so a git worktree of a checkout on the Desktop fails in the LaunchAgent
  (Dec 14 and 21, 2026). The weekly build never touches the working checkout.
- **Signing:** the stable local identity *Vorssaint Utils Signing* (created by
  `Tools/setup-signing.sh`), so macOS permission grants survive rebuilds. No
  Apple Developer ID or notarization is needed for a build on this Mac.
- **No self-update:** the Developer variant never runs the in-app updater, so an
  official release cannot overwrite the personal build.
- **Settings:** the Developer variant has its own preferences
  (`com.vorssaint.utils.dev`). They were moved over once with
  `--export-settings` / `--import-settings`. The watched downloads folder is
  machine state and has to be chosen again after such a move.

## Run it by hand

```bash
~/.local/share/vorssaint-fork/build/fork/personal-update.sh
```

`--dry-run` fetches and merges without building. The log is
`~/Library/Logs/vorssaint-fork/update.log`.

## When it fails

- **Merge conflict:** a feature branch no longer applies on upstream `main`.
  Rebase it (`git rebase upstream/main` on the branch), push, run again.
- **Build failure:** check the log; usually upstream changed an API a feature
  branch uses. Fix on the feature branch.
- The previously installed build keeps running in both cases.

## Back to the official app

```bash
launchctl bootout gui/$(id -u)/de.kalkuel.vorssaint-fork-update
```

```bash
brew install --cask vorssaint
```

Then quit and delete `/Applications/Vorssaint (Developer).app`.
