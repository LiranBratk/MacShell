#!/usr/bin/env bash
# Update MacShell and keep my own changes: merge the newest upstream code into the "local" branch, then install that branch.
#
#   bash update-local.sh
#
# When upstream changed the same lines as I did, nothing is merged or installed and the files are listed.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
state="${XDG_DATA_HOME:-$HOME/.local/share}/macshell"

[ "$(git branch --show-current)" = local ] || { echo "Switch to the local branch first: git switch local" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "There are uncommitted changes. Commit them first." >&2; exit 1; }

git fetch origin main
if ! git merge --no-edit origin/main; then
    echo >&2
    echo "Upstream changed the same lines in:" >&2
    git diff --name-only --diff-filter=U | sed 's/^/  /' >&2
    git merge --abort
    echo "Nothing was changed or installed. Resolve it with: git merge origin/main" >&2
    exit 1
fi
for f in install.sh MacShell/macshell-update MacLock/*.sh; do bash -n "$f"; done

# the way macshell-update installs, but from this folder
bash install.sh --update --yes --no-deps --from-dir "$PWD" --resolved-id "$(git rev-parse HEAD)" --resolved-type commit
# from now on install.sh and macshell-update refuse to replace this build with the stock one
pwd > "$state/local-clone"
echo "To go back to the previous install: macshell-update rollback"
