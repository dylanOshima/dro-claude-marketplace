#!/bin/bash
# Stress tests for scripts/ctx-*.sh — the compact-output helpers.
#
# These exist because the helpers trade completeness for brevity. A helper that
# is merely quiet is fine; one that is quiet AND wrong is worse than the command
# it replaced, because the agent trusts a confident summary. So the invariants
# under test are: counts match ground truth, caps announce themselves, exit
# codes are meaningful, and nothing crashes on hostile input.
#
# Runs under bash 3.2 (macOS system bash), where `"${arr[@]}"` on an empty array
# is an unbound-variable error under `set -u`.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPTS="$REPO_ROOT/scripts"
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

contains() { # contains <description> <needle> <haystack>
  case "$3" in
    *"$2"*)
      echo "  [PASS] $1"
      PASS=$((PASS + 1))
      ;;
    *)
      echo "  [FAIL] $1 (no '$2' in: $(printf '%s' "$3" | head -c 160))"
      FAIL=$((FAIL + 1))
      ;;
  esac
}

run() { # run <script> [args...] -> captures OUT and RC
  local script="$1"
  shift
  OUT="$(bash "$SCRIPTS/$script" "$@" 2>&1)"
  RC=$?
  return 0
}

echo "=== ctx-git.sh ==="

mkdir -p "$TMP/notrepo"
run ctx-git.sh --repo "$TMP/notrepo"
check "not a git repo exits 1" "1" "$RC"
contains "not a git repo explains why" "not a git repository" "$OUT"

run ctx-git.sh --repo "$TMP/does-not-exist"
check "missing --repo dir exits 1" "1" "$RC"

run ctx-git.sh --bogus-flag
check "unknown option exits 1" "1" "$RC"

REPO="$TMP/repo"
mkdir -p "$REPO"
git -C "$REPO" init -q -b main
git -C "$REPO" config user.email t@t.t
git -C "$REPO" config user.name t

run ctx-git.sh --repo "$REPO"
check "empty repo (no commits) still exits 0" "0" "$RC"
contains "empty repo reports no commits" "no commits" "$OUT"

echo "one" >"$REPO/a.txt"
git -C "$REPO" add a.txt
git -C "$REPO" commit -qm "first commit"
run ctx-git.sh --repo "$REPO"
check "clean repo exits 0" "0" "$RC"
contains "clean repo shows branch" "main" "$OUT"
contains "clean repo reports no upstream" "no-upstream" "$OUT"
contains "clean repo counts are zero" "staged:0 unstaged:0 untracked:0" "$OUT"
check "output is exactly one line" "1" "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"

# one of each dirty state
echo "two" >>"$REPO/a.txt"          # unstaged
echo "new" >"$REPO/b.txt"
git -C "$REPO" add b.txt            # staged
echo "untracked" >"$REPO/c.txt"     # untracked
run ctx-git.sh --repo "$REPO"
contains "dirty counts are accurate" "staged:1 unstaged:1 untracked:1" "$OUT"

# a filename containing a space must not break counting
touch "$REPO/has space.txt"
run ctx-git.sh --repo "$REPO"
contains "filename with space counted, not split" "untracked:2" "$OUT"

run ctx-git.sh --repo "$REPO" --files
check "--files exits 0" "0" "$RC"
contains "--files lists a path" "b.txt" "$OUT"

# detached HEAD
git -C "$REPO" checkout -q --detach
run ctx-git.sh --repo "$REPO"
check "detached HEAD exits 0" "0" "$RC"
contains "detached HEAD is labelled" "HEAD" "$OUT"
git -C "$REPO" checkout -q main

echo
echo "=== ctx-grep.sh ==="

HAY="$TMP/hay"
mkdir -p "$HAY/sub"
printf 'alpha\nbeta\nalpha\n' >"$HAY/one.txt"
printf 'alpha\n' >"$HAY/sub/two.txt"
printf 'nothing here\n' >"$HAY/three.txt"

run ctx-grep.sh
check "no pattern exits 1" "1" "$RC"

