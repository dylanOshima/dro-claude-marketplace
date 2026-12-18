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
  # shellcheck disable=SC2034  # consumed by scripts that source this file
  AFK_HOOK_EVENT="$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)"
  # shellcheck disable=SC2034  # consumed by scripts that source this file
  AFK_PROMPT="$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null)"
  # A session_id is embedded raw in state-file paths and in command
  # strings handed to chronos/at by callers. Reject anything that isn't
  # a plain token so a hostile sid can never reach either. Every hook
  # already exits when AFK_SESSION_ID is empty, so this is a silent no-op.
  [[ -z "$AFK_SESSION_ID" || "$AFK_SESSION_ID" =~ ^[A-Za-z0-9_-]+$ ]] || AFK_SESSION_ID=""
}

afk_state_file() { printf '%s/%s.json' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
afk_marker_file() { printf '%s/%s.lastcheck' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
afk_log_file() { printf '%s/%s-decisions.md' "$AFK_STATE_DIR" "$AFK_SESSION_ID"; }
