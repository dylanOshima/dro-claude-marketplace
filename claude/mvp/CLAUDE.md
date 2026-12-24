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
  parallel task-executors in isolated worktrees; visual tasks go to Codex when available) → full-suite verification →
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

- Claude Code and Codex get no session hook. Other harness adapters still inject
  `skills/using-mvp/SKILL.md`, so keep that path and the frontmatter `name: using-mvp`.
- Skill cross-references use the `mvp:` namespace. Artifact locations are configurable via
  `.claude/mvp.local.md` (`artifacts_dir`, default `docs/mvp`); `configuring-mvp` documents every
  setting and default. Never ask the user to configure anything. Agents receive absolute paths.
- Write for a capable model: state the goal, the constraint and the reason. No red-flags tables,
  capitalised commands or step scripts for things the model does well unprompted. Add a rule only
  after seeing a repeated mistake.
- Skill descriptions say when a skill helps, and when it does not.
- After adding/removing skills or agents, update `PLUGIN-MAP.md` and `plugin-map.html`, and the
  marketplace registry at the repo root.
