#!/usr/bin/env bash
set -euo pipefail

# Publishes VICE as a clean single-commit repository owned solely by you.
# Usage: ./scripts/publish-github.sh [<owner>/vice] [--public|--private]

REPO_SLUG="${1:-}"
VISIBILITY="${2:---public}"

command -v git >/dev/null 2>&1 || { echo "git is required"; exit 1; }
command -v gh >/dev/null 2>&1 || { echo "GitHub CLI (gh) is required"; exit 1; }

gh auth status

if [[ -z "$REPO_SLUG" ]]; then
  GH_USER="$(gh api user --jq '.login')"
  REPO_SLUG="${GH_USER}/vice"
fi

if ! git config user.name >/dev/null 2>&1; then
  git config user.name "$(gh api user --jq '.login')"
fi
if ! git config user.email >/dev/null 2>&1; then
  GH_ID="$(gh api user --jq '.id')"
  GH_LOGIN="$(gh api user --jq '.login')"
  git config user.email "${GH_ID}+${GH_LOGIN}@users.noreply.github.com"
fi

git checkout --orphan vice-clean
git add -A
git commit -m "Initial release of VICE (based on larp)"
git branch -M vice-clean main

if gh repo view "$REPO_SLUG" >/dev/null 2>&1; then
  git remote remove origin 2>/dev/null || true
  git remote add origin "https://github.com/${REPO_SLUG}.git"
  git push --force -u origin main
else
  git remote remove origin 2>/dev/null || true
  gh repo create "$REPO_SLUG" "$VISIBILITY" --source=. --remote=origin --push
fi

echo "Published clean VICE repository to https://github.com/${REPO_SLUG} — check Actions for automated Windows builds."
