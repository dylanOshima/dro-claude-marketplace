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
  # chronos' cron fallback (macOS atrun disabled) creates a paired cleanup
  # job; orphaned, its yearly cron line would re-fire — remove it too.
  chronos remove "afk-resume-$AFK_SESSION_ID-cleanup" >/dev/null 2>&1 || true
}

disarm_with_summary() {
  [ -f "$state" ] || exit 0
  disarm
  if [ -s "$log" ]; then
    jq -n --arg ctx "The user has returned from AFK. Read $log and begin your next reply with a concise summary of the work completed while AFK and the decisions recorded there." \
      '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $ctx}}'
  fi
  exit 0
}

arm() {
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
}

# The /afk command reaches this hook in one of three shapes:
#   raw text          "/afk <args>"        (and "/afk:afk <args>" from headless -p)
#   command envelope  "<command-message>…<command-name>/afk:afk</command-name><command-args>…"
#   expanded body     contains the "<!-- afk:arm -->" marker
case "$AFK_PROMPT" in
  "/afk off" | "/afk off "* | "/afk:afk off" | "/afk:afk off "*)
    disarm_with_summary
    ;;
  *"<command-name>/afk</command-name>"* | *"<command-name>/afk:afk</command-name>"*)
    case "$AFK_PROMPT" in
      *"<command-args>off</command-args>"*) disarm_with_summary ;;
      *) arm ;;
    esac
    ;;
  "/afk" | "/afk "* | "/afk:afk" | "/afk:afk "* | *"<!-- afk:arm -->"*)
    arm
    ;;
  "$AFK_SENTINEL")
    [ -f "$state" ] || exit 0
    tmp="$state.tmp"
    if jq '.scheduled = false' "$state" > "$tmp"; then
      mv "$tmp" "$state"
    else
      rm -f "$tmp"
    fi
    exit 0
    ;;
  *)
    disarm_with_summary
    ;;
esac
