#!/usr/bin/env bash
# Runs from a chronos/at job (NOT a Claude hook): types the AFK resume
# sentinel into the recorded tmux pane, if it still exists.
# Usage: resume-pane.sh <pane_id> <session_id>
set -u

pane="${1:-}"
[ -n "$pane" ] || exit 0

SENTINEL="Continue working autonomously (afk-resume)"

# at(1) jobs run with a minimal PATH; fall back to the Homebrew tmux.
TMUX_BIN="$(command -v tmux || true)"
[ -n "$TMUX_BIN" ] || TMUX_BIN="/opt/homebrew/bin/tmux"
[ -x "$TMUX_BIN" ] || exit 0

"$TMUX_BIN" list-panes -a -F '#{pane_id}' 2>/dev/null | grep -qx -- "$pane" || exit 0
"$TMUX_BIN" send-keys -t "$pane" -l "$SENTINEL"
"$TMUX_BIN" send-keys -t "$pane" Enter
exit 0
