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
# Validate before ever building a command string for chronos/at: pane and
# sid are embedded in that string below, so a hostile value must never
# reach it. Fail silently — never fail the session.
[[ "$pane" =~ ^%[0-9]+$ ]] || exit 0
[[ "$AFK_SESSION_ID" =~ ^[A-Za-z0-9_-]+$ ]] || exit 0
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

# Validate both total and limit are non-empty integers to prevent arithmetic errors
case "$total" in ''|*[!0-9]*) exit 0 ;; esac
case "$limit" in ''|*[!0-9]*) exit 0 ;; esac
[ "$limit" -gt 0 ] 2>/dev/null || exit 0

# Current usage percent. ccusage's own percentUsed is projection-based
# (can exceed 100 mid-block), so it must not be used here.
pct=$(( total * 100 / limit ))
[ "$pct" -ge "$THRESHOLD" ] || exit 0

# Schedule for the block's reset moment +2 minutes of slack, as an absolute
# local "YYYY-MM-DD HH:MM" — the only reliably parsed one-off format
# (chronos parses schedules itself via chrono-english; relative forms like
# "now + N minutes" or "in N minutes" are rejected before reaching at(1)).
now_epoch="$(date +%s)"
target=$(( now_epoch + 120 ))
if [ -n "$end" ]; then
  ts="${end%Z}"
  ts="${ts%.*}"
  end_epoch="$(date -j -u -f '%Y-%m-%dT%H:%M:%S' "$ts" +%s 2>/dev/null || echo 0)"
  if [ "$end_epoch" -gt "$now_epoch" ]; then
    target=$(( end_epoch + 120 ))
  fi
fi
at_time="$(date -r "$target" '+%Y-%m-%d %H:%M' 2>/dev/null)" || exit 0
[ -n "$at_time" ] || exit 0

chronos add "$at_time" \
  "\"$SCRIPT_DIR/resume-pane.sh\" $pane $AFK_SESSION_ID" \
  --id "afk-resume-$AFK_SESSION_ID" --source claude --force \
  >/dev/null 2>&1 || exit 0

tmp="$state.tmp"
if jq '.scheduled = true' "$state" > "$tmp"; then
  mv "$tmp" "$state"
else
  rm -f "$tmp"
fi
exit 0