run ctx-grep.sh zzz-no-such-match "$HAY"
check "zero matches exits 0" "0" "$RC"
contains "zero matches says zero" "0 matching lines in 0 files" "$OUT"

run ctx-grep.sh alpha "$HAY"
check "match run exits 0" "0" "$RC"
# ground truth: 3 alpha lines across 2 files
contains "count matches ground truth" "3 matching lines in 2 files" "$OUT"

run ctx-grep.sh alpha "$HAY" --per-file 1
LINES="$(printf '%s\n' "$OUT" | grep -c 'one.txt' || true)"
check "--per-file 1 shows one line from one.txt" "1" "$LINES"

# cap must announce itself rather than silently truncating
for i in $(seq 1 60); do echo "alpha $i" >>"$HAY/many.txt"; done
run ctx-grep.sh alpha "$HAY" --total 5
contains "cap announces itself" "capped at 5" "$OUT"
contains "cap still reports the true total" "63 matching lines" "$OUT"

run ctx-grep.sh alpha "$HAY" --files-only
check "--files-only exits 0" "0" "$RC"
contains "--files-only ranks by count" "many.txt" "$OUT"

# regex metacharacters must not blow up
run ctx-grep.sh 'a.pha' "$HAY"
check "regex metachar pattern exits 0" "0" "$RC"

# a directory with a space in the name
mkdir -p "$TMP/has space"
printf 'alpha\n' >"$TMP/has space/f.txt"
run ctx-grep.sh alpha "$TMP/has space"
check "path with space exits 0" "0" "$RC"
contains "path with space finds the match" "1 matching lines in 1 files" "$OUT"

echo
echo "=== ctx-read.sh ==="

run ctx-read.sh
check "no file exits 1" "1" "$RC"

run ctx-read.sh "$TMP/nope.txt"
contains "missing file is reported" "missing" "$OUT"

: >"$TMP/empty.md"
run ctx-read.sh "$TMP/empty.md"
check "empty file exits 0" "0" "$RC"
contains "empty file reports 0 lines" "(0 lines)" "$OUT"

printf '# Title\n\nbody\n\n## Section\n\nmore\n' >"$TMP/doc.md"
run ctx-read.sh "$TMP/doc.md"
check "markdown outline exits 0" "0" "$RC"
contains "outline finds heading" "## Section" "$OUT"
contains "outline says how to get more" "--range" "$OUT"

printf 'plain line\nanother\n' >"$TMP/plain.txt"
run ctx-read.sh "$TMP/plain.txt"
check "file with no outline markers exits 0" "0" "$RC"
contains "no-marker file falls back to head" "plain line" "$OUT"

run ctx-read.sh "$TMP/doc.md" --range 5,6
check "--range exits 0" "0" "$RC"
contains "--range shows the requested line" "Section" "$OUT"

run ctx-read.sh "$TMP/doc.md" --range 999,1000
check "--range past EOF exits 0" "0" "$RC"

seq 1 500 >"$TMP/long.txt"
run ctx-read.sh "$TMP/long.txt" --full --max 10
check "--full over cap exits 0" "0" "$RC"
contains "--full over cap announces truncation" "more lines" "$OUT"

run ctx-read.sh "$TMP/doc.md" "$TMP/plain.txt"
contains "multiple files: first" "doc.md" "$OUT"
contains "multiple files: second" "plain.txt" "$OUT"

printf '# One\n' >"$TMP/has space.md"
run ctx-read.sh "$TMP/has space.md"
check "filename with space exits 0" "0" "$RC"

# --- hostile input: these defeated the script's purpose before being fixed ---

head -c 4096 /dev/urandom >"$TMP/binary.bin"
run ctx-read.sh "$TMP/binary.bin"
check "binary file exits 0" "0" "$RC"
contains "binary file is refused, not dumped" "not printed" "$OUT"
check "binary output stays tiny" "yes" \
  "$([ "$(printf '%s' "$OUT" | wc -c | tr -d ' ')" -lt 200 ] && echo yes || echo no)"

