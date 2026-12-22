# Delegating a visual task

For visual tasks sent to another provider with T3 Code's `delegate_task`.

## Call

- `target`: `{"providerInstanceId": "codex", "model": "gpt-6.3-astra", "options": {"reasoningEffort": "medium"}}`, or what `visual_executor` says. Call `orchestrator_capabilities` once first; use its current model IDs.
- `isolation: "worktree"`, `role: "implementation"`, `mode: "async"`.
- `title`: the task ID and a few words.

T3 creates the checkout from the thread's own commit, which may be behind the feature branch. The brief therefore starts by moving to the right commit. Commit everything on the feature branch before delegating: uncommitted files do not travel.

## Brief

The child sees only this text. Fill it in; leave out anything that does not apply.

```text
Deliver one task in your own checkout. Work on it directly: no brainstorming, new worktree, or subagents.

First run: git merge --ff-only <commit SHA of the feature branch>
If that fails, stop and report it.

Task <id>: <goal>
Done when: <success_criteria>
Read first: <resources, plus the spec section>
Design intent: <who it is for, the feel, references, tokens and components to reuse>
Constraints: <files other tasks are editing, APIs that must not change>

The visual decisions inside that are yours. Make it considered, not a template.

Look at the result in a browser at the sizes, themes and states above, and fix what looks wrong.
Commit your work to the current branch (create one if HEAD is detached). Do not push, and do not edit tasks.jsonl.

Finish with exactly:
STATUS: completed | stuck
WORKTREE_PATH: <absolute path>
BRANCH_NAME: <branch>
VERIFICATION: <what you ran and saw, and what you did not check>
SCREENSHOTS: <absolute paths, if you took any>
NEW_TASKS: <JSON array, or []>
NOTES: <only what the parent must act on>
```

## When it returns

1. Look at the diff summary and a screenshot or the rendered page. You are checking that it fits the design and the rest of the app, not redoing its choices.
2. If it needs changes, start a new `delegate_task` with the findings and its branch as the starting commit. Fix small things yourself after the merge.
3. Merge with `-` as the worktree, because T3 owns that checkout:
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/merge-worktree.sh - <branch> <integration>`
4. `python3 ${CLAUDE_PLUGIN_ROOT}/scripts/tasks.py set <tasks> <id> closed --commit`, and `tasks.py add` any `NEW_TASKS` worth doing.
