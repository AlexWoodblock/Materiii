#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

FORK_URL="${LIBGME_FORK_URL:-git@github.com:AlexWoodblock/game-music-emu-fork.git}"
FORK_BRANCH="${LIBGME_FORK_BRANCH:-main}"

UPSTREAM_DIR="$REPO_ROOT/ThirdParty/libgme/source"
VENDORED_DIR="$REPO_ROOT/Packages/MusicPlayer/Sources/CLibgme/gme"

if [[ ! -d "$UPSTREAM_DIR" ]]; then
    echo "Missing upstream libgme directory: $UPSTREAM_DIR" >&2
    exit 1
fi

if [[ ! -d "$VENDORED_DIR" ]]; then
    echo "Missing vendored libgme directory: $VENDORED_DIR" >&2
    exit 1
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/libgme-fork.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

git clone --quiet "$FORK_URL" "$WORK_DIR"
cd "$WORK_DIR"

if git show-ref --verify --quiet "refs/remotes/origin/$FORK_BRANCH"; then
    git checkout --quiet -B "$FORK_BRANCH" "origin/$FORK_BRANCH"
else
    git checkout --quiet -B "$FORK_BRANCH"
fi

# Start from the upstream libgme source tree so build files and license notices
# stay available, then overlay the libgme sources vendored by the app.
rsync -a --delete \
    --exclude='.git' \
    --exclude='.DS_Store' \
    "$UPSTREAM_DIR/" "$WORK_DIR/"

rsync -a \
    --exclude='.DS_Store' \
    "$VENDORED_DIR/" "$WORK_DIR/gme/"

cat > "$WORK_DIR/README.md" <<'EOF'
# game-music-emu fork

This repository contains the libgme source used by the Materiii app.

The `gme/` directory is synced from `Packages/MusicPlayer/Sources/CLibgme/gme` in the app repository by `Scripts/upload-libgme.sh`. The remaining files come from the upstream libgme source tree.

libgme is licensed under the GNU Lesser General Public License, version 2.1 or later. See `license.txt`.
EOF

git add -A

if git diff --cached --quiet; then
    echo "No changes to publish."
    exit 0
fi

COMMIT_MESSAGE="${1:-Sync libgme source from Player}"
git commit --quiet -m "$COMMIT_MESSAGE"
git push --quiet origin "$FORK_BRANCH"

echo "Published libgme source to $FORK_URL ($FORK_BRANCH)."
