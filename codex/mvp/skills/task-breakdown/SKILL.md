---
name: task-breakdown
description: Use when an agreed design needs splitting into tasks for parallel subagents. Appends small, verifiable tasks to the project's tasks.jsonl.
---
<plugin-root> is the directory two levels above this SKILL.md.

# Task Breakdown

Turn an agreed design into a DAG of tasks that subagents can deliver without this conversation. Tasks live in `<artifacts_dir>/tasks.jsonl` (default `docs/mvp/tasks.jsonl`, see `mvp:configuring-mvp`), one file for the whole project. It is the plan, the resume point and the history.

Work in the feature's worktree (`mvp:using-git-worktrees`) so parallel sessions do not append to the same copy.

## What makes a good task

- **One coherent outcome** a subagent can finish in one sitting. Split where work can run in parallel, not to hit a line count: every task costs a worktree, a context and a merge.
- **Independent.** Tasks that run together should not edit the same files. Put shared types, schemas and tokens in an early task that others depend on.
- **Checkable.** `success_criteria` names a command, test, response or observable state. For visual work, name the screens, sizes, themes and states to check in a browser.
- **Self-contained.** `resources` lists the spec section and the files to read. If a subagent would have to ask a question, add the answer.
- **Honest dependencies.** Only where one task needs another's output. Aim for a wide graph.

Two optional fields decide who does the work:

- `complexity`: `low` (mechanical), `medium` (the default), `high` (novel logic, concurrency, costly to get wrong). It picks the model.
- `kind: "visual"` when the result is mainly judged by looking at it: layout, styling, components, animation, illustration. Keep data and logic in separate tasks where the seam is natural, so visual tasks can go to the visual executor. Wiring an existing component to an API is not visual.

Every field is described in `references/task-schema.md`.

## Append the tasks

Pipe a JSON array to the helper. It assigns IDs, validates the graph, and writes nothing if the graph is broken:

```bash
python3 <plugin-root>/scripts/tasks.py add <tasks.jsonl> <feature-slug> --commit <<'JSON'
[{"goal": "...", "success_criteria": "...", "complexity": "low", "dependencies": [], "resources": ["..."]}]
JSON
```

IDs continue the file-wide sequence. Run `python3 <plugin-root>/scripts/tasks.py status <tasks.jsonl> <feature-slug>` first to see existing work; if the file is new, IDs start at T001. Dependencies may point to tasks in the same array by the ID they will get.

Never rewrite another feature's lines. If two branches both appended tasks, keep both sets at merge and renumber the later feature's.

Then tell the user the shape in a line or two (how many tasks, how many can start now, which are visual) and go on to `mvp:executing-tasks`. The design's approval covers this step; ask again only if the breakdown exposed a decision the design did not settle.
