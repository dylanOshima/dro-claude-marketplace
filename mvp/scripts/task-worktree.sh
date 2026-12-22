#!/bin/bash
# task-worktree.sh — create (or reuse) an isolated worktree for one mvp task.
#
# Usage: task-worktree.sh <integration_path> <feature> <task_id>
#
# The branch starts from the integration worktree's current commit, so a task
# always sees the work merged before it. Harness-provided isolation may branch
# from the session's checkout instead, and not every harness has it.
#
# Prints WORKTREE_PATH and BRANCH_NAME. A retry of the same task gets the same
# worktree back, with the previous attempt's work intact, and BEHIND says how
# many feature-branch commits it still has to merge in.
set -euo pipefail

if [ $# -ne 3 ]; then
    echo "Usage: task-worktree.sh <integration_path> <feature> <task_id>" >&2
    exit 1
fi
INTEGRATION="$1"; FEATURE="$2"; TASK="$3"

for value in "$FEATURE" "$TASK"; do
    case "$value" in
        ""|*[!A-Za-z0-9_-]*) echo "Error: '$value' may only contain letters, digits, - and _" >&2; exit 1 ;;
    esac
done
git -C "$INTEGRATION" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { echo "Error: '$INTEGRATION' is not a git work tree" >&2; exit 1; }

COMMON="$(cd "$INTEGRATION" && cd "$(git rev-parse --git-common-dir)" && pwd -P)"
ROOT="$(dirname "$COMMON")"
WORKTREE="$ROOT/.worktrees/$FEATURE-$TASK"
BRANCH="mvp-task/$FEATURE/$TASK"

# Keep .worktrees/ out of status without touching the project's .gitignore.
mkdir -p "$COMMON/info"
grep -qxF '/.worktrees/' "$COMMON/info/exclude" 2>/dev/null || echo '/.worktrees/' >> "$COMMON/info/exclude"

if [ ! -e "$WORKTREE" ]; then
    git -C "$INTEGRATION" worktree prune
    if git -C "$INTEGRATION" show-ref --verify --quiet "refs/heads/$BRANCH"; then
        git -C "$INTEGRATION" worktree add -q "$WORKTREE" "$BRANCH" >&2
    else
        git -C "$INTEGRATION" worktree add -q -b "$BRANCH" "$WORKTREE" HEAD >&2
    fi
elif [ "$(git -C "$WORKTREE" branch --show-current 2>/dev/null)" != "$BRANCH" ]; then
    echo "Error: $WORKTREE exists but is not on $BRANCH" >&2
    exit 1
fi

echo "WORKTREE_PATH: $WORKTREE"
echo "BRANCH_NAME: $BRANCH"
BEHIND="$(git -C "$WORKTREE" rev-list --count "HEAD..$(git -C "$INTEGRATION" rev-parse HEAD)")"
if [ "$BEHIND" -gt 0 ]; then
    echo "BEHIND: $BEHIND (merge $(git -C "$INTEGRATION" rev-parse HEAD) before continuing)"
fi
