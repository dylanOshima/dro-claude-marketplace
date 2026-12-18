# AFK Plugin — Design Spec

**Date:** 2026-08-01
**Status:** Approved design, pending implementation plan

## Purpose

A Claude Code plugin, `afk`, that lets the user walk away while Claude keeps working. `/afk [instructions]` puts the session into autonomous mode (execute the instructions, or continue the in-flight work, without asking the user for input). While AFK is armed, plugin hooks watch the Claude usage limit; at ≥95% of the current 5-hour block they schedule a one-off job via the `chronos` CLI that, when the limit resets, sends a "continue" keystroke into the session's tmux pane so work resumes unattended.

## Decisions made during brainstorming

- **Usage source:** `ccusage` (`npx ccusage@latest blocks --active --token-limit max --json`) — provides both percent-of-block-used and the block's `endTime` (reset moment).
- **Hook arming:** hooks are dormant unless the session was armed via `/afk`. No always-on behavior.
- **tmux target:** auto-detected at arm time from `$TMUX_PANE` (pane ids like `%12` survive renames/moves). No config file.
- **No tmux:** `/afk` still arms and runs autonomously; auto-resume is unavailable and the user is warned once.
- **Disarm:** automatic on the user's return (any real prompt), plus session-scoped state so stale AFK can never leak into another session. The scheduled resume uses a sentinel prompt that does *not* disarm.
- **Decision log:** while AFK, Claude records every non-obvious decision to a per-session log; on the user's return, Claude opens with a summary of what happened.

## Architecture

New local plugin at `afk/` in the marketplace repo, registered in `.claude-plugin/marketplace.json` and the README table.

```
afk/
├── .claude-plugin/plugin.json
├── commands/afk.md          # the /afk slash command
├── hooks/hooks.json         # UserPromptSubmit, PostToolUse, Stop, SessionEnd
└── scripts/
    ├── afk-prompt.sh        # UserPromptSubmit: arm on /afk, disarm on real user prompt
    ├── check-usage.sh       # PostToolUse + Stop: ccusage check → chronos schedule
    └── resume-pane.sh       # run by chronos: send sentinel keystrokes to tmux pane
```

### State

Armed state: `~/.claude/afk/<session_id>.json`

```json
{
  "pane": "%12",            // or null when not in tmux
  "armed_at": "2026-08-01T14:02:11Z",
  "scheduled": false          // true once a chronos resume job exists
}
```

Decision log: `~/.claude/afk/<session_id>-decisions.md` (append-only, kept after disarm).

Every hook reads `session_id` from its stdin JSON and exits 0 immediately when no state file matches — zero cost in non-AFK sessions, and no cross-session leakage.

### Arming / disarming — `afk-prompt.sh` (UserPromptSubmit)

Inspect the submitted prompt:

