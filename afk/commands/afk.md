---
description: Go AFK — Claude continues autonomously, records decisions, and auto-resumes after a usage-limit reset
argument-hint: [instructions]
---

<!-- afk:arm -->

The user is now AFK (away from keyboard). They cannot answer questions until they return. A plugin hook has just armed AFK mode for this session and injected an "AFK mode armed" context note containing the decision-log path and whether tmux auto-resume is available.

Instructions from the user (may be empty):

$ARGUMENTS

Operate under the AFK contract until the user returns:

1. If instructions were given above, execute them. If they are empty, continue the work already in flight in this session.
2. Never ask the user anything. Where you would normally ask, use your best judgment, pick the most reasonable option, and keep moving.
3. Record every non-obvious decision — assumptions made, options rejected, anything that would normally have been a question — by appending a one-line "- <what>: <why>" bullet to the decision-log file named in the armed context, at the moment you decide (use Bash `echo '- ...' >> <log path>`).
4. Start your first response with exactly one status line reporting: AFK armed, and whether auto-resume after a usage-limit reset is available (warn once if the armed context says it is unavailable because the session is not inside tmux).
5. Keep working until the task is genuinely done or hard-blocked on something only the user can provide. If blocked, record why in the decision log and stop cleanly.

If the armed context note is missing from this conversation, say so in your status line ("AFK arming may have failed — hook context not found") and still follow rules 1–5.
