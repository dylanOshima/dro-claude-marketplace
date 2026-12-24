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

# --- failure paths ---
echo base2 > "$INT/b.txt"; git -C "$INT" add .; git -C "$INT" commit -qm b2
OUT="$("$WT" "$INT" demo T003)"; P="$(sed -n 's/^WORKTREE_PATH: //p' <<<"$OUT")"; B="$(sed -n 's/^BRANCH_NAME: //p' <<<"$OUT")"
bad "merge refuses a branch with no new commits" '"$MERGE" "$P" "$B" "$INT"'
echo lost > "$P/lost.txt"
bad "merge refuses uncommitted executor work" '"$MERGE" "$P" "$B" "$INT"'
ok "and leaves that work in place" '[ -f "$P/lost.txt" ]'
echo more > "$INT/c.txt"; git -C "$INT" add .; git -C "$INT" commit -qm c
ok "a retried worktree reports how far behind it is" '"$WT" "$INT" demo T003 | grep -q "^BEHIND: 1 "'

HOOK="$(git -C "$INT" rev-parse --git-common-dir)/hooks/pre-commit"; mkdir -p "$(dirname "$HOOK")"
printf '#!/bin/sh\nexit 1\n' > "$HOOK"; chmod +x "$HOOK"
bad "a rejected commit fails" 'python3 "$TASKS" set "$F" T003 closed --commit'
ok "and leaves the file and tree unchanged" '[ -z "$(git -C "$INT" status --porcelain)" ] && python3 "$TASKS" show "$F" T003 | grep -q open'
rm "$HOOK"
python3 "$TASKS" set "$F" T003 blocked >/dev/null
ok "set --commit commits an earlier uncommitted write" 'python3 "$TASKS" set "$F" T003 blocked --commit && [ -z "$(git -C "$INT" status --porcelain)" ]'
echo "/notes/" >> "$(git -C "$INT" rev-parse --git-common-dir)/info/exclude"
ok "an ignored task file is written, not committed" 'echo "[{\"goal\":\"g\",\"success_criteria\":\"s\"}]" | python3 "$TASKS" add "$INT/notes/tasks.jsonl" x --commit'
bad "a slug the worktree script rejects is refused" 'echo "[{\"goal\":\"g\",\"success_criteria\":\"s\"}]" | python3 "$TASKS" add "$TMP/s.jsonl" v2.0/auth'
bad "null dependencies are refused" 'echo "[{\"goal\":\"g\",\"success_criteria\":\"s\",\"dependencies\":null}]" | python3 "$TASKS" add "$TMP/s.jsonl" x'
ok "U+2028 in a goal survives" 'printf "[{\"goal\":\"a\\u2028b\",\"success_criteria\":\"s\"}]" | python3 "$TASKS" add "$TMP/u.jsonl" x && python3 "$TASKS" check "$TMP/u.jsonl" x'
for _ in $(seq 12); do echo '[{"goal":"g","success_criteria":"s"}]' | python3 "$TASKS" add "$TMP/p.jsonl" x >/dev/null & done; wait
ok "parallel adds lose nothing" '[ "$(wc -l < "$TMP/p.jsonl" | tr -d " ")" = 12 ] && python3 "$TASKS" check "$TMP/p.jsonl" x'
mkdir -p "$INT/.mvp"; python3 "$TASKS" export "$F" demo > "$TMP/demo.md"
ok "export feeds the sequential skill's task-brief" '(cd "$INT" && "$ROOT/skills/subagent-driven-development/scripts/task-brief" "$TMP/demo.md" 2 && grep -q T002 .mvp/sdd/demo/task-2-brief.md)'
mkdir "$TMP/js"; echo '{"scripts":{"test":"echo 3 passed"}}' > "$TMP/js/package.json"
ok "ctx-test.sh -C tests the named directory" '(cd / && "$ROOT/scripts/ctx-test.sh" -C "$TMP/js" | grep -q "^PASS")'

[ "$FAILURES" -eq 0 ] && echo "All task-script tests passed" || { echo "$FAILURES failed"; exit 1; }
