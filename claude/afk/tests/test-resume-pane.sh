#!/usr/bin/env bash
# Tests for scripts/resume-pane.sh (runs from a chronos/at job).
set -u
# shellcheck disable=SC1091
. "$(dirname "$0")/helpers.sh"

SENTINEL="Continue working autonomously (afk-resume)"

# --- armed state present + pane exists: sends sentinel + Enter ---
setup_env
export MOCK_PANES=$'%3\n%12'
jq -n '{pane: "%12", armed_at: "x", scheduled: false}' > "$AFK_STATE_DIR/s1.json"
bash "$SCRIPTS_DIR/resume-pane.sh" %12 s1
log_content="$(cat "$MOCK_LOG")"
assert_contains "verifies pane list" "$log_content" "tmux list-panes -a -F"
assert_contains "sends literal sentinel" "$log_content" "tmux send-keys -t %12 -l $SENTINEL"
assert_contains "sends Enter" "$log_content" "tmux send-keys -t %12 Enter"
teardown_env

# --- armed state absent: no send-keys, exit 0 (disarm/crash race guard) ---
setup_env
export MOCK_PANES=$'%3\n%12'
bash "$SCRIPTS_DIR/resume-pane.sh" %12 s1
rc=$?
assert_eq "missing state exits 0" "0" "$rc"
assert_not_contains "missing state sends nothing" "$(cat "$MOCK_LOG")" "send-keys"
teardown_env

# --- pane gone (state present): no keystrokes, exit 0 ---
setup_env
export MOCK_PANES="%3"
jq -n '{pane: "%12", armed_at: "x", scheduled: false}' > "$AFK_STATE_DIR/s1.json"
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
