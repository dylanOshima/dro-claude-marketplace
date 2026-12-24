# mvp Plugin Map

> Fork of [obra/superpowers](https://github.com/obra/superpowers) v6.3.0 (MIT, by Jesse Vincent / Prime Radiant)
> with [pool-party](https://github.com/dylanOshima/pool-party)'s parallel agent swarm merged in as the implementation engine,
> trimmed for prototype speed. This document maps every skill, agent, feature, and workflow.

## What it is

A fast-flow development method for capable models: agree a design once, split it into small
checkable tasks in a **growing, project-wide `docs/mvp/tasks.jsonl`**, and let an orchestrator
drive subagents that deliver them in parallel worktrees. The swarm keeps the main conversation
small. Visual tasks can go to a different provider (Codex) from a Claude session in T3 Code.

## The core loop (the "fast flow")

```
idea → brainstorming (only if large or ambiguous; one approval; spec in docs/mvp/specs/)
     → using-git-worktrees (feature branch in its own worktree)
     → task-breakdown (append tasks to docs/mvp/tasks.jsonl; mark visual ones)
     → executing-tasks
         ↳ orchestrator + parallel task-executors for the swarm lane
         ↳ delegate_task to Codex for the visual lane (Claude in T3 Code)
     → full test suite, and one real run-through if there is UI
     → finishing-a-development-branch (merge / PR / keep + cleanup)
```

- Small, clear work skips all of this and is done directly.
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
- `complexity` (`low`/`medium`/`high`, default `medium`) picks the executor's model — on Claude
  `haiku`/`sonnet`/session model, configurable via the `models` map in `.claude/mvp.local.md`;
  the orchestrator escalates one tier when re-dispatching a stuck or failed task.
- `kind: "visual"` marks tasks judged mainly by looking at them.
- Statuses: `open` / `in_progress` / `closed` / `blocked`. During a run only the orchestrator (or the
  main session, for the visual lane between runs) writes the file, through `scripts/tasks.py`.
- Full schema: `skills/task-breakdown/references/task-schema.md`.

## Architecture

| Component | Location | Purpose |
|-----------|----------|---------|
| Skills library | `skills/` (14 skills) | The methodology |
| Agents (from pool-party) | `agents/` — orchestrator, task-executor, merge-resolver | The parallel implementation engine |
| Session hook | none in Claude Code or Codex | Skills load by description. `hooks/session-start` remains for the Cursor adapter |
| Engine scripts | `scripts/tasks.py`, `task-worktree.sh`, `merge-worktree.sh`, `check-git.sh`, `display-dag.py`, `ctx-*.sh` | Query and update tasks without loading the file; create task worktrees from the feature branch's current commit; merge with an explicit integration path, never the caller's cwd. Tested in `tests/task-scripts/` and `tests/merge-worktree/` |
| Multi-harness adapters | `.codex-plugin/`, `.cursor-plugin/`, etc. (upstream) | Skills run on 14 harnesses; the swarm agents run on Claude Code and Codex |
| Tests | `tests/` | Plugin infra tests (bootstrap paths updated to `using-mvp`) |

## Skills (14)

### Fast flow (default path)
- **using-mvp** — short overview of which skill fits which situation. Injected only by some non-Claude adapters.
- **brainstorming** — agrees a design for large or ambiguous work with one approval; saves a spec subagents can build from.
- **task-breakdown** *(from pool-party)* — splits the design into independent, checkable tasks with a complexity and an optional visual marker. No second approval.
- **executing-tasks** *(from pool-party)* — runs waves: orchestrator for the swarm lane, `delegate_task` for the visual lane, then full-suite verification.

### Process / collaboration
- **configuring-mvp** — reference for the optional `.claude/mvp.local.md`: `artifacts_dir`, `models`, `visual_executor`. Never asks.
- **subagent-driven-development** — sequential task-burner: fresh implementer subagent per task from tasks.jsonl (or a plan doc), internal spec+quality task review, final full-suite verification. Use when tasks are coupled; the swarm wins on independent DAGs.
- **writing-plans** *(opt-in)* — document-style implementation plans for deep design work.
- **using-git-worktrees** — isolated workspace + clean test baseline.
- **finishing-a-development-branch** — merge / PR / keep / discard; "merge", "wrap up" or "clean up" also deletes the branch (local + remote), the worktree and session temp files.
- **dispatching-parallel-agents** — when and how to use subagents for any substantial work, mainly to keep the main context small.

### Quality gates
- **test-driven-development** — test first for logic and reproducible bugs; not for styling, copy or configuration.
- **verification-before-completion** — claims tied to what was actually run.
- **bug-bash** *(manual trigger only)* — browser-flow stress test for web apps (requires Playwright + Chromium): flow audit from code, isolated second-server rig, one Chromium suite per flow, seeded random walk with invariants, API fuzz (no 5xx, no state change). Confirmed bugs are appended to tasks.jsonl as a `bug-bash-YYYY-MM-DD` feature with failing-test success criteria; never auto-invokes — the agent may suggest it once after new UI ships. From the ai-brain runbook `3-resources/testing/browser-flow-stress-test`.

### Debugging
- **systematic-debugging** — reproduce, narrow, test one explanation, fix the cause (+ bundled techniques and `find-polluter.sh`).

## Removed from upstream superpowers

| Skill | Why |
|-------|-----|
| `requesting-code-review`, `receiving-code-review` | mvp is prototype-speed; quality gating is verified task success criteria, not review passes |
| `executing-plans` | subagent-driven-development is the sequential executor; executing-tasks the parallel one |
| `writing-skills` | Skill authoring uses Anthropic's plugin-dev skills instead |
| `using-superpowers` | Renamed to `using-mvp` (hook and adapters updated) |

## Agents (3, from pool-party)

- **orchestrator** — runs one feature's DAG: starts ready tasks (≤5 at once), merges results, retries or blocks trouble, returns a short report.
- **task-executor** — delivers one task in the worktree it is given, checks it, commits, and returns a status block.
- **merge-resolver** — attempts semantic resolution of merge conflicts between parallel task branches; escalates when judgment is needed.

## Workflows

1. **Feature delivery (fast flow)** — brainstorm → task-breakdown → executing-tasks → verify → finish branch. The default.
2. **Resume** — tasks.jsonl is durable state: re-invoke executing-tasks with the feature name; the orchestrator picks up every non-closed task.
3. **Coupled work** — brainstorm → task-breakdown → subagent-driven-development burns the list sequentially in-session.
4. **Debugging** — systematic-debugging → TDD regression test → verification-before-completion.
5. **Bug bash (manual)** — user triggers mvp:bug-bash on a web app → flow suites + random walk + API fuzz → confirmed bugs appended to tasks.jsonl → executing-tasks burns the fix wave.
6. **Deep-plan work (opt-in)** — brainstorming → writing-plans → subagent-driven-development → finishing-a-development-branch.

## Notable features

- **Few gates**: one design approval for large work, none for small work.
- **Growing task ledger**: the tasks.jsonl is plan, execution state, resume point, and project history in one file.
- **Works without setup**: every setting has a default (`configuring-mvp`).
- **Parallelism**: up to 5 executors at once, each in its own worktree; conflicts resolved semantically or escalated. Runs on Claude Code and Codex.
- **Complexity-tiered models**: each task's `complexity` rating picks the cheapest model that can deliver it (`low`→haiku, `medium`→sonnet, `high`→session model), with one-tier escalation on retry — a well-specified breakdown makes most tasks cheap.
- **Provenance**: superpowers v6.3.0 (MIT) + pool-party 0.1.0; the core skills were rewritten in v7.
