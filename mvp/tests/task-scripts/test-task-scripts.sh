#!/usr/bin/env bash
# Tests for scripts/tasks.py and scripts/task-worktree.sh, plus the
# merge-worktree.sh "-" (harness-owned worktree) mode they rely on.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TASKS="$ROOT/scripts/tasks.py"; WT="$ROOT/scripts/task-worktree.sh"; MERGE="$ROOT/scripts/merge-worktree.sh"
TMP="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$TMP"' EXIT
FAILURES=0
ok()  { if eval "$2" >/dev/null 2>&1; then echo "  [PASS] $1"; else echo "  [FAIL] $1"; FAILURES=$((FAILURES+1)); fi; }
bad() { if eval "$2" >/dev/null 2>&1; then echo "  [FAIL] $1"; FAILURES=$((FAILURES+1)); else echo "  [PASS] $1"; fi; }

REPO="$TMP/repo"; mkdir -p "$REPO"; cd "$REPO"
git init -q -b main; git config user.email t@example.com; git config user.name t
echo base > a.txt; git add .; git commit -qm base
git worktree add -q "$TMP/feature" -b feat; INT="$TMP/feature"; F="$INT/docs/mvp/tasks.jsonl"

echo '[{"goal":"api","success_criteria":"x"},{"goal":"page","success_criteria":"y","kind":"visual","dependencies":["T001"]},{"goal":"card","success_criteria":"z","kind":"visual"}]' \
  | python3 "$TASKS" add "$F" demo --commit >/dev/null
ok "add creates the file with sequential ids" '[ "$(wc -l < "$F" | tr -d " ")" = 3 ] && grep -q "\"id\": \"T003\"" "$F"'
ok "add --commit leaves the tree clean" '[ -z "$(git -C "$INT" status --porcelain)" ]'
ok "check passes" 'python3 "$TASKS" check "$F" demo'
ok "ready hides tasks with unmet dependencies" '[ "$(python3 "$TASKS" ready "$F" demo | wc -l | tr -d " ")" = 2 ]'
ok "ready --visual" 'python3 "$TASKS" ready "$F" demo --visual | grep -q T003 && ! python3 "$TASKS" ready "$F" demo --visual | grep -q T001'
ok "ready --no-visual" '[ "$(python3 "$TASKS" ready "$F" demo --no-visual | grep -c T001)" = 1 ] && ! python3 "$TASKS" ready "$F" demo --no-visual | grep -q T003'
python3 "$TASKS" set "$F" T001 closed --commit >/dev/null
ok "closing a dependency unblocks its dependent" 'python3 "$TASKS" ready "$F" demo --visual | grep -q T002'
ok "set changes one line only" '[ "$(git -C "$INT" show --numstat --format= HEAD | cut -f1,2 | tr "\t" " ")" = "1 1" ]'
bad "unknown feature fails" 'python3 "$TASKS" status "$F" nope'
bad "invalid status fails" 'python3 "$TASKS" set "$F" T001 done'
before="$(cksum "$F")"
bad "add rejects a missing dependency" 'echo "[{\"goal\":\"g\",\"success_criteria\":\"s\",\"dependencies\":[\"T099\"]}]" | python3 "$TASKS" add "$F" demo'
ok "a rejected add writes nothing" '[ "$before" = "$(cksum "$F")" ]'
printf '%s\n' '{"id":"T001","feature":"c","goal":"a","status":"open","dependencies":["T002"]}' '{"id":"T002","feature":"c","goal":"b","status":"open","dependencies":["T001"]}' > "$TMP/cycle.jsonl"
bad "check finds a cycle" 'python3 "$TASKS" check "$TMP/cycle.jsonl" c'
ok "--commit outside a repo is a no-op" 'python3 "$TASKS" set "$TMP/cycle.jsonl" T001 closed --commit'

OUT="$("$WT" "$INT" demo T002)"; P="$(sed -n 's/^WORKTREE_PATH: //p' <<<"$OUT")"; B="$(sed -n 's/^BRANCH_NAME: //p' <<<"$OUT")"
ok "worktree starts at the integration commit, not main" '[ "$(git -C "$P" rev-parse HEAD)" = "$(git -C "$INT" rev-parse HEAD)" ] && [ "$(git rev-parse HEAD)" != "$(git -C "$P" rev-parse HEAD)" ]'
ok "main checkout stays clean" '[ -z "$(git -C "$REPO" status --porcelain)" ]'
echo wip > "$P/wip.txt"
ok "a retry reuses the worktree and its work" '[ "$("$WT" "$INT" demo T002)" = "$OUT" ] && [ -f "$P/wip.txt" ]'
bad "unsafe names are refused" '"$WT" "$INT" "../x" T002'
git -C "$P" add . && git -C "$P" commit -qm work
ok "task branch merges into the feature and is cleaned up" '"$MERGE" "$P" "$B" "$INT" && [ -f "$INT/wip.txt" ] && [ ! -e "$P" ] && ! git show-ref --quiet "refs/heads/$B"'

git worktree add -q "$TMP/hosted" -b hosted feat; echo h > "$TMP/hosted/h.txt"; git -C "$TMP/hosted" add .; git -C "$TMP/hosted" commit -qm h
ok "merge with - keeps a harness-owned worktree and branch" '"$MERGE" - hosted "$INT" && [ -f "$INT/h.txt" ] && [ -d "$TMP/hosted" ] && git show-ref --quiet refs/heads/hosted'

[ "$FAILURES" -eq 0 ] && echo "All task-script tests passed" || { echo "$FAILURES failed"; exit 1; }
