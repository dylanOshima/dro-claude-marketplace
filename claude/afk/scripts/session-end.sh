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
# Also the cron-fallback cleanup pair (see afk-prompt.sh disarm()).
chronos remove "afk-resume-$AFK_SESSION_ID-cleanup" >/dev/null 2>&1 || true
exit 0
