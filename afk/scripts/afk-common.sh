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
