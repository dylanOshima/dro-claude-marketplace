# AFK Plugin Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the `afk` Claude Code plugin: `/afk [instructions]` puts a session into autonomous mode, and shell hooks watch the usage limit via ccusage, scheduling a tmux "continue" keystroke via chronos when ≥95% of the 5-hour block is used.

**Architecture:** A slash command (`commands/afk.md`) sets the behavioral contract; four deterministic bash hook scripts (UserPromptSubmit arm/disarm, PostToolUse+Stop usage check, SessionEnd cleanup) manage session-scoped state under `~/.claude/afk/`. A fifth script, fired later by a chronos/`at` job, types a sentinel prompt into the recorded tmux pane. Spec: `afk/docs/superpowers/specs/2026-08-01-afk-plugin-design.md`.

**Tech Stack:** bash + jq, `npx ccusage@latest` (usage data), `chronos` CLI (scheduling), tmux `send-keys`. Tests are plain bash with PATH-shim mocks; `shellcheck` for lint.

## Global Constraints

- Target platform is macOS (BSD `date -j`, `stat -f %m`); scripts use `#!/usr/bin/env bash`.
- Hook scripts must NEVER fail the session: every exit path is `exit 0`, all external-command errors are swallowed (`2>/dev/null`, `|| exit 0`, `|| true`).
- `jq` is required by hook scripts; if missing, scripts exit 0 immediately.
- State dir: `${AFK_STATE_DIR:-$HOME/.claude/afk}`. Files per session id `<sid>`: `<sid>.json` (armed state), `<sid>.lastcheck` (throttle marker), `<sid>-decisions.md` (decision log, never auto-deleted).
- Armed-state JSON shape: `{"pane": "%12"|null, "armed_at": "<iso8601>", "scheduled": false|true}`.
- Usage threshold: `${AFK_USAGE_THRESHOLD:-95}` (integer percent). Current usage percent = `totalTokens * 100 / tokenLimitStatus.limit` from the ACTIVE ccusage block. Do NOT use ccusage's `percentUsed` — it is projection-based (observed >131% mid-block).
- ccusage invocation (exact): `npx -y ccusage@latest blocks --token-limit max --json` (no `--active`; `tokenLimitStatus` is absent with `--active`).
- Chronos schedule format (exact): `now + <N> minutes` — chronos delegates one-off parsing to `at(1)`, which guarantees this form. Job id: `afk-resume-<session_id>`, `--source claude --force`.
- Sentinel prompt (exact string, used in two scripts and matched by substring `(afk-resume)`): `Continue working autonomously (afk-resume)`.
- Arm marker (exact string, embedded in command body, matched by the prompt hook): `<!-- afk:arm -->`.
- All scripts must pass `shellcheck` with no warnings (use `# shellcheck disable=SC1091` on `source` lines).
- Commit after every task with the trailer: `Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>`.

---

### Task 1: Plugin scaffold (plugin.json + hooks.json)

**Files:**
- Create: `afk/.claude-plugin/plugin.json`
- Create: `afk/hooks/hooks.json`

**Interfaces:**
- Produces: hook registrations pointing at `${CLAUDE_PLUGIN_ROOT}/scripts/afk-prompt.sh`, `check-usage.sh`, `session-end.sh` — Tasks 2, 3, 5 must create scripts with exactly these names.

- [ ] **Step 1: Write `afk/.claude-plugin/plugin.json`**

```json
{
  "name": "afk",
  "version": "0.1.0",
  "description": "Go AFK: Claude continues autonomously, records decisions, and auto-resumes via tmux after a usage-limit reset"
}
```

- [ ] **Step 2: Write `afk/hooks/hooks.json`**