1. **Starts with `/afk`** → arm: write the state file, capturing `$TMUX_PANE` (hooks inherit the pane's environment). Also inject `additionalContext` stating: AFK is armed, whether auto-resume is available (pane captured or not), and the absolute decision-log path — this is how Claude learns the session-scoped path, since only hooks receive the session id.
2. **Equals the sentinel** `Continue working autonomously (afk-resume)` → automated resume: stay armed; reset `scheduled` to `false` so a future limit hit can schedule again.
3. **Anything else** → the user is back: delete the state file, run `chronos remove afk-resume-<session_id>` to cancel any pending job, and (if a decision log exists) inject `additionalContext` telling Claude to open its next response with a summary of the work done while AFK and the decisions recorded in the log.

`SessionEnd` performs the same cleanup (state file + chronos job), so quitting Claude never leaves a job that would type into a bare shell. The decision log is never auto-deleted.

### Usage check — `check-usage.sh` (PostToolUse + Stop)

Runs on every PostToolUse, self-throttled to one real check per 5 minutes via a marker-file mtime; runs unthrottled on Stop (last chance before idling). When armed, `scheduled == false`, and `pane != null`:

1. Run `npx ccusage@latest blocks --active --token-limit max --json`; parse percent used and block `endTime` with `jq`.
2. If percent ≥ threshold (default 95, override with `AFK_USAGE_THRESHOLD` env var), run:
   `chronos add "<endTime + 2 min>" "<abs-scripts-dir>/resume-pane.sh <pane_id> <session_id>" --id afk-resume-<session_id> --source claude`
   where `<abs-scripts-dir>` is the script's own absolute directory (`$(cd "$(dirname "$0")" && pwd)`), so the scheduled command is valid regardless of cwd,
   then set `scheduled: true` in the state file (prevents double-booking; the chronos `--id` is a second layer of idempotency).
3. Sessions with `pane == null` skip scheduling entirely (the user was warned at arm time).

Failure policy: hooks never block or fail the session. Any error — ccusage unavailable, npx offline, chronos missing, unparseable JSON — exits 0 silently.

### Resume — `resume-pane.sh <pane_id> <session_id>`

Generalization of the user's `schedule-claude.sh`:

1. Verify the pane still exists via `tmux list-panes -a -F '#{pane_id}'`; exit silently if not.
2. `tmux send-keys -t <pane_id> -l 'Continue working autonomously (afk-resume)'` then `send-keys Enter`.

Chronos one-offs run through `at` (or a self-destructing cron pair), so the job cleans itself up after firing.

### The `/afk` command — `commands/afk.md`

Frontmatter: `description`, `argument-hint: [instructions]`. Body instructs Claude:

- If `$ARGUMENTS` is non-empty, execute those instructions; otherwise continue the in-flight work.
- Operate fully autonomously from this point: no clarifying questions; use best judgment; make reasonable assumptions and state them.
- **Record every non-obvious decision** — assumptions made, options rejected, anything that would normally have been a question — by appending a short "what & why" entry to the decision-log path provided by the arm hook's injected context, at the moment the decision is made.
- First, report one line from the hook-injected context: armed status, plus whether auto-resume is available (warn once if no tmux pane was captured).
- Keep working until done or genuinely blocked on something only the user can provide.

Arming itself is done deterministically by the UserPromptSubmit hook; the command never manages state.

## Error handling summary

| Failure | Behavior |
|---|---|
| Not in tmux at arm time | Arm anyway; warn; no scheduling ever happens |
| ccusage/npx/chronos unavailable | Hook exits 0 silently; AFK continues without auto-resume |
| Pane gone at fire time | resume-pane.sh exits without side effects |
| User returns before reset | Disarm cancels the chronos job |
| Session quits while scheduled | SessionEnd cancels the chronos job |
| Repeat 95% detections | `scheduled` flag + chronos `--id` prevent duplicate jobs |

## Testing

- PATH-shim mocks for `ccusage` (canned JSON), `chronos`, and `tmux`; feed hook scripts fake stdin JSON.
- Assert: state-file lifecycle (arm → scheduled → disarm), sentinel keeps armed + resets `scheduled`, throttle behavior, idempotent scheduling, cleanup paths (disarm + SessionEnd), silent-failure policy.
- `shellcheck` clean on all scripts.
- One manual end-to-end pass with real tmux + chronos (short-fuse job) before release.

## Assumptions to verify first during implementation

1. **UserPromptSubmit receives raw `/afk ...` text** for plugin slash commands. Fallback if false: the command body runs an explicit `afk-arm.sh` helper; nothing else changes.
2. **ccusage block `endTime`** is a usable reset moment and `--token-limit max` yields a sane percent. Fallback: compute percent from block token totals against a configured limit.

## Verification results (2026-08-01, first e2e round)

- **Assumption 1 was WRONG in both anticipated forms.** UserPromptSubmit does fire for plugin slash commands, but `.prompt` is neither the raw `/afk ...` text nor the expanded body. Observed shapes (evidence: session transcript + a stdin-dumping probe hook):
  - interactive: a command envelope `<command-message>afk:afk</command-message>\n<command-name>/afk:afk</command-name>\n<command-args>...</command-args>`
  - headless (`claude -p`): the namespaced raw form `/afk:afk <args>`
  - The `<!-- afk:arm -->` body marker never transits the hook (expansion happens after it).
  Fixed by matching all three shapes in afk-prompt.sh (exact `<command-name>` tag match, so `/afkantics` envelopes cannot over-match; `<command-args>off</command-args>` handles the off variant).
- **Assumption 2 (ccusage) held**: `blocks --token-limit max --json` provides `tokenLimitStatus.limit` and block `endTime`; `percentUsed` confirmed projection-based and unused.
- **Second e2e round (same day):** arming confirmed live (status line + state file with pane id). Two more findings, both fixed:
  - `chronos add "now + N minutes"` was never valid — chronos parses one-off schedules itself via chrono-english (US dialect) and rejects relative forms before anything reaches `at`. Fixed: schedule the absolute local time `YYYY-MM-DD HH:MM` computed from the block's reset epoch + 2 min.
  - On macOS with atrun disabled (the default), chronos falls back to a self-destructing **cron pair** (`afk-resume-<sid>` + `afk-resume-<sid>-cleanup`). Disarm/session-end now remove both ids; an orphaned cleanup entry would otherwise re-fire yearly.
  - Full schedule path verified live: armed state + Stop event + threshold 1 → real chronos cron-fallback jobs created at reset+2min, `scheduled: true`; disarm removes both entries.
  - Test-methodology note: any real prompt (e.g. asking the weather) disarms AFK by design and cancels the pending job — check `chronos list` *before* typing anything into the armed session.
- **Confirmed live:** session exit → SessionEnd cleanup (state file removed, scheduled resume job cancelled, decision log kept).
- **Environment upgrade (same day):** atrun enabled on the machine; two latent chronos bugs fixed (atrun detection via system domain, `at -t` operand for BSD `at`) — auto-resume jobs are now true `at` one-offs; the cron-pair fallback remains for machines without atrun.
- Remaining e2e steps (live resume keystroke into the pane, disarm-on-return with decision-log summary) pending final user pass.

## Out of scope (YAGNI)

- Headless resume (`claude -p --resume`) for non-tmux sessions.
- External watcher daemons / recurring chronos jobs.
- Configurable tmux targets.
- Multi-session AFK coordination.
