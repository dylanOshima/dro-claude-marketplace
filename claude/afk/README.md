# afk

Go AFK (away from keyboard) and let Claude Code keep working: `/afk` arms a
session to continue autonomously, records every non-obvious decision to a
per-session log, and — if it hits a usage-limit block — schedules an
automatic resume once the block resets so work picks back up without you
needing to be there to type anything.

## Requirements

- macOS, using BSD `date` and `stat` (the scripts are not portable to GNU
  coreutils/Linux as written)
- `tmux` (auto-resume types into a recorded tmux pane)
- `jq`
- `chronos` CLI on `PATH` (schedules the resume job)
- `npx` (runs `ccusage` to read the current usage block)

Auto-resume after a usage-limit reset only works when the session is
running inside a `tmux` pane; outside tmux, AFK still arms and records
decisions, but nothing can type the resume prompt back in for you.