```json
{
  "description": "AFK plugin hooks: arm/disarm on prompts, watch the usage limit while armed, clean up on session end.",
  "hooks": {
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/scripts/afk-prompt.sh",
            "timeout": 10
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "*",
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/scripts/check-usage.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "Stop": [
      {
        "matcher": "*",
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/scripts/check-usage.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "SessionEnd": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/scripts/session-end.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

- [ ] **Step 3: Validate both files parse**

Run: `jq empty afk/.claude-plugin/plugin.json afk/hooks/hooks.json && echo OK`
Expected: `OK`

- [ ] **Step 4: Commit**

```bash
git add afk/.claude-plugin/plugin.json afk/hooks/hooks.json
git commit -m "feat(afk): plugin scaffold with hook registrations"
```

---

### Task 2: Shared lib, test harness, and afk-prompt.sh (arm / sentinel / disarm)

**Files:**
- Create: `afk/scripts/afk-common.sh`
- Create: `afk/scripts/afk-prompt.sh`
- Create: `afk/tests/helpers.sh`
- Create: `afk/tests/run-tests.sh`
- Create: `afk/tests/test-afk-prompt.sh`

**Interfaces:**
- Produces (afk-common.sh, sourced by all hook scripts):
  - vars `AFK_STATE_DIR`, `AFK_SENTINEL`
  - `afk_read_stdin` → sets `AFK_SESSION_ID`, `AFK_HOOK_EVENT`, `AFK_PROMPT` from hook stdin JSON
  - `afk_state_file`, `afk_marker_file`, `afk_log_file` → print per-session paths
- Produces (helpers.sh, sourced by all test files): `setup_env` (temp `AFK_STATE_DIR`, PATH mocks for `npx`/`chronos`/`tmux`, `MOCK_LOG`), `teardown_env`, `stdin_json <sid> <event> <prompt>`, `assert_eq <desc> <expected> <actual>`, `assert_contains <desc> <haystack> <needle>`, `assert_not_contains`, `assert_file_exists <desc> <path>`, `assert_file_absent <desc> <path>`, `report`
- Produces (afk-prompt.sh behavior): arms on `/afk` prefix or `<!-- afk:arm -->` substring; keeps armed + resets `scheduled` on `(afk-resume)` substring; disarms (rm state+marker, `chronos remove afk-resume-<sid>`) on anything else; emits `hookSpecificOutput.additionalContext` JSON on arm and on disarm-with-log.

- [ ] **Step 1: Write `afk/tests/helpers.sh`**

```bash
#!/usr/bin/env bash
# Test helpers for afk hook scripts: temp state dir, PATH-shim mocks, asserts.
set -u

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$TESTS_DIR/../scripts"
FIXTURES_DIR="$TESTS_DIR/fixtures"
export TESTS_DIR SCRIPTS_DIR FIXTURES_DIR

PASSES=0
FAILS=0

setup_env() {
  TMP_DIR="$(mktemp -d)"
  export AFK_STATE_DIR="$TMP_DIR/state"
  export MOCK_LOG="$TMP_DIR/mock.log"
  mkdir -p "$AFK_STATE_DIR" "$TMP_DIR/bin"
  : > "$MOCK_LOG"

  cat > "$TMP_DIR/bin/npx" <<'MOCK'
#!/usr/bin/env bash
echo "npx $*" >> "$MOCK_LOG"
cat "${MOCK_CCUSAGE_FIXTURE:?MOCK_CCUSAGE_FIXTURE not set}"
MOCK

  cat > "$TMP_DIR/bin/chronos" <<'MOCK'
#!/usr/bin/env bash
echo "chronos $*" >> "$MOCK_LOG"
exit "${MOCK_CHRONOS_EXIT:-0}"
MOCK

  cat > "$TMP_DIR/bin/tmux" <<'MOCK'
#!/usr/bin/env bash
echo "tmux $*" >> "$MOCK_LOG"
if [ "${1:-}" = "list-panes" ]; then printf '%s\n' "${MOCK_PANES:-}"; fi
exit 0
MOCK

  chmod +x "$TMP_DIR/bin/npx" "$TMP_DIR/bin/chronos" "$TMP_DIR/bin/tmux"
  PATH="$TMP_DIR/bin:$PATH"
  export PATH
}

teardown_env() {
  rm -rf "$TMP_DIR"
}

# stdin_json <session_id> <hook_event_name> [prompt]
stdin_json() {
  jq -cn --arg s "$1" --arg e "$2" --arg p "${3:-}" \
    '{session_id: $s, hook_event_name: $e, prompt: $p}'
}

assert_eq() {
  if [ "$2" = "$3" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — expected '$2', got '$3'"
  fi
}

assert_contains() {
  case "$2" in
    *"$3"*) PASSES=$((PASSES + 1)) ;;
    *) FAILS=$((FAILS + 1)); echo "  FAIL: $1 — '$3' not found in: $2" ;;
  esac
}

assert_not_contains() {
  case "$2" in
    *"$3"*) FAILS=$((FAILS + 1)); echo "  FAIL: $1 — unexpected '$3' in: $2" ;;
    *) PASSES=$((PASSES + 1)) ;;
  esac
}

