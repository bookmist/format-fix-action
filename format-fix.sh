#!/bin/bash -xe

# Optional inputs (environment variables):
#   COMPARE_REPO_URL - full git URL to fetch the compare branch from (optional)
#   COMPARE_REMOTE   - remote name to fetch the compare branch from (default: origin)
#   COMPARE_BRANCH   - branch name to compare against (default: master)
#   PUSH_REMOTE      - remote name to push formatting commits to (default: origin)
#   PUSH_BRANCH      - branch name to push to (overrides GITHUB_HEAD_REF/current branch)

# Determine compare remote/branch and fetch it
# Defaults set to upstream repo and branch per user request
COMPARE_REPO_URL="${COMPARE_REPO_URL:-https://github.com/bookmist/Vita3K.git}"
COMPARE_REMOTE="${COMPARE_REMOTE:-origin}"
COMPARE_BRANCH="${COMPARE_BRANCH:-upstream_master}"
PUSH_REMOTE="${PUSH_REMOTE:-origin}"

if [ -n "$COMPARE_REPO_URL" ]; then
  TEMP_REMOTE="format-target"
  if git remote | grep -q "^${TEMP_REMOTE}$"; then
    git remote remove "$TEMP_REMOTE"
  fi
  git remote add "$TEMP_REMOTE" "$COMPARE_REPO_URL"
  git fetch "$TEMP_REMOTE" "$COMPARE_BRANCH" --prune
  BASE="$TEMP_REMOTE/$COMPARE_BRANCH"
else
  git fetch "$COMPARE_REMOTE" "$COMPARE_BRANCH" --prune
  BASE="$COMPARE_REMOTE/$COMPARE_BRANCH"
fi

# Determine push branch for formatting commits
if [ -n "$PUSH_BRANCH" ]; then
  PUSH_BRANCH_FINAL="$PUSH_BRANCH"
elif [ -n "$GITHUB_HEAD_REF" ]; then
  PUSH_BRANCH_FINAL="$GITHUB_HEAD_REF"
else
  PUSH_BRANCH_FINAL="$(git rev-parse --abbrev-ref HEAD)"
fi

# Get changed files
files=$(git diff --diff-filter=AM --name-only "$BASE" -- 'vita3k/**.cpp' 'vita3k/**.h' 'tools/**.cpp' 'tools/**.h' || true)

if [ -z "$files" ]; then
  echo "No C/C++ files changed; nothing to format."
  exit 0
fi

# Apply clang-format
for f in $files; do
    if [ -f "$f" ]; then
        clang-format -i "$f"
    fi
done

# Commit if changes exist
if ! git diff --exit-code; then
    git config user.name "GitHub Actions"
    git config user.email "actions@github.com"
    echo "$files" | xargs git add --
    git commit -m "Apply automated clang-format fixes"
    git push "$PUSH_REMOTE" "$PUSH_BRANCH_FINAL"

    # Cleanup temporary remote if one was added
    if [ -n "$TEMP_REMOTE" ]; then
        git remote remove "$TEMP_REMOTE"
    fi
else
    echo "No formatting changes necessary."
fi
