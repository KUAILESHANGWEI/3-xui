#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_TOKEN:?set GITHUB_TOKEN with repository contents/release permissions}"

TARGET_OWNER="${TARGET_OWNER:-KUAILESHANGWEI}"
TARGET_REPO="${TARGET_REPO:-3-xui}"
UPSTREAM_OWNER="${UPSTREAM_OWNER:-MHSanaei}"
UPSTREAM_REPO="${UPSTREAM_REPO:-3x-ui}"
BRANCH="${BRANCH:-main}"

TARGET_SLUG="${TARGET_OWNER}/${TARGET_REPO}"
UPSTREAM_SLUG="${UPSTREAM_OWNER}/${UPSTREAM_REPO}"

git fetch "https://github.com/${UPSTREAM_SLUG}.git" "${BRANCH}"
git checkout "${BRANCH}"
git checkout FETCH_HEAD -- .

rm -rf .github/workflows release-assets

python3 - "$UPSTREAM_OWNER" "$UPSTREAM_REPO" "$TARGET_OWNER" "$TARGET_REPO" <<'PY'
from pathlib import Path
import sys

upstream_owner, upstream_repo, target_owner, target_repo = sys.argv[1:]
replacements = {
    f"{upstream_owner}/{upstream_repo}": f"{target_owner}/{target_repo}",
    f"{upstream_owner.lower()}/{upstream_repo}": f"{target_owner}/{target_repo}",
    f"github.com/{upstream_owner}/{upstream_repo}": f"github.com/{target_owner}/{target_repo}",
    f"github.com/{upstream_owner.lower()}/{upstream_repo}": f"github.com/{target_owner}/{target_repo}",
    f"raw.githubusercontent.com/{upstream_owner}/{upstream_repo}": f"raw.githubusercontent.com/{target_owner}/{target_repo}",
    f"raw.githubusercontent.com/{upstream_owner.lower()}/{upstream_repo}": f"raw.githubusercontent.com/{target_owner}/{target_repo}",
    f"api.github.com/repos/{upstream_owner}/{upstream_repo}": f"api.github.com/repos/{target_owner}/{target_repo}",
    f"api.github.com/repos/{upstream_owner.lower()}/{upstream_repo}": f"api.github.com/repos/{target_owner}/{target_repo}",
    f"cdn.jsdelivr.net/gh/{upstream_owner}/{upstream_repo}": f"cdn.jsdelivr.net/gh/{target_owner}/{target_repo}",
    f"cdn.jsdelivr.net/gh/{upstream_owner.lower()}/{upstream_repo}": f"cdn.jsdelivr.net/gh/{target_owner}/{target_repo}",
    f"fastly.jsdelivr.net/gh/{upstream_owner}/{upstream_repo}": f"fastly.jsdelivr.net/gh/{target_owner}/{target_repo}",
    f"fastly.jsdelivr.net/gh/{upstream_owner.lower()}/{upstream_repo}": f"fastly.jsdelivr.net/gh/{target_owner}/{target_repo}",
    f"gcore.jsdelivr.net/gh/{upstream_owner}/{upstream_repo}": f"gcore.jsdelivr.net/gh/{target_owner}/{target_repo}",
    f"gcore.jsdelivr.net/gh/{upstream_owner.lower()}/{upstream_repo}": f"gcore.jsdelivr.net/gh/{target_owner}/{target_repo}",
}

skip = {".git", "node_modules", "vendor", "dist", "build"}
for path in Path(".").rglob("*"):
    if not path.is_file() or any(part in skip for part in path.parts):
        continue
    try:
        old = path.read_text()
    except UnicodeDecodeError:
        continue
    new = old
    for source, target in replacements.items():
        new = new.replace(source, target)
    if new != old:
        path.write_text(new)
PY

git add .
if git diff --cached --quiet; then
  echo "No upstream source changes to commit."
else
  git commit -m "Update localized source from upstream"
  git push "https://x-access-token:${GITHUB_TOKEN}@github.com/${TARGET_SLUG}.git" "${BRANCH}"
fi

GITHUB_REPOSITORY="${TARGET_SLUG}" \
UPSTREAM_REPOSITORY="${UPSTREAM_SLUG}" \
python3 scripts/sync-upstream-release-assets.py

echo "Updated ${TARGET_SLUG} from ${UPSTREAM_SLUG}."