assert_file_exists() {
  if [ -f "$2" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — missing file $2"
  fi
}

assert_file_absent() {
  if [ ! -f "$2" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — file should not exist: $2"
  fi
}

report() {
  echo "  passed=$PASSES failed=$FAILS"
  [ "$FAILS" -eq 0 ]
}
```

- [ ] **Step 2: Write `afk/tests/run-tests.sh`**

```bash
#!/usr/bin/env bash
# Runs every test file, then shellcheck if available.
set -u
cd "$(dirname "$0")" || exit 1
overall=0
for t in test-*.sh; do
  echo "== $t"
  bash "$t" || overall=1
done
if command -v shellcheck >/dev/null 2>&1; then
  echo "== shellcheck"
  shellcheck ../scripts/*.sh helpers.sh test-*.sh run-tests.sh || overall=1
else
  echo "== shellcheck not installed, skipped"
fi
exit "$overall"
```

Make both executable: `chmod +x afk/tests/run-tests.sh afk/tests/helpers.sh`

- [ ] **Step 3: Write the failing tests `afk/tests/test-afk-prompt.sh`**

```bash
#!/usr/bin/env bash
# Tests for scripts/afk-prompt.sh (UserPromptSubmit hook).
set -u
# shellcheck disable=SC1091
. "$(dirname "$0")/helpers.sh"

SENTINEL="Continue working autonomously (afk-resume)"

# --- arm: /afk prefix with tmux pane ---
setup_env
out="$(stdin_json s1 UserPromptSubmit '/afk finish the refactor' | TMUX_PANE=%5 bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "arm writes state" "$AFK_STATE_DIR/s1.json"
assert_eq "arm stores pane" "%5" "$(jq -r .pane "$AFK_STATE_DIR/s1.json")"
assert_eq "arm starts unscheduled" "false" "$(jq -r .scheduled "$AFK_STATE_DIR/s1.json")"
assert_contains "arm announces context" "$out" "additionalContext"
assert_contains "arm names decision log" "$out" "s1-decisions.md"
assert_contains "arm reports resume armed" "$out" "auto-resume ARMED"
teardown_env

# --- arm: marker substring (expanded command body), no tmux ---
setup_env
out="$(stdin_json s2 UserPromptSubmit 'blah <!-- afk:arm --> body' | env -u TMUX_PANE bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "marker arms" "$AFK_STATE_DIR/s2.json"
assert_eq "no tmux -> pane null" "null" "$(jq -r .pane "$AFK_STATE_DIR/s2.json")"
assert_contains "warns resume unavailable" "$out" "auto-resume UNAVAILABLE"
teardown_env

# --- sentinel: stays armed, clears scheduled ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s3.json"
out="$(stdin_json s3 UserPromptSubmit "$SENTINEL" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "sentinel keeps state" "$AFK_STATE_DIR/s3.json"
assert_eq "sentinel resets scheduled" "false" "$(jq -r .scheduled "$AFK_STATE_DIR/s3.json")"
assert_not_contains "sentinel does not cancel job" "$(cat "$MOCK_LOG")" "chronos remove"
teardown_env

# --- real prompt: disarm, cancel job, summarize decisions ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s4.json"
touch "$AFK_STATE_DIR/s4.lastcheck"
echo "- chose sqlite over postgres: simpler" > "$AFK_STATE_DIR/s4-decisions.md"
out="$(stdin_json s4 UserPromptSubmit "I'm back, status?" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "disarm removes state" "$AFK_STATE_DIR/s4.json"
assert_file_absent "disarm removes marker" "$AFK_STATE_DIR/s4.lastcheck"
assert_file_exists "decision log kept" "$AFK_STATE_DIR/s4-decisions.md"
assert_contains "disarm cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s4"
assert_contains "disarm asks for summary" "$out" "s4-decisions.md"
teardown_env

# --- real prompt, never armed: silent no-op ---
setup_env
out="$(stdin_json s5 UserPromptSubmit "hello" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_eq "unarmed no-op emits nothing" "" "$out"
assert_not_contains "unarmed no-op calls nothing" "$(cat "$MOCK_LOG")" "chronos"
teardown_env

report
```

- [ ] **Step 4: Run tests to verify they fail**

Run: `bash afk/tests/test-afk-prompt.sh`
Expected: FAIL lines (afk-prompt.sh does not exist yet; every assert fails or the script errors).

- [ ] **Step 5: Write `afk/scripts/afk-common.sh`**

```bash
#!/usr/bin/env bash
# Shared helpers for afk hook scripts. Source this; do not execute.

AFK_STATE_DIR="${AFK_STATE_DIR:-$HOME/.claude/afk}"
AFK_SENTINEL="Continue working autonomously (afk-resume)"
export AFK_STATE_DIR AFK_SENTINEL

# Reads the hook's stdin JSON; sets AFK_SESSION_ID, AFK_HOOK_EVENT, AFK_PROMPT.
afk_read_stdin() {
  local input
  input="$(cat)"
  AFK_SESSION_ID="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
  AFK_HOOK_EVENT="$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)"
  AFK_PROMPT="$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null)"
}

afk_state_file() { printf '%s/%s.json' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
afk_marker_file() { printf '%s/%s.lastcheck' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
afk_log_file() { printf '%s/%s-decisions.md' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
```

- [ ] **Step 6: Write `afk/scripts/afk-prompt.sh`**

```bash
#!/usr/bin/env bash
# UserPromptSubmit hook: arms AFK on /afk (raw prefix or expanded-body
# marker), keeps AFK armed on the automated resume sentinel, disarms on
# any real user prompt. Never fails the session.
set -u
command -v jq >/dev/null 2>&1 || exit 0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SCRIPT_DIR/afk-common.sh"

afk_read_stdin
[ -n "$AFK_SESSION_ID" ] || exit 0
state="$(afk_state_file)"
log="$(afk_log_file)"

disarm() {
  rm -f "$state" "$(afk_marker_file)"
  chronos remove "afk-resume-$AFK_SESSION_ID" >/dev/null 2>&1 || true
}

case "$AFK_PROMPT" in
  "/afk off"*)
    disarm
    exit 0
    ;;
  "/afk"* | *"<!-- afk:arm -->"*)
    mkdir -p "$AFK_STATE_DIR"
    pane="${TMUX_PANE:-}"
    jq -n --arg pane "$pane" --arg t "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
      '{pane: (if $pane == "" then null else $pane end), armed_at: $t, scheduled: false}' \
      > "$state"
    if [ -n "$pane" ]; then
      resume_note="auto-resume ARMED for tmux pane $pane"
    else
      resume_note="auto-resume UNAVAILABLE (not running inside tmux) — warn the user once"
    fi
    jq -n --arg ctx "AFK mode armed. $resume_note. From now on, record every non-obvious decision (assumption made, option rejected, anything that would normally be a question) as a '- what & why' bullet appended to $log at the moment you decide." \
      '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $ctx}}'
    exit 0
    ;;
  *"(afk-resume)"*)
    [ -f "$state" ] || exit 0
    tmp="$state.tmp"
    jq '.scheduled = false' "$state" > "$tmp" && mv "$tmp" "$state"
    exit 0
    ;;
  *)
    [ -f "$state" ] || exit 0
    disarm
    if [ -s "$log" ]; then
      jq -n --arg ctx "The user has returned from AFK. Read $log and begin your next reply with a concise summary of the work completed while AFK and the decisions recorded there." \
        '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $ctx}}'
    fi
    exit 0
    ;;
esac
```

Make executable: `chmod +x afk/scripts/afk-prompt.sh afk/scripts/afk-common.sh`

- [ ] **Step 7: Run tests to verify they pass**

Run: `bash afk/tests/test-afk-prompt.sh`
Expected: `passed=19 failed=0`, exit 0.

- [ ] **Step 8: Commit**

```bash
git add afk/scripts/afk-common.sh afk/scripts/afk-prompt.sh afk/tests/helpers.sh afk/tests/run-tests.sh afk/tests/test-afk-prompt.sh
git commit -m "feat(afk): arm/disarm prompt hook with test harness"
```

---

### Task 3: check-usage.sh (ccusage → chronos scheduling)

**Files:**
- Create: `afk/scripts/check-usage.sh`
- Create: `afk/tests/fixtures/ccusage-under.json`
- Create: `afk/tests/fixtures/ccusage-over.json`
- Create: `afk/tests/fixtures/ccusage-garbage.txt`
- Test: `afk/tests/test-check-usage.sh`

**Interfaces:**
- Consumes: `afk-common.sh` (`afk_read_stdin`, `afk_state_file`, `afk_marker_file`), state JSON shape from Task 2.
- Produces: a chronos one-off job `chronos add "now + <N> minutes" "<scripts-dir>/resume-pane.sh <pane> <sid>" --id afk-resume-<sid> --source claude --force` and sets `scheduled: true`. Task 4 must create `resume-pane.sh <pane_id> <session_id>` matching that invocation.

- [ ] **Step 1: Write fixtures**

`afk/tests/fixtures/ccusage-under.json` (40% used, far-future reset):

```json
{
  "blocks": [
    { "id": "old", "isActive": false, "isGap": false, "totalTokens": 900,
      "endTime": "2026-01-01T05:00:00.000Z" },
    { "id": "active", "isActive": true, "isGap": false, "totalTokens": 400,
      "endTime": "2099-01-01T05:00:00.000Z",
      "tokenLimitStatus": { "limit": 1000, "percentUsed": 120.0, "projectedUsage": 1200, "status": "exceeds" } }
  ]
}
```

(Note: `percentUsed` is deliberately >100 while `totalTokens/limit` is 40% — this pins the requirement that the script computes its own percent.)

`afk/tests/fixtures/ccusage-over.json` (96% used):

```json
{
  "blocks": [
    { "id": "active", "isActive": true, "isGap": false, "totalTokens": 960,
      "endTime": "2099-01-01T05:00:00.000Z",
      "tokenLimitStatus": { "limit": 1000, "percentUsed": 99.0, "projectedUsage": 990, "status": "ok" } }
  ]
}
```

`afk/tests/fixtures/ccusage-garbage.txt`:

```
npm warn exec ccusage exploded, this is not json
```

- [ ] **Step 2: Write the failing tests `afk/tests/test-check-usage.sh`**

```bash
#!/usr/bin/env bash
# Tests for scripts/check-usage.sh (PostToolUse + Stop hook).
set -u
# shellcheck disable=SC1091
. "$(dirname "$0")/helpers.sh"

arm() { # $1 sid, $2 pane-or-null-literal, $3 scheduled
  jq -n --argjson pane "$2" --argjson sched "$3" \
    '{pane: $pane, armed_at: "x", scheduled: $sched}' > "$AFK_STATE_DIR/$1.json"
}

# --- not armed: exits before touching ccusage ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
stdin_json n1 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_eq "unarmed never calls npx" "" "$(cat "$MOCK_LOG")"
teardown_env

# --- armed but no pane: never schedules ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
arm n2 null false
stdin_json n2 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_not_contains "paneless skips npx" "$(cat "$MOCK_LOG")" "npx"
teardown_env

# --- under threshold: checks but does not schedule ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-under.json"
arm n3 '"%7"' false
stdin_json n3 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_contains "under threshold still checks" "$(cat "$MOCK_LOG")" "npx -y ccusage@latest blocks --token-limit max --json"
assert_not_contains "under threshold no schedule" "$(cat "$MOCK_LOG")" "chronos add"
assert_eq "under threshold stays unscheduled" "false" "$(jq -r .scheduled "$AFK_STATE_DIR/n3.json")"
assert_file_exists "check touches throttle marker" "$AFK_STATE_DIR/n3.lastcheck"
teardown_env

# --- over threshold: schedules resume and flips scheduled ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
arm n4 '"%7"' false
stdin_json n4 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
log_content="$(cat "$MOCK_LOG")"
assert_contains "schedules via chronos" "$log_content" "chronos add now + "
assert_contains "targets resume-pane with pane+sid" "$log_content" "resume-pane.sh %7 n4"
assert_contains "idempotent job id" "$log_content" "--id afk-resume-n4"
assert_contains "attributed to claude" "$log_content" "--source claude"
assert_eq "flips scheduled flag" "true" "$(jq -r .scheduled "$AFK_STATE_DIR/n4.json")"
teardown_env

# --- already scheduled: no second check ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
arm n5 '"%7"' true
stdin_json n5 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_not_contains "scheduled skips npx" "$(cat "$MOCK_LOG")" "npx"
teardown_env

# --- throttle: fresh marker suppresses PostToolUse, Stop ignores it ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-under.json"
arm n6 '"%7"' false
touch "$AFK_STATE_DIR/n6.lastcheck"
stdin_json n6 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_not_contains "fresh marker throttles PostToolUse" "$(cat "$MOCK_LOG")" "npx"
stdin_json n6 Stop | bash "$SCRIPTS_DIR/check-usage.sh"
assert_contains "Stop bypasses throttle" "$(cat "$MOCK_LOG")" "npx"
teardown_env

# --- garbage ccusage output: silent no-op ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-garbage.txt"
arm n7 '"%7"' false
stdin_json n7 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
rc=$?
assert_eq "garbage exits 0" "0" "$rc"
assert_not_contains "garbage never schedules" "$(cat "$MOCK_LOG")" "chronos add"
teardown_env

# --- chronos failure: scheduled stays false so a later check retries ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
export MOCK_CHRONOS_EXIT=1
arm n8 '"%7"' false
stdin_json n8 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
assert_eq "chronos failure keeps unscheduled" "false" "$(jq -r .scheduled "$AFK_STATE_DIR/n8.json")"
unset MOCK_CHRONOS_EXIT
teardown_env

report
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `bash afk/tests/test-check-usage.sh`
Expected: FAIL (check-usage.sh does not exist).

- [ ] **Step 4: Write `afk/scripts/check-usage.sh`**

```bash
#!/usr/bin/env bash
# PostToolUse + Stop hook: while AFK is armed, checks the current 5-hour
# usage block via ccusage; at >= AFK_USAGE_THRESHOLD percent, schedules a
# chronos one-off that resumes the session after the block resets.
# Never fails the session.
set -u
command -v jq >/dev/null 2>&1 || exit 0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SCRIPT_DIR/afk-common.sh"

THRESHOLD="${AFK_USAGE_THRESHOLD:-95}"

afk_read_stdin
[ -n "$AFK_SESSION_ID" ] || exit 0
state="$(afk_state_file)"
[ -f "$state" ] || exit 0

pane="$(jq -r '.pane // empty' "$state" 2>/dev/null)"
[ -n "$pane" ] || exit 0
[ "$(jq -r '.scheduled' "$state" 2>/dev/null)" = "false" ] || exit 0

# Throttle PostToolUse to one real check per 5 minutes; Stop always checks.
marker="$(afk_marker_file)"
if [ "$AFK_HOOK_EVENT" = "PostToolUse" ] && [ -f "$marker" ]; then
  age=$(( $(date +%s) - $(stat -f %m "$marker" 2>/dev/null || echo 0) ))
  [ "$age" -ge 300 ] || exit 0
fi
touch "$marker"

usage_json="$(npx -y ccusage@latest blocks --token-limit max --json 2>/dev/null)" || exit 0
active="$(printf '%s' "$usage_json" | jq -c 'first(.blocks[] | select(.isActive == true)) // empty' 2>/dev/null)" || exit 0
[ -n "$active" ] || exit 0

total="$(printf '%s' "$active" | jq -r '.totalTokens // 0')"
limit="$(printf '%s' "$active" | jq -r '.tokenLimitStatus.limit // 0')"
end="$(printf '%s' "$active" | jq -r '.endTime // empty')"
[ "$limit" -gt 0 ] 2>/dev/null || exit 0

# Current usage percent. ccusage's own percentUsed is projection-based
# (can exceed 100 mid-block), so it must not be used here.
pct=$(( total * 100 / limit ))
[ "$pct" -ge "$THRESHOLD" ] || exit 0

# Minutes until the block resets, +2 minutes of slack. "now + N minutes"
# is the one format the at(1) backend behind chronos always accepts.
mins=2
if [ -n "$end" ]; then
  ts="${end%Z}"
  ts="${ts%.*}"
  end_epoch="$(date -j -u -f '%Y-%m-%dT%H:%M:%S' "$ts" +%s 2>/dev/null || echo 0)"
  now_epoch="$(date +%s)"
  if [ "$end_epoch" -gt "$now_epoch" ]; then
    mins=$(( (end_epoch - now_epoch) / 60 + 2 ))
  fi
fi

chronos add "now + $mins minutes" \
  "$SCRIPT_DIR/resume-pane.sh $pane $AFK_SESSION_ID" \
  --id "afk-resume-$AFK_SESSION_ID" --source claude --force \
  >/dev/null 2>&1 || exit 0

tmp="$state.tmp"
jq '.scheduled = true' "$state" > "$tmp" && mv "$tmp" "$state"
exit 0
```

Make executable: `chmod +x afk/scripts/check-usage.sh`

- [ ] **Step 5: Run tests to verify they pass**

Run: `bash afk/tests/test-check-usage.sh`
Expected: `passed=17 failed=0`, exit 0.

- [ ] **Step 6: Commit**

```bash
git add afk/scripts/check-usage.sh afk/tests/fixtures afk/tests/test-check-usage.sh
git commit -m "feat(afk): usage-limit check with chronos resume scheduling"
```

---

### Task 4: resume-pane.sh (the scheduled keystroke)

**Files:**
- Create: `afk/scripts/resume-pane.sh`
- Test: `afk/tests/test-resume-pane.sh`

**Interfaces:**
- Consumes: invocation `resume-pane.sh <pane_id> <session_id>` produced by Task 3 (session_id is accepted for log/debug symmetry but unused).
- Produces: types the sentinel `Continue working autonomously (afk-resume)` + Enter into the pane — which Task 2's hook recognizes via the `(afk-resume)` substring.

- [ ] **Step 1: Write the failing tests `afk/tests/test-resume-pane.sh`**

```bash
#!/usr/bin/env bash
# Tests for scripts/resume-pane.sh (runs from a chronos/at job).
set -u
# shellcheck disable=SC1091
. "$(dirname "$0")/helpers.sh"

SENTINEL="Continue working autonomously (afk-resume)"

# --- pane exists: sends sentinel + Enter ---
setup_env
export MOCK_PANES=$'%3\n%12'
bash "$SCRIPTS_DIR/resume-pane.sh" %12 s1
log_content="$(cat "$MOCK_LOG")"
assert_contains "verifies pane list" "$log_content" "tmux list-panes -a -F"
assert_contains "sends literal sentinel" "$log_content" "tmux send-keys -t %12 -l $SENTINEL"
assert_contains "sends Enter" "$log_content" "tmux send-keys -t %12 Enter"
teardown_env

# --- pane gone: no keystrokes, exit 0 ---
setup_env
export MOCK_PANES="%3"
bash "$SCRIPTS_DIR/resume-pane.sh" %12 s1
rc=$?
assert_eq "missing pane exits 0" "0" "$rc"
assert_not_contains "missing pane sends nothing" "$(cat "$MOCK_LOG")" "send-keys"
teardown_env

# --- no args: silent no-op ---
setup_env
bash "$SCRIPTS_DIR/resume-pane.sh"
rc=$?
assert_eq "no args exits 0" "0" "$rc"
teardown_env

report
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `bash afk/tests/test-resume-pane.sh`
Expected: FAIL (resume-pane.sh does not exist).

- [ ] **Step 3: Write `afk/scripts/resume-pane.sh`**

```bash
#!/usr/bin/env bash
# Runs from a chronos/at job (NOT a Claude hook): types the AFK resume
# sentinel into the recorded tmux pane, if it still exists.
# Usage: resume-pane.sh <pane_id> <session_id>
set -u

pane="${1:-}"
[ -n "$pane" ] || exit 0

SENTINEL="Continue working autonomously (afk-resume)"

# at(1) jobs run with a minimal PATH; fall back to the Homebrew tmux.
TMUX_BIN="$(command -v tmux || true)"
[ -n "$TMUX_BIN" ] || TMUX_BIN="/opt/homebrew/bin/tmux"
[ -x "$TMUX_BIN" ] || exit 0

"$TMUX_BIN" list-panes -a -F '#{pane_id}' 2>/dev/null | grep -qx -- "$pane" || exit 0
"$TMUX_BIN" send-keys -t "$pane" -l "$SENTINEL"
"$TMUX_BIN" send-keys -t "$pane" Enter
exit 0
```

Make executable: `chmod +x afk/scripts/resume-pane.sh`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bash afk/tests/test-resume-pane.sh`
Expected: `passed=6 failed=0`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add afk/scripts/resume-pane.sh afk/tests/test-resume-pane.sh
git commit -m "feat(afk): tmux resume script for scheduled continuation"
```

---

### Task 5: session-end.sh (cleanup)

**Files:**
- Create: `afk/scripts/session-end.sh`
- Test: `afk/tests/test-session-end.sh`

**Interfaces:**
- Consumes: `afk-common.sh`, state files from Task 2, chronos job id `afk-resume-<sid>` from Task 3.
- Produces: nothing downstream; removes state + marker, cancels the chronos job, keeps the decision log.

- [ ] **Step 1: Write the failing tests `afk/tests/test-session-end.sh`**

```bash
#!/usr/bin/env bash
# Tests for scripts/session-end.sh (SessionEnd hook).
set -u
# shellcheck disable=SC1091
. "$(dirname "$0")/helpers.sh"

# --- armed session ends: full cleanup, log kept ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/e1.json"
touch "$AFK_STATE_DIR/e1.lastcheck"
echo "- decision" > "$AFK_STATE_DIR/e1-decisions.md"
stdin_json e1 SessionEnd | bash "$SCRIPTS_DIR/session-end.sh"
assert_file_absent "removes state" "$AFK_STATE_DIR/e1.json"
assert_file_absent "removes marker" "$AFK_STATE_DIR/e1.lastcheck"
assert_file_exists "keeps decision log" "$AFK_STATE_DIR/e1-decisions.md"
assert_contains "cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-e1"
teardown_env

# --- unarmed session ends: silent no-op ---
setup_env
stdin_json e2 SessionEnd | bash "$SCRIPTS_DIR/session-end.sh"
rc=$?
assert_eq "unarmed exits 0" "0" "$rc"
assert_not_contains "unarmed calls nothing" "$(cat "$MOCK_LOG")" "chronos"
teardown_env

report
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `bash afk/tests/test-session-end.sh`
Expected: FAIL (session-end.sh does not exist).

- [ ] **Step 3: Write `afk/scripts/session-end.sh`**

```bash
#!/usr/bin/env bash
# SessionEnd hook: if this session was AFK-armed, remove its state and
# cancel any pending resume job so nothing ever types into a dead pane.
# The decision log is deliberately kept. Never fails the session.
set -u
command -v jq >/dev/null 2>&1 || exit 0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SCRIPT_DIR/afk-common.sh"

afk_read_stdin
[ -n "$AFK_SESSION_ID" ] || exit 0
[ -f "$(afk_state_file)" ] || exit 0

rm -f "$(afk_state_file)" "$(afk_marker_file)"
chronos remove "afk-resume-$AFK_SESSION_ID" >/dev/null 2>&1 || true
exit 0
```

Make executable: `chmod +x afk/scripts/session-end.sh`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bash afk/tests/test-session-end.sh`
Expected: `passed=6 failed=0`, exit 0.

- [ ] **Step 5: Run the full suite (all scripts now exist)**

Run: `bash afk/tests/run-tests.sh`
Expected: every test file reports `failed=0`; shellcheck reports no issues; exit 0.

- [ ] **Step 6: Commit**

```bash
git add afk/scripts/session-end.sh afk/tests/test-session-end.sh
git commit -m "feat(afk): session-end cleanup hook"
```

---

### Task 6: The /afk command

**Files:**
- Create: `afk/commands/afk.md`

**Interfaces:**
- Consumes: the `<!-- afk:arm -->` marker contract from Task 2 (if the UserPromptSubmit hook receives the expanded command body rather than the raw `/afk` text, the marker still arms it), and the arm hook's injected context (decision-log path, resume availability).

- [ ] **Step 1: Write `afk/commands/afk.md`**

```markdown
---
description: Go AFK — Claude continues autonomously, records decisions, and auto-resumes after a usage-limit reset
argument-hint: [instructions]
---

<!-- afk:arm -->

The user is now AFK (away from keyboard). They cannot answer questions until they return. A plugin hook has just armed AFK mode for this session and injected an "AFK mode armed" context note containing the decision-log path and whether tmux auto-resume is available.

Instructions from the user (may be empty):

$ARGUMENTS

Operate under the AFK contract until the user returns:

1. If instructions were given above, execute them. If they are empty, continue the work already in flight in this session.
2. Never ask the user anything. Where you would normally ask, use your best judgment, pick the most reasonable option, and keep moving.
3. Record every non-obvious decision — assumptions made, options rejected, anything that would normally have been a question — by appending a one-line "- <what>: <why>" bullet to the decision-log file named in the armed context, at the moment you decide (use Bash `echo '- ...' >> <log path>`).
4. Start your first response with exactly one status line reporting: AFK armed, and whether auto-resume after a usage-limit reset is available (warn once if the armed context says it is unavailable because the session is not inside tmux).
5. Keep working until the task is genuinely done or hard-blocked on something only the user can provide. If blocked, record why in the decision log and stop cleanly.

If the armed context note is missing from this conversation, say so in your status line ("AFK arming may have failed — hook context not found") and still follow rules 1–5.
```

- [ ] **Step 2: Sanity-check frontmatter parses**

Run: `head -5 afk/commands/afk.md`
Expected: frontmatter block with `description` and `argument-hint` exactly as above.

- [ ] **Step 3: Commit**

```bash
git add afk/commands/afk.md
git commit -m "feat(afk): /afk command with autonomous-work contract"
```

---

### Task 7: Marketplace registration

**Files:**
- Modify: `.claude-plugin/marketplace.json` (append to `plugins[]`)
- Modify: `README.md` (plugin table)

**Interfaces:**
- Consumes: plugin dir `./afk` from Task 1.

- [ ] **Step 1: Add the marketplace entry**

Append this object to the `plugins` array in `.claude-plugin/marketplace.json` (after the `visualize` entry):

```json
{
  "name": "afk",
  "description": "Go AFK — Claude continues autonomously, records decisions, and auto-resumes via tmux + chronos after a usage-limit reset.",
  "source": "./afk",
  "author": {
    "name": "droshima"
  }
}
```

- [ ] **Step 2: Validate**

Run: `jq -r '.plugins[].name' .claude-plugin/marketplace.json`
Expected: list ends with `afk`.

- [ ] **Step 3: Update the README plugin table**

Read `README.md`, find the plugins table, and add a row following the exact column format of the existing rows:

`| afk | Go AFK — Claude continues autonomously, records decisions, and auto-resumes via tmux + chronos after a usage-limit reset. |` (adjust columns to match the actual table shape — e.g. if rows carry a link or author column, mirror them).

- [ ] **Step 4: Commit**

```bash
git add .claude-plugin/marketplace.json README.md
git commit -m "feat(afk): register afk plugin in marketplace"
```

---

### Task 8: Manual end-to-end verification (spec assumptions)

No new files. This task verifies the two assumptions the spec flags, on the real machine. It requires a human at the terminal — coordinate with the user if running as a subagent.

- [ ] **Step 1: Verify hooks receive `/afk` (raw or expanded)**

In a tmux pane: `cd` to any scratch project, run `AFK_USAGE_THRESHOLD=1 AFK_STATE_DIR=$HOME/.claude/afk claude`, then type `/afk say hello and stop`.
Check: `ls ~/.claude/afk/` shows a `<session-id>.json` with `"pane"` set to the current pane id (`tmux display-message -p '#{pane_id}'` to compare). Either the raw-prefix or the body-marker path arming counts as PASS.
If NO state file appears: both delivery modes failed — record this in the decision log of the run and fall back per spec: add an explicit arm step to `afk/commands/afk.md` (a Bash instruction that pipes `{"session_id": "$CLAUDE_SESSION_ID", ...}` into `afk-prompt.sh`), after first confirming `echo $CLAUDE_SESSION_ID` is populated in the Bash tool.

- [ ] **Step 2: Verify scheduling fires at the 1% threshold**

In the same session, let Claude do one tool call (its first Bash/Read triggers PostToolUse; usage is certainly ≥1%).
Check: `chronos list` shows a job with id `afk-resume-<session-id>` scheduled near the current block's end (compare `npx -y ccusage@latest blocks --token-limit max --json | jq -r '.blocks[] | select(.isActive).endTime'`), and the state file now has `"scheduled": true`.

- [ ] **Step 3: Verify the resume keystroke**

Run the resume script directly against the live pane from another terminal:
`/Users/droshima/Documents/code/llms/dro-claude-marketplace/afk/scripts/resume-pane.sh <pane_id> test`
Expected: the sentinel `Continue working autonomously (afk-resume)` appears in the Claude prompt and submits; the session continues WITHOUT disarming (`<sid>.json` still exists, `scheduled` reset to `false`).

- [ ] **Step 4: Verify disarm-on-return**

Type any normal prompt (e.g. `status?`).
Check: state file deleted, `chronos list` no longer shows the job, and Claude's reply opens with an AFK summary if a decision log was written.

- [ ] **Step 5: Record results**

Append findings (PASS/FAIL per step, plus which arming path fired — raw prefix or marker) to `afk/docs/superpowers/specs/2026-08-01-afk-plugin-design.md` under a new `## Verification results` heading, and commit:

```bash
git add afk/docs/superpowers/specs/2026-08-01-afk-plugin-design.md
git commit -m "docs(afk): record e2e verification results"
```
