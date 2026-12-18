#!/usr/bin/env bash
# Runs from a chronos/at job (NOT a Claude hook): types the AFK resume
# sentinel into the recorded tmux pane, if it still exists.
# Usage: resume-pane.sh <pane_id> <session_id>
# Deliberately does NOT source afk-common.sh: at(1) jobs run with a
# minimal environment, so the state-dir default is duplicated inline.
set -u

pane="${1:-}"
[ -n "$pane" ] || exit 0

sid="${2:-}"
AFK_STATE_DIR="${AFK_STATE_DIR:-$HOME/.claude/afk}"
# If a session_id was given, only proceed while that session is still
# armed. This closes two races: a disarm landing while check-usage's
# slow ccusage call is in flight, and a crashed session where
# SessionEnd never fired to cancel the scheduled resume job.
if [ -n "$sid" ] && [ ! -f "$AFK_STATE_DIR/$sid.json" ]; then
  exit 0
fi

SENTINEL="Continue working autonomously (afk-resume)"

# at(1) jobs run with a minimal PATH; fall back to the Homebrew tmux.
TMUX_BIN="$(command -v tmux || true)"
[ -n "$TMUX_BIN" ] || TMUX_BIN="/opt/homebrew/bin/tmux"
[ -x "$TMUX_BIN" ] || exit 0

"$TMUX_BIN" list-panes -a -F '#{pane_id}' 2>/dev/null | grep -qx -- "$pane" || exit 0
"$TMUX_BIN" send-keys -t "$pane" -l "$SENTINEL"
"$TMUX_BIN" send-keys -t "$pane" Enter
exit 0
