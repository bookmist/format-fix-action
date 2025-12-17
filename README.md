# format-fix-action

This action runs `clang-format` on changed C/C++ files and pushes automatic formatting fixes.

## Inputs
- `compare_repo_url` (optional): Full git URL to fetch the compare branch from.
- `compare_remote` (default: `origin`): Remote name to fetch the compare branch from.
- `compare_branch` (default: `upstream_master`): Branch name to compare against.
- `push_remote` (default: `origin`): Remote name to push formatting commits to.
- `push_branch` (optional): Branch name to push to (overrides `GITHUB_HEAD_REF`/current branch).

## Example workflow
```yaml
name: Format Fix

on:
  pull_request:

jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Run format-fix-action
        uses: ./
        with:
          compare_branch: upstream_master
          # compare_repo_url: https://github.com/bookmist/Vita3K.git  # optional (default)
          push_branch: format/fixes
```

If you prefer to call the script directly, set the matching environment variables:
```yaml
- name: Run format-fix script
  run: bash format-fix.sh
  env:
    COMPARE_REPO_URL: https://github.com/bookmist/Vita3K.git
    COMPARE_BRANCH: upstream_master
    PUSH_REMOTE: origin
    PUSH_BRANCH: format/fixes
```

## Notes
- If `COMPARE_REPO_URL` is set, the action adds a temporary remote, fetches from it, and removes it after pushing fixes.
- Defaults are set to compare `https://github.com/bookmist/Vita3K.git` and branch `upstream_master` for this action.
