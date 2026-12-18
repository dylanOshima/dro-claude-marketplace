# mvp — Contributor Guidelines

mvp is a personal fork of [obra/superpowers](https://github.com/obra/superpowers) v6.3.0 (MIT)
with [pool-party](https://github.com/dylanOshima/pool-party)'s parallel agent swarm merged in as
the implementation engine. It lives in the dylanoshimas-skills marketplace
(`dro-claude-marketplace`). Do not open PRs against upstream superpowers from this fork —
upstream explicitly rejects fork-specific changes.

## Design intent

Prototype speed with just enough discipline:

- **The fast flow:** `brainstorming` → `task-breakdown` (spec becomes tasks appended to the
  growing, project-wide `docs/mvp/tasks.jsonl`) → `executing-tasks` (orchestrator + up to 5
  parallel task-executors in isolated worktrees) → full-suite verification →
  `finishing-a-development-branch`.
- **The task file is the plan.** Each task line carries: file-wide sequential `id`, `feature`
  slug, `goal`, verifiable `success_criteria`, `status`, `dependencies`, `resources`. Append-only
  across features; it doubles as resume state and project history. Schema:
  `skills/task-breakdown/references/task-schema.md`.
- **No code review skills.** Per-task gating is the task's verified success criteria (plus
  subagent-driven-development's internal task review when used); there is no
  requesting/receiving-code-review and no final review pass.
- **Sequential fallback:** `subagent-driven-development` burns through a task list in-session
  when tasks are coupled; `writing-plans` exists only as an explicit opt-in for document-style
  plans. `executing-plans` was removed.
- **Skill authoring:** use Anthropic's plugin-dev skills; superpowers' `writing-skills` was
  removed from this fork.

## Editing rules

- The SessionStart hook (`hooks/session-start`) injects `skills/using-mvp/SKILL.md` — keep that
  path and the skill's frontmatter `name: using-mvp` in sync.
- Skill cross-references use the `mvp:` namespace. Artifact locations are configurable via
  `.claude/mvp.local.md` (`artifacts_dir`, default `docs/mvp`) — the `configuring-mvp` skill owns
  the one-time setup ask and the resolution procedure; skills resolve paths through it and agents
  receive absolute paths in their prompts.
- Keep upstream's eval-tuned voice in inherited skills (red-flags tables, "your human partner")
  unless there's a deliberate reason to change it.
- After adding/removing skills or agents, update `PLUGIN-MAP.md` and `plugin-map.html`, and the
  marketplace registry at the repo root.
