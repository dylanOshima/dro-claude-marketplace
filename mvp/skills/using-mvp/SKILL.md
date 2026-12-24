---
name: using-mvp
description: Overview of how the mvp skills fit together. Use when it is unclear which mvp skill suits a piece of work, or when asked how mvp works.
---

# Using mvp

mvp takes a feature from idea to merged branch while keeping the main conversation small: agree the design, split it into tasks, and let subagents deliver them.

| Situation | Skill |
|---|---|
| The design is open, or the change is large | `mvp:brainstorming` |
| An agreed design needs splitting into tasks | `mvp:task-breakdown` |
| Tasks exist and need delivering or resuming | `mvp:executing-tasks` |
| Several independent questions, failures or edits | `mvp:dispatching-parallel-agents` |
| Tasks are tightly coupled and must run in order | `mvp:subagent-driven-development` |
| The cause of a bug is not obvious | `mvp:systematic-debugging` |
| Changing logic that a test can pin down | `mvp:test-driven-development` |
| Merging, opening a PR, or cleaning up a branch | `mvp:finishing-a-development-branch` |

Skills are tools, not required steps. Use one when it helps with this task; for small, clear work, just do the work. The user's instructions always win over a skill.

If you were dispatched as a subagent, do the task you were given and ignore this overview.

## Harness notes

Skills name actions, not tools. Use your harness's own tool for each, and read its reference if there is one:

- Codex: `references/codex-tools.md`
- Pi: `references/pi-tools.md`
- Antigravity: `references/antigravity-tools.md`
- Hermes Agent: `references/hermes-tools.md`
