#!/bin/bash
# Regression tests for scripts/merge-worktree.sh
#
# The bug these exist for: the script used to run git in the caller's cwd. An
# agent invoking it sits in the directory the session launched from — usually
# the main repo on the default branch — so task branches merged into the wrong
# branch while the feature branch never received the work.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/merge-worktree.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

check() { # check <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        echo "  [PASS] $1"
        PASS=$((PASS + 1))
    else
        echo "  [FAIL] $1 (expected '$2', got '$3')"
        FAIL=$((FAIL + 1))
    fi
}

# Builds: main repo on `main`, a feature worktree, and one executor worktree
# branched off the feature branch. Echoes the case directory.
setup_case() {
    local name="$1"
    local dir="$TMP/$name"
    mkdir -p "$dir/repo"
    git -C "$dir/repo" init -q -b main
    git -C "$dir/repo" config user.email test@example.com
    git -C "$dir/repo" config user.name test
    echo base > "$dir/repo/base.txt"
    git -C "$dir/repo" add -A
    git -C "$dir/repo" commit -qm base
    git -C "$dir/repo" worktree add -q "$dir/feature" -b feature main
    git -C "$dir/feature" worktree add -q "$dir/exec" -b task/T001 feature
    echo "$dir"
}

echo "Test 1: merge lands on the feature branch when invoked from the main repo"
DIR="$(setup_case case1)"
echo work > "$DIR/exec/task.txt"
git -C "$DIR/exec" add -A
git -C "$DIR/exec" commit -qm "T001"
( cd "$DIR/repo" && bash "$SCRIPT" "$DIR/exec" task/T001 "$DIR/feature" >/dev/null 2>&1 )
check "exit 0" "0" "$?"
check "feature branch has the task file" "1" "$(git -C "$DIR/feature" ls-files task.txt | wc -l | tr -d ' ')"
check "main branch untouched" "0" "$(git -C "$DIR/repo" ls-files task.txt | wc -l | tr -d ' ')"
check "executor branch deleted" "0" "$(git -C "$DIR/feature" branch --list task/T001 | wc -l | tr -d ' ')"

echo "Test 2: integration_path is required"
DIR="$(setup_case case2)"
bash "$SCRIPT" "$DIR/exec" task/T001 >/dev/null 2>&1
check "exit 1 when omitted" "1" "$?"

echo "Test 3: conflicts report exit 2 and name the files"
DIR="$(setup_case case3)"
echo theirs > "$DIR/exec/base.txt"
git -C "$DIR/exec" add -A
git -C "$DIR/exec" commit -qm "T001 conflicting"
echo ours > "$DIR/feature/base.txt"
git -C "$DIR/feature" add -A
git -C "$DIR/feature" commit -qm "local change"
ERR="$(bash "$SCRIPT" "$DIR/exec" task/T001 "$DIR/feature" 2>&1 >/dev/null)"
check "exit 2" "2" "$?"
check "conflict file reported" "1" "$(echo "$ERR" | grep -c 'CONFLICT:base.txt')"
git -C "$DIR/feature" merge --abort 2>/dev/null

echo "Test 4: refuses a dirty integration worktree"
DIR="$(setup_case case4)"
echo work > "$DIR/exec/task.txt"
git -C "$DIR/exec" add -A
git -C "$DIR/exec" commit -qm "T001"
echo uncommitted >> "$DIR/feature/base.txt"
bash "$SCRIPT" "$DIR/exec" task/T001 "$DIR/feature" >/dev/null 2>&1
check "exit 1 on dirty tree" "1" "$?"

echo "Test 5: rejects a non-git integration path"
DIR="$(setup_case case5)"
mkdir -p "$TMP/not-a-repo"
bash "$SCRIPT" "$DIR/exec" task/T001 "$TMP/not-a-repo" >/dev/null 2>&1
check "exit 1 on non-git path" "1" "$?"

echo ""
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
