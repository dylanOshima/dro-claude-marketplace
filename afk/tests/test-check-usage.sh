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
canonical_scripts_dir="$(cd "$SCRIPTS_DIR" && pwd)"
# chronos one-offs only parse absolute times (chrono-english); the fixture's
# endTime 2099-01-01T05:00:00Z + 2min slack, rendered in local time.
expected_at="$(date -r $(( $(date -j -u -f '%Y-%m-%dT%H:%M:%S' '2099-01-01T05:00:00' +%s) + 120 )) '+%Y-%m-%d %H:%M')"
assert_contains "schedules via chronos at absolute local time" "$log_content" "chronos add $expected_at "
assert_contains "targets resume-pane with quoted script path" "$log_content" "resume-pane.sh\" %7 n4"
assert_contains "quotes wrap the full script path" "$log_content" "\"$canonical_scripts_dir/resume-pane.sh\""
assert_contains "idempotent job id" "$log_content" "--id afk-resume-n4"
assert_contains "attributed to claude" "$log_content" "--source claude"
assert_eq "flips scheduled flag" "true" "$(jq -r .scheduled "$AFK_STATE_DIR/n4.json")"
teardown_env

# --- hostile pane: fails validation, never schedules ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
arm n4b '"evil; rm"' false
stdin_json n4b PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
rc=$?
assert_eq "hostile pane exits 0" "0" "$rc"
assert_not_contains "hostile pane never schedules" "$(cat "$MOCK_LOG")" "chronos add"
assert_eq "hostile pane stays unscheduled" "false" "$(jq -r .scheduled "$AFK_STATE_DIR/n4b.json")"
teardown_env

# --- hostile session_id: afk_read_stdin sanitizes it away before any check ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-over.json"
stdin_json 'evil; rm -rf /' PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
rc=$?
assert_eq "hostile sid exits 0" "0" "$rc"
assert_eq "hostile sid never calls anything" "" "$(cat "$MOCK_LOG")"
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

# --- malformed totalTokens (float): silent no-op, exits 0 ---
setup_env
export MOCK_CCUSAGE_FIXTURE="$FIXTURES_DIR/ccusage-malformed.json"
arm n9 '"%7"' false
stdin_json n9 PostToolUse | bash "$SCRIPTS_DIR/check-usage.sh"
rc=$?
assert_eq "malformed totalTokens exits 0" "0" "$rc"
assert_not_contains "malformed never schedules" "$(cat "$MOCK_LOG")" "chronos add"
teardown_env

report
