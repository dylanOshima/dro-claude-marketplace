# mvp Plugin Map

> Fork of [obra/superpowers](https://github.com/obra/superpowers) v6.3.0 (MIT, by Jesse Vincent / Prime Radiant)
> with [pool-party](https://github.com/dylanOshima/pool-party)'s parallel agent swarm merged in as the implementation engine,
> trimmed for prototype speed. This document maps every skill, agent, feature, and workflow.

## What it is

A fast-flow software development methodology: superpowers' discipline (brainstorming, TDD,
verification) with pool-party's parallel task delivery replacing document-plan execution, and
the code-review layer removed — per-task quality gating is each task's verified success
criteria. After a spec is brainstormed and approved, it is converted into small verifiable
tasks appended to a **growing, project-wide `docs/mvp/tasks.jsonl`** — each task carrying its
completion criteria, resources, and the feature it belongs to — and an orchestrator drives
subagents to deliver them in parallel worktrees.

## The core loop (the "fast flow")

```
idea → brainstorming (spec, docs/mvp/specs/)
     → using-git-worktrees (isolated worktree BEFORE task generation)
     → task-breakdown (append tasks to docs/mvp/tasks.jsonl, tagged by feature)
     → executing-tasks (orchestrator + parallel task-executors in worktrees)
         ↳ per task: TDD + verified completion criteria; merge-resolver on conflicts
     → full-suite verification
     → finishing-a-development-branch (merge / PR / keep / discard + cleanup)
```

- Small/bounded tasks skip the task file: brainstorm → implement directly with TDD.
- Coupled task lists: `subagent-driven-development` burns through them sequentially in-session
  (fresh implementer subagent per task, internal task review, final full-suite verification).
- `writing-plans` remains only as an explicit opt-in for document-style plans.

## The task file

`<artifacts_dir>/tasks.jsonl` (default `docs/mvp/tasks.jsonl`; location configurable via `.claude/mvp.local.md` — see configuring-mvp) — one JSON object per line, growing across the project's lifetime:

```json
{"id": "T014", "feature": "user-authentication-jwt",
 "goal": "Add POST /api/login endpoint that returns a signed JWT",
 "success_criteria": "pytest tests/api/test_login.py::test_login_returns_jwt passes",
 "status": "open", "dependencies": ["T012"],
 "resources": ["src/api/auth/", "docs/mvp/specs/2026-08-24-user-auth-design.md#Proposed-Approach"]}
```

- IDs are file-wide and sequential across features; existing lines are never rewritten. Breakdown
  happens inside a worktree, so concurrent sessions generating tasks append to their own copies;
  append-append merge conflicts resolve mechanically (keep both, renumber the later feature's IDs).
- `feature` groups tasks; the orchestrator scopes each run to one feature.
- `complexity` (`low`/`medium`/`high`, default `medium`) picks the executor's model — defaults
  `haiku`/`sonnet`/session model, configurable via the `models` map in `.claude/mvp.local.md`;
  the orchestrator escalates one tier when re-dispatching a stuck or failed task.
- Statuses: `open` / `in_progress` / `closed` / `blocked`. Executors append newly discovered
  tasks; the file doubles as durable, resumable state and project history.
- Full schema: `skills/task-breakdown/references/task-schema.md`.

## Architecture

| Component | Location | Purpose |
|-----------|----------|---------|
| Skills library | `skills/` (14 skills) | The methodology |
| Agents (from pool-party) | `agents/` — orchestrator, task-executor, merge-resolver | The parallel implementation engine |
| SessionStart hook | `hooks/hooks.json` → `hooks/session-start` | Injects the `using-mvp` bootstrap so skills auto-trigger |
| Engine scripts | `scripts/check-git.sh`, `scripts/display-dag.py`, `scripts/merge-worktree.sh` | Git preflight, ASCII DAG rendering, worktree merging. `merge-worktree.sh` takes the integration worktree as a required third argument and runs every git command with `git -C` — it must never inherit the caller's cwd, or task branches merge into the default branch (regression-tested in `tests/merge-worktree/`) |
| Multi-harness adapters | `.codex-plugin/`, `.cursor-plugin/`, etc. (upstream) | Superpowers skills run on 14 harnesses; the mvp swarm agents are Claude Code-specific |
| Tests | `tests/` | Plugin infra tests (bootstrap paths updated to `using-mvp`) |

## Skills (14)

### Fast flow (default path)
- **using-mvp** — the bootstrap (renamed from using-superpowers): invoke relevant skills before any response; red-flags table against rationalizing skips; routes "build X" → brainstorming → task-breakdown → executing-tasks.
- **brainstorming** — Socratic design refinement; saves spec to `docs/mvp/specs/`; hands off to task-breakdown.
- **task-breakdown** *(from pool-party)* — converts the approved spec into minimal-scope tasks with verifiable completion criteria and self-contained resources, appended to the growing tasks.jsonl; DAG displayed for confirmation.
- **executing-tasks** *(from pool-party)* — preflight (git check, isolated branch, scope summary) then launches the orchestrator; finishes with full-suite verification and the branch decision gate.

### Process / collaboration
- **configuring-mvp** *(new)* — owns the per-project config `.claude/mvp.local.md` (`artifacts_dir`, default `docs/mvp`): a one-time setup flow asks the user where specs, plans, and tasks.jsonl should live (repo default or custom/absolute path), then every writing skill resolves paths through it. Agents get absolute paths in their prompts and never read the config.
- **subagent-driven-development** — sequential task-burner: fresh implementer subagent per task from tasks.jsonl (or a plan doc), internal spec+quality task review, final full-suite verification. Use when tasks are coupled; the swarm wins on independent DAGs.
- **writing-plans** *(opt-in)* — document-style implementation plans for deep design work.
- **using-git-worktrees** — isolated workspace + clean test baseline.
- **finishing-a-development-branch** — merge / PR / keep / discard; "merge", "wrap up" or "clean up" also deletes the branch (local + remote), the worktree and session temp files.
- **dispatching-parallel-agents** — general pattern for independent parallel work.

### Quality gates
- **test-driven-development** — RED-GREEN-REFACTOR; code before tests gets deleted. Enforced inside every task-executor.
- **verification-before-completion** — evidence before claims, always; the fast flow's final gate.
- **bug-bash** *(manual trigger only)* — browser-flow stress test for web apps (requires Playwright + Chromium): flow audit from code, isolated second-server rig, one Chromium suite per flow, seeded random walk with invariants, API fuzz (no 5xx, no state change). Confirmed bugs are appended to tasks.jsonl as a `bug-bash-YYYY-MM-DD` feature with failing-test success criteria; never auto-invokes — the agent may suggest it once after new UI ships. From the ai-brain runbook `3-resources/testing/browser-flow-stress-test`.

### Debugging
- **systematic-debugging** — 4-phase root-cause process (+ bundled techniques and `find-polluter.sh`).

## Removed from upstream superpowers

| Skill | Why |
|-------|-----|
| `requesting-code-review`, `receiving-code-review` | mvp is prototype-speed; quality gating is verified task success criteria, not review passes |
| `executing-plans` | subagent-driven-development is the sequential executor; executing-tasks the parallel one |
| `writing-skills` | Skill authoring uses Anthropic's plugin-dev skills instead |
| `using-superpowers` | Renamed to `using-mvp` (hook and adapters updated) |

## Agents (3, from pool-party)

- **orchestrator** — reads tasks.jsonl, scopes to one feature, validates the DAG, then loops: assign ready tasks (≤5 concurrent) → merge completed worktrees → resolve conflicts → surface stuck agents → nudge inactive ones. Appends executor-discovered tasks under the same feature.
- **task-executor** — delivers one task in an isolated worktree using mvp TDD and verification skills; verifies the completion criteria before committing; signals completion (or stuck) via Claude Task metadata, including follow-up tasks discovered.
- **merge-resolver** — attempts semantic resolution of merge conflicts between parallel task branches; escalates when judgment is needed.

## Workflows

1. **Feature delivery (fast flow)** — brainstorm → task-breakdown → executing-tasks → verify → finish branch. The default.
2. **Resume** — tasks.jsonl is durable state: re-invoke executing-tasks with the feature name; the orchestrator picks up every non-closed task.
3. **Coupled work** — brainstorm → task-breakdown → subagent-driven-development burns the list sequentially in-session.
4. **Debugging** — systematic-debugging → TDD regression test → verification-before-completion.
5. **Bug bash (manual)** — user triggers mvp:bug-bash on a web app → flow suites + random walk + API fuzz → confirmed bugs appended to tasks.jsonl → executing-tasks burns the fix wave.
6. **Deep-plan work (opt-in)** — brainstorming → writing-plans → subagent-driven-development → finishing-a-development-branch.

## Cross-skill reference counts (mvp: mentions in SKILL.md + agent files)

executing-tasks ×10 · finishing-a-development-branch ×6 · verification-before-completion, task-breakdown ×5 ·
using-git-worktrees ×4 · writing-plans, test-driven-development, subagent-driven-development ×3 ·
systematic-debugging, task-executor, merge-resolver ×2 · orchestrator, bug-bash, brainstorming ×1

## Notable features

- **Auto-triggering** via the SessionStart bootstrap (`using-mvp`) — mandatory workflows, not suggestions.
- **Growing task ledger**: the tasks.jsonl is plan, execution state, resume point, and project history in one file.
- **Configurable artifact home**: first write in a project asks where documents should live (`.claude/mvp.local.md`, `artifacts_dir`); defaults to in-repo `docs/mvp/` so artifacts version with the code.
- **Parallelism with discipline**: up to 5 concurrent executors, each in its own worktree, each bound by TDD and verified completion criteria; conflicts resolved semantically or escalated.
- **Complexity-tiered models**: each task's `complexity` rating picks the cheapest model that can deliver it (`low`→haiku, `medium`→sonnet, `high`→session model), with one-tier escalation on retry — a well-specified breakdown makes most tasks cheap.
- **Provenance**: superpowers v6.3.0 (MIT) + pool-party 0.1.0; inherited skills keep upstream's eval-tuned voice.
