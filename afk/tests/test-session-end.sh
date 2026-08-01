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
assert_contains "cancels cron-fallback cleanup job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-e1-cleanup"
teardown_env

# --- unarmed session ends: silent no-op ---
setup_env
stdin_json e2 SessionEnd | bash "$SCRIPTS_DIR/session-end.sh"
rc=$?
assert_eq "unarmed exits 0" "0" "$rc"
assert_not_contains "unarmed calls nothing" "$(cat "$MOCK_LOG")" "chronos"
teardown_env

report