# one enormous line must not defeat the line cap
python3 -c "open('$TMP/longline.txt','w').write('alpha ' + 'x'*200000 + chr(10))"
run ctx-read.sh "$TMP/longline.txt"
check "200KB single line exits 0" "0" "$RC"
contains "byte cap announces itself" "truncated at" "$OUT"
check "byte cap actually bounds output" "yes" \
  "$([ "$(printf '%s' "$OUT" | wc -c | tr -d ' ')" -lt 25000 ] && echo yes || echo no)"

run ctx-read.sh "$TMP/longline.txt" --bytes 50000
check "--bytes raises the cap" "yes" \
  "$([ "$(printf '%s' "$OUT" | wc -c | tr -d ' ')" -gt 25000 ] && echo yes || echo no)"

mkdir -p "$TMP/adir"
run ctx-read.sh "$TMP/adir"
check "directory arg exits 0" "0" "$RC"
contains "directory arg says it is a directory" "is a directory" "$OUT"

# a pattern beginning with a dash is reachable only via --
printf -- '-flagvalue here\n' >"$TMP/dash.txt"
run ctx-grep.sh -- -flagvalue "$TMP/dash.txt"
check "dash pattern via -- exits 0" "0" "$RC"
contains "dash pattern via -- finds it" "1 matching lines in 1 files" "$OUT"

run ctx-grep.sh --bogus x
check "unknown grep flag exits 1" "1" "$RC"
contains "unknown grep flag points at --" "use -- to search" "$OUT"

echo
echo "=== ctx-test.sh ==="

mkdir -p "$TMP/norunner"
OUT="$(cd "$TMP/norunner" && bash "$SCRIPTS/ctx-test.sh" 2>&1)"
RC=$?
check "no runner detected exits 2" "2" "$RC"

# npm is the cheapest real runner to fabricate here; skip cleanly if absent
if command -v npm >/dev/null 2>&1; then
  GOOD="$TMP/npmpass"
  mkdir -p "$GOOD"
  cat >"$GOOD/package.json" <<'EOF'
{ "name": "t", "version": "1.0.0", "scripts": { "test": "node -e \"console.log('1 passed'); process.exit(0)\"" } }
EOF
  OUT="$(cd "$GOOD" && bash "$SCRIPTS/ctx-test.sh" 2>&1)"
  RC=$?
  check "green suite exits 0" "0" "$RC"
  contains "green suite reports PASS" "PASS" "$OUT"
  check "green suite is at most 2 lines" "yes" \
    "$([ "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')" -le 2 ] && echo yes || echo no)"

  BAD="$TMP/npmfail"
  mkdir -p "$BAD"
  cat >"$BAD/package.json" <<'EOF'
{ "name": "t", "version": "1.0.0", "scripts": { "test": "node -e \"console.error('FAIL should_add_two'); process.exit(1)\"" } }
EOF
  OUT="$(cd "$BAD" && bash "$SCRIPTS/ctx-test.sh" 2>&1)"
  RC=$?
  check "red suite propagates non-zero exit" "1" "$RC"
  contains "red suite reports FAIL" "FAIL" "$OUT"
  contains "red suite names the failing test" "should_add_two" "$OUT"
  contains "red suite says how to see everything" "re-run" "$OUT"

  # a failure whose output matches no summary/failure regex must still surface
  OPAQUE="$TMP/npmopaque"
  mkdir -p "$OPAQUE"
  cat >"$OPAQUE/package.json" <<'EOF'
{ "name": "t", "version": "1.0.0", "scripts": { "test": "node -e \"console.error('opaque blowup'); process.exit(3)\"" } }
EOF
  OUT="$(cd "$OPAQUE" && bash "$SCRIPTS/ctx-test.sh" 2>&1)"
  RC=$?
  check "opaque failure preserves exit code" "3" "$RC"
  contains "opaque failure still shows the tail" "opaque blowup" "$OUT"
else
  echo "  [SKIP] npm not installed — green/red suite cases skipped"
fi

echo
echo "----------------------------------------"
echo "  PASS: $PASS   FAIL: $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
echo "ctx-scripts tests passed"
