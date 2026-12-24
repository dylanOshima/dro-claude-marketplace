---
name: configuring-mvp
description: Use when the user wants to change where mvp saves specs and tasks, or which models and providers its subagents use. Also the reference for mvp's defaults.
---

# Configuring mvp

mvp works without any setup. Settings are optional and per project, in `.claude/mvp.local.md` at the project root. Do not ask the user about them; use the defaults unless the file exists.

```markdown
---
artifacts_dir: docs/mvp
models:
  low: haiku
  medium: sonnet
  high: inherit
visual_executor: codex/gpt-6.3-astra/medium
---
```

| Key | Default | Meaning |
|-----|---------|---------|
| `artifacts_dir` | `docs/mvp` | Where specs, plans and `tasks.jsonl` go. Repo-relative or absolute. |
| `models` | Claude: `haiku` / `sonnet` / `inherit`. Codex: `gpt-6-luna` / `gpt-6.1-terra` / `inherit` | Executor model for each task `complexity`. `inherit` is the session's model. Tiers you leave out keep their default. |
| `visual_executor` | `codex/gpt-6.3-astra/medium` | `provider/model/effort` for tasks with `kind: "visual"`, used when a Claude session has T3 Code's `delegate_task`. `inherit` keeps visual tasks in the normal swarm. |

Paths under `artifacts_dir`:

- `specs/YYYY-MM-DD-<topic>-design.md`
- `plans/YYYY-MM-DD-<feature>.md`
- `tasks.jsonl`
- `specs/YYYY-MM-DD-bug-bash-findings.md`

## Rules

- Resolve settings in the main session and pass absolute paths and the model map to subagents. They do not read this file.
- If `artifacts_dir` is outside the repo, artifacts are not versioned with the code and parallel sessions share one task file. Mention this when the user picks such a path.
- When the user changes `artifacts_dir`, offer to move what is already there. If a project has older artifacts in `docs/mvp`, read them from there.
- The file is personal. Suggest ignoring it in git if it is not already ignored.
