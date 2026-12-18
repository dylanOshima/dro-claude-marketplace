---
name: task-breakdown
description: This skill should be used when pool-party needs to decompose an approved plan into a DAG of executable tasks saved as a prd.jsonl file. Each task targets minimal scope, has verifiable success criteria, and declares its dependencies on other tasks.
---

Decompose a feature plan into a DAG of small, independently executable tasks saved to a `.prd.jsonl` file.

## Task Design Principles

Each task must satisfy ALL of the following:

**Minimal scope.** A task should target a single coherent unit of work — one file, one API endpoint, one component, one migration. Multi-file changes are acceptable only when the files are tightly coupled and the total diff is small (a rough guide: under ~100 lines across all files). When in doubt, split.

**Verifiable success criteria.** The success criterion must be checkable without human judgment. Good: "Running `pytest tests/test_auth.py::test_login` passes." Bad: "The login flow works correctly." Name the specific test, command, file, or API response that confirms completion.

**Maximum independence.** Minimize the dependency graph. If two tasks can be done in any order, they should have no dependency between each other. A task B depends on task A only if B literally cannot start without A's output existing.

**Self-contained resources.** Every task must list all files, documentation, and context a sub-agent needs to complete it without asking clarifying questions.

## Task Schema

Each line of the `.prd.jsonl` is one JSON object. See `references/prd-schema.md` for full field documentation.

Quick reference:
```json
{
  "id": "T001",
  "goal": "One sentence: what this task accomplishes.",
  "success_criteria": "Specific verifiable check. Example: 'pytest tests/test_users.py::test_create_user passes'",
  "status": "open",
  "dependencies": [],
  "resources": [
    "src/users/handler.ts",
    ".pool-party/<feature>.plan.md",
    "https://docs.example.com/api"
  ]
}
```

- **Status values:** `open`, `in_progress`, `closed`, `blocked`
- **IDs:** Sequential zero-padded: T001, T002, T003, ...
- **Dependencies:** List of task IDs that must be `closed` before this task can start

## Decomposition Process

1. Read the plan's **Proposed Approach** section. Identify the major work areas.

2. For each work area, identify the smallest units that can be independently completed and verified.

3. For each unit, ask: "Could a sub-agent complete this armed only with the listed resources and no external help?" If no — add more resources, or split the task.

4. Assign dependencies conservatively: only add a dependency if the downstream task literally cannot proceed without the upstream task's output.

5. Review the full DAG:
   - Are there tasks that block many others? Try to shrink their scope or split them.
   - Are there at least 2 tasks with no dependencies (parallel start points)?
   - Does every task have a success criterion naming a specific test or artifact?

6. Write all tasks to the output `.prd.jsonl` file, one JSON object per line (no trailing commas, valid JSONL).

## Quality Check Before Finishing

Verify each task passes this checklist:
- [ ] Goal is a single concrete sentence
- [ ] Success criterion names a specific test, command, file, or API assertion
- [ ] Dependencies are minimal — no unnecessary sequencing
- [ ] Resources list every file or doc the executor will need
- [ ] No task is purely organizational with no concrete output (e.g., "set up folder structure" with no verifiable artifact)
- [ ] The JSONL file is valid (each line is parseable JSON)

## Additional Resources

- **`references/prd-schema.md`** — Full field documentation, examples, and edge case guidance for the prd.jsonl schema
