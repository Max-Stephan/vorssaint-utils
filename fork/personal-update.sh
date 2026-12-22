#!/usr/bin/env bash
# Fork only (Max-Stephan/vorssaint-utils): rebuilds the personal Vorssaint
# build from the latest upstream main plus the fork's own feature branches,
# installs it as "Vorssaint (Developer)" and relaunches it.
#
#   fork/personal-update.sh            fetch, merge, build, install
#   fork/personal-update.sh --dry-run  fetch and merge only (no build/install)
#
# Branches come from fork/branches (read from origin/fork/tooling, so the
# list can change without touching this file). A branch whose upstream PR is
# merged is skipped: upstream main already carries it. On a merge conflict or
# a failed build nothing is installed, the running build stays, and a
# notification says what to fix. Runs weekly via the LaunchAgent
# de.kalkuel.vorssaint-fork-update (see fork/README.md).
#
# Everything runs inside main(): bash reads a script lazily, and this file is
# rewritten by the checkout below while it runs.

main() {
    set -euo pipefail
    # A clone of its own, outside ~/Desktop: macOS refuses background jobs
    # access to the Desktop, and the working checkout may move.
    local clone="${VORSSAINT_FORK_CLONE:-$HOME/.local/share/vorssaint-fork/build}"
    local log_dir="$HOME/Library/Logs/vorssaint-fork"
    local dry_run=0
    [[ "${1:-}" == "--dry-run" ]] && dry_run=1
    export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

    mkdir -p "$log_dir"
    exec > >(tee -a "$log_dir/update.log") 2>&1
    echo "=== $(date '+%Y-%m-%d %H:%M:%S') personal update"

    notify() {
        local message="$1"
        if command -v terminal-notifier >/dev/null; then
            terminal-notifier -title "Vorssaint Fork" -message "$message" -group vorssaint-fork >/dev/null 2>&1 || true
        else
            osascript -e "display notification \"$message\" with title \"Vorssaint Fork\"" >/dev/null 2>&1 || true
        fi
    }
    fail() { echo "✗ $1"; notify "$1 – Log: ~/Library/Logs/vorssaint-fork/update.log"; exit 1; }
    # Any other failing command also ends here, so a run never fails silently.
    trap 'fail "Abbruch in Zeile $LINENO"' ERR

    if [[ ! -e "$clone/.git" ]]; then
        mkdir -p "$(dirname "$clone")"
        git clone --quiet https://github.com/Max-Stephan/vorssaint-utils.git "$clone" || fail "Klonen fehlgeschlagen"
        git -C "$clone" remote add upstream https://github.com/vorssaint/vorssaint-utils.git
    fi
    cd "$clone"
    git fetch --quiet upstream || fail "Upstream-Fetch fehlgeschlagen"
    git fetch --quiet origin || fail "Origin-Fetch fehlgeschlagen"
    git merge --abort >/dev/null 2>&1 || true
    # The build clone belongs to this script: local edits there are
    # discarded rather than blocking the update.
    git checkout --quiet --force -B personal upstream/main
    git reset --quiet --hard upstream/main
    git clean -fdq -e build

    local branches
    branches="$(git show origin/fork/tooling:fork/branches)" || fail "fork/branches nicht lesbar"
    local merged=() skipped=()
    while read -r branch pr _; do
        [[ -z "$branch" || "$branch" == \#* ]] && continue
        if [[ -n "${pr:-}" && "$pr" != "-" ]]; then
            local state
            state="$(gh pr view "$pr" --repo vorssaint/vorssaint-utils --json state -q .state 2>/dev/null || echo UNKNOWN)"
            if [[ "$state" == "MERGED" ]]; then skipped+=("$branch (#$pr gemergt)"); continue; fi
        fi
        if ! git merge --quiet --no-edit --no-ff -m "fork: merge $branch" "origin/$branch"; then
            git merge --abort || true
            fail "Konflikt beim Mergen von $branch – Branch auf upstream/main rebasen"
        fi
        merged+=("$branch")
    done <<< "$branches"
    echo "merged: ${merged[*]:-–}"
    echo "skipped: ${skipped[*]:-–}"
    echo "upstream: $(git log --oneline -1 upstream/main)"

    if (( dry_run )); then echo "dry run: nothing built"; return 0; fi

    VORSSAINT_FORK_OPTIMIZE=1 ./build.sh --dev --install || fail "Build fehlgeschlagen"
    open -a "/Applications/Vorssaint (Developer).app" || true
    echo "✓ installed $(git rev-parse --short HEAD)"
    notify "Aktualisiert auf upstream $(git rev-parse --short upstream/main) + ${#merged[@]} eigene Branches"
}

main "$@"
