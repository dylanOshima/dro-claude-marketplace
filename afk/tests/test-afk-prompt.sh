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

# --- sentinel substring mid-sentence: not an exact match, disarms ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s3b.json"
out="$(stdin_json s3b UserPromptSubmit "by the way, $SENTINEL, but also check the logs" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "sentinel substring disarms (state removed)" "$AFK_STATE_DIR/s3b.json"
assert_contains "sentinel substring cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s3b"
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
assert_contains "disarm cancels cron-fallback cleanup job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s4-cleanup"
assert_contains "disarm asks for summary" "$out" "s4-decisions.md"
teardown_env

# --- real prompt, never armed: silent no-op ---
setup_env
out="$(stdin_json s5 UserPromptSubmit "hello" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_eq "unarmed no-op emits nothing" "" "$out"
assert_not_contains "unarmed no-op calls nothing" "$(cat "$MOCK_LOG")" "chronos"
teardown_env

# --- /afk off: armed with decision log ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s6.json"
touch "$AFK_STATE_DIR/s6.lastcheck"
echo "- decision A" > "$AFK_STATE_DIR/s6-decisions.md"
out="$(stdin_json s6 UserPromptSubmit "/afk off" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "/afk off removes state" "$AFK_STATE_DIR/s6.json"
assert_file_absent "/afk off removes marker" "$AFK_STATE_DIR/s6.lastcheck"
assert_file_exists "/afk off keeps decision log" "$AFK_STATE_DIR/s6-decisions.md"
assert_contains "/afk off cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s6"
assert_contains "/afk off asks for summary" "$out" "s6-decisions.md"
teardown_env

# --- /afk off: unarmed (silent no-op) ---
setup_env
out="$(stdin_json s7 UserPromptSubmit "/afk off" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_eq "/afk off unarmed emits nothing" "" "$out"
assert_not_contains "/afk off unarmed calls nothing" "$(cat "$MOCK_LOG")" "chronos"
teardown_env

# --- "/afk off" must match by word, not prefix: "/afk offload..." arms ---
setup_env
out="$(stdin_json s8 UserPromptSubmit '/afk offload the queue work' | env -u TMUX_PANE bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "offload arms (does not disarm)" "$AFK_STATE_DIR/s8.json"
assert_contains "offload reports armed" "$out" "auto-resume"
teardown_env

# --- "/afk" must match by word, not prefix: "/afkfoo" is a normal prompt ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s9.json"
touch "$AFK_STATE_DIR/s9.lastcheck"
out="$(stdin_json s9 UserPromptSubmit "/afkfoo" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "/afkfoo disarms armed session" "$AFK_STATE_DIR/s9.json"
assert_file_absent "/afkfoo removes marker" "$AFK_STATE_DIR/s9.lastcheck"
assert_contains "/afkfoo cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s9"
teardown_env

# --- namespaced raw form: "/afk:afk <args>" arms (headless -p delivery) ---
setup_env
out="$(stdin_json s10 UserPromptSubmit '/afk:afk say hello and stop' | TMUX_PANE=%7 bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "namespaced raw arms" "$AFK_STATE_DIR/s10.json"
assert_eq "namespaced raw stores pane" "%7" "$(jq -r .pane "$AFK_STATE_DIR/s10.json")"
assert_contains "namespaced raw announces context" "$out" "additionalContext"
teardown_env

# --- namespaced raw off: "/afk:afk off" disarms with summary ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s11.json"
echo "- decision B" > "$AFK_STATE_DIR/s11-decisions.md"
out="$(stdin_json s11 UserPromptSubmit "/afk:afk off" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "namespaced off removes state" "$AFK_STATE_DIR/s11.json"
assert_contains "namespaced off cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s11"
assert_contains "namespaced off asks for summary" "$out" "s11-decisions.md"
teardown_env

# --- interactive envelope form arms (what UserPromptSubmit sees for slash commands) ---
setup_env
envelope=$'<command-message>afk:afk</command-message>\n<command-name>/afk:afk</command-name>\n<command-args>Say hi then stop.</command-args>'
out="$(stdin_json s12 UserPromptSubmit "$envelope" | TMUX_PANE=%9 bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_exists "envelope arms" "$AFK_STATE_DIR/s12.json"
assert_eq "envelope stores pane" "%9" "$(jq -r .pane "$AFK_STATE_DIR/s12.json")"
assert_contains "envelope announces context" "$out" "additionalContext"
teardown_env

# --- envelope with args exactly "off" disarms with summary ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s13.json"
echo "- decision C" > "$AFK_STATE_DIR/s13-decisions.md"
envelope_off=$'<command-message>afk:afk</command-message>\n<command-name>/afk:afk</command-name>\n<command-args>off</command-args>'
out="$(stdin_json s13 UserPromptSubmit "$envelope_off" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "envelope off removes state" "$AFK_STATE_DIR/s13.json"
assert_contains "envelope off cancels chronos job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s13"
assert_contains "envelope off asks for summary" "$out" "s13-decisions.md"
teardown_env

# --- envelope for a different command must NOT arm (catch-all disarm) ---
setup_env
jq -n '{pane: "%5", armed_at: "x", scheduled: true}' > "$AFK_STATE_DIR/s14.json"
other=$'<command-message>afkantics:afkantics</command-message>\n<command-name>/afkantics</command-name>\n<command-args>go</command-args>'
out="$(stdin_json s14 UserPromptSubmit "$other" | bash "$SCRIPTS_DIR/afk-prompt.sh")"
assert_file_absent "other command envelope disarms" "$AFK_STATE_DIR/s14.json"
assert_contains "other command envelope cancels job" "$(cat "$MOCK_LOG")" "chronos remove afk-resume-s14"
teardown_env

report
