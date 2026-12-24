---
name: executing-tasks
description: Use when a feature has tasks in tasks.jsonl to deliver, or to resume a partly delivered feature. Runs a swarm of subagents over the task DAG, with visual tasks going to the visual executor.
---
<plugin-root> is the directory two levels above this SKILL.md.

# Executing Tasks

Deliver a feature's tasks with parallel subagents while this conversation stays small. An orchestrator subagent runs the swarm; you keep the user's intent, the visual tasks that need another provider, and the final check.

Paths below: `<tasks>` is the absolute path to `tasks.jsonl`, `<integration>` is the absolute path to the feature's worktree.

## 1. Preflight

- `bash <plugin-root>/scripts/check-git.sh` succeeds.
- You are on the feature's branch in its own worktree, not the default branch, and the tree is clean. If not, use `mvp:using-git-worktrees`.
- `python3 <plugin-root>/scripts/tasks.py check <tasks> <feature>` passes.

Tell the user in one line what is starting. Do not ask again if they already approved the design.

## 2. Pick the visual executor

Tasks with `kind: "visual"` go to the visual executor when both are true: the session is running on Claude, and T3 Code's `delegate_task` tool is available (load it if it is deferred). The default is provider `codex`, model `gpt-6.3-astra`, effort `medium`; `visual_executor` in `.claude/mvp.local.md` changes it, and `inherit` turns it off.

Otherwise there is no separate lane: the orchestrator handles every task. On Codex, visual tasks simply run on the session's model. If a chosen provider is unavailable, tell the user before falling back.

## 3. Run waves until nothing is ready or running

Each wave:

1. **Start the visual tasks that are ready.** `tasks.py ready <tasks> <feature> --visual`; one `delegate_task` each, all in the same message, following `references/visual-delegate.md`.
2. **Run the orchestrator** if `tasks.py ready <tasks> <feature> --no-visual` prints anything. Spawn the orchestrator agent (`agent_type: "mvp-orchestrator"`) with:
   - integration worktree path, task file path and feature name
   - the lane: `non-visual only` when you are running a visual lane, otherwise `all tasks`
   - the model map from `.claude/mvp.local.md`, if there is one
3. **Then merge the visual results** as `references/visual-delegate.md` describes, setting each task `closed` or `blocked`.
4. Check `tasks.py status <tasks> <feature>` and start the next wave.

Only one agent writes to `<integration>` at a time. While the orchestrator runs, leave visual results waiting; do not merge, edit or commit there.

If the orchestrator reports `CANNOT_SPAWN`, act as the orchestrator yourself and spawn the executors directly. Its instructions are in `<plugin-root>/agents/`: `orchestrator.md`, or `mvp-orchestrator.toml` in the Codex build.

## 4. Handle what comes back

The orchestrator returns a short report. For a blocked task, decide from the spec and the code if you can, record the decision in the task's `resources` or the spec, reopen it, and run another wave. Ask the user only about things the agreed design does not settle.

Do not reread merged work task by task. Look closer where a report is vague, surprising, or touches something risky.

## 5. Finish

1. Run the whole test suite on the merged branch with `bash <plugin-root>/scripts/ctx-test.sh -C <integration>`. Give failures to a subagent to fix.
2. If the feature has UI, use it once end to end in a browser. Separately built pieces tend to fail where they meet.
3. Tell the user what was delivered, what you checked, and what you did not.
4. Continue with `mvp:finishing-a-development-branch`.

To resume later, run this skill again: open tasks are the state. Reopen any task left `in_progress` or `blocked` once its cause is gone.
