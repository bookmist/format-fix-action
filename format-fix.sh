#!/bin/bash -x
set -euo pipefail

# Determine repository directory (target vs current)
REPO_DIR="${GITHUB_WORKSPACE:-$(pwd)}"
if [ -n "${TARGET_REPO:-}" ] && [ "${TARGET_REPO}" != "${GITHUB_REPOSITORY:-}" ]; then
  REPO_DIR="${GITHUB_WORKSPACE:-$(pwd)}/target"
fi

if [ -z "${TARGET_BRANCH:-}" ]; then
  echo "ERROR: TARGET_BRANCH must be set (e.g., via workflow input TARGET_BRANCH)"; exit 1
fi
TARGET_BRANCH="${TARGET_BRANCH}"
FILE_GLOBS="vita3k/**.cpp vita3k/**.h tools/**.cpp tools/**.h"
PATCH_PATH="${GITHUB_WORKSPACE:-.}/clang-format-changes.patch"

cd "$REPO_DIR"

# Make sure we have history
git fetch --all --tags || true

# Add vita3k remote and fetch master
git remote remove vita3k 2>/dev/null || true
git remote add vita3k https://github.com/Vita3K/Vita3K.git || true
git fetch vita3k master --depth=1 || git fetch vita3k master

# Ensure target branch exists locally
git fetch origin "$TARGET_BRANCH" || true
if git show-ref --verify --quiet "refs/heads/$TARGET_BRANCH"; then
  git checkout "$TARGET_BRANCH"
else
  if git ls-remote --exit-code --heads origin "$TARGET_BRANCH" >/dev/null 2>&1; then
    git checkout -b "$TARGET_BRANCH" "origin/$TARGET_BRANCH"
  else
    git checkout --orphan "$TARGET_BRANCH"
    git rm -rf . || true
  fi
fi

# Prepare globs
read -r -a GLOBS <<< "$FILE_GLOBS"

# Build and run diff command to find files differing from Vita3K/master
diff_cmd=(git diff --diff-filter=AM --name-only vita3k/master "$TARGET_BRANCH" --)
for g in "${GLOBS[@]}"; do diff_cmd+=("$g"); done

files=$("${diff_cmd[@]}" || true)

if [ -z "$files" ]; then
  echo "No files to format (no differences with Vita3K/master matching globs)."
  exit 0
fi

echo "Files to format:"
echo "$files"

# Run clang-format on each existing file
formatted_any=0
while IFS= read -r f; do
  if [ -f "$f" ]; then
    clang-format -i "$f"
    formatted_any=1
  else
    echo "Warning: file '$f' not found in target repo workspace, skipping."
  fi
done <<< "$files"

if [ "$formatted_any" -eq 0 ]; then
  echo "No files were formatted (existing files not found or clang-format made no changes)."
  exit 0
fi

# If there are changes, create patch and attempt commit/push
if ! git diff --exit-code >/dev/null; then
  echo "$files" | xargs -r git add --

  # create patch before commit
  git diff --no-prefix > "$PATCH_PATH" || true

  git config user.name "${COMMIT_NAME:-GitHub Actions}"
  git config user.email "${COMMIT_EMAIL:-actions@github.com}"

  git commit -m "Apply automated clang-format fixes" || true

  # Attempt push; on failure leave patch for artifact upload
  set +e
  if git push origin "HEAD:$TARGET_BRANCH"; then
    echo "Successfully pushed formatted changes to $TARGET_BRANCH in target repo."
    if [ -f "$PATCH_PATH" ]; then rm -f "$PATCH_PATH"; fi
    exit 0
  else
    echo "Push failed (permissions or branch protection). Patch saved to $PATCH_PATH for manual application."
    exit 0
  fi
else
  echo "clang-format produced no changes."
  exit 0
fi
