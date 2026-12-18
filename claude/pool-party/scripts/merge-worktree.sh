#!/bin/bash
# merge-worktree.sh
# Merges a completed task-executor worktree branch into the current branch.
#
# Usage: merge-worktree.sh <worktree_path> <branch_name>
#
# Exit codes:
#   0  - merge succeeded
#   1  - usage error or unexpected failure
#   2  - merge conflict (conflicted files listed on stderr as CONFLICT:<file>,<file>)

WORKTREE_PATH="$1"
BRANCH_NAME="$2"

if [ -z "$WORKTREE_PATH" ] || [ -z "$BRANCH_NAME" ]; then
    echo "Usage: merge-worktree.sh <worktree_path> <branch_name>" >&2
    exit 1
fi

if ! git rev-parse --verify "$BRANCH_NAME" > /dev/null 2>&1; then
    echo "Error: Branch '$BRANCH_NAME' not found." >&2
    exit 1
fi

# Attempt the merge
git merge --no-ff "$BRANCH_NAME" -m "Merge Pool Party task branch $BRANCH_NAME" > /dev/null 2>&1
MERGE_EXIT=$?

if [ $MERGE_EXIT -eq 0 ]; then
    # Clean up the worktree and branch
    git worktree remove --force "$WORKTREE_PATH" 2>/dev/null || true
    git branch -d "$BRANCH_NAME" 2>/dev/null || true
    exit 0
fi

# Check if this is a conflict situation
CONFLICTED=$(git diff --name-only --diff-filter=U 2>/dev/null)
if [ -n "$CONFLICTED" ]; then
    # Report conflicted files on stderr for the orchestrator to read
    CONFLICT_LIST=$(echo "$CONFLICTED" | tr '\n' ',' | sed 's/,$//')
    echo "CONFLICT:$CONFLICT_LIST" >&2
    exit 2
fi

# Some other merge failure
echo "Merge failed (exit $MERGE_EXIT). Branch: $BRANCH_NAME" >&2
exit 1
