#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

FORK_URL="${LIBGME_FORK_URL:-git@github.com:AlexWoodblock/game-music-emu.git}"
LICENSE_DIR="$REPO_ROOT/ThirdParty/libgme/licenses"
VENDORED_DIR="$REPO_ROOT/Packages/MusicPlayer/Sources/CLibgme/gme"

if [[ ! -d "$VENDORED_DIR" ]]; then
    echo "Missing vendored libgme directory: $VENDORED_DIR" >&2
    exit 1
fi

if [[ ! -f "$LICENSE_DIR/license.txt" || ! -f "$LICENSE_DIR/license.gpl2.txt" ]]; then
    echo "Missing libgme license files in: $LICENSE_DIR" >&2
    exit 1
fi

if [[ -n "${LIBGME_FORK_BRANCH:-}" ]]; then
    FORK_BRANCH="$LIBGME_FORK_BRANCH"
else
    FORK_BRANCH="$(git ls-remote --symref "$FORK_URL" HEAD | awk '/^ref:/ { sub("refs/heads/", "", $2); print $2; exit }')"
    FORK_BRANCH="${FORK_BRANCH:-main}"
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

# Publish only the libgme source used by the app and its license notices.
find "$WORK_DIR" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +

mkdir -p "$WORK_DIR/gme"
rsync -a --exclude='.DS_Store' "$VENDORED_DIR/" "$WORK_DIR/gme/"
cp "$LICENSE_DIR/license.txt" "$WORK_DIR/license.txt"
cp "$LICENSE_DIR/license.gpl2.txt" "$WORK_DIR/license.gpl2.txt"

cat > "$WORK_DIR/README.md" <<'EOF'
# game-music-emu fork

This repository contains the libgme source used by the Materiii app.

The `gme/` directory is synced from `Packages/MusicPlayer/Sources/CLibgme/gme` in the app repository by `Scripts/upload-libgme.sh`.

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
