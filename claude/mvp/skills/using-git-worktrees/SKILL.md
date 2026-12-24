---
name: using-git-worktrees
description: Use when starting feature work that should be isolated from the current checkout, or before running a task swarm. Finds or creates a worktree on a feature branch.
---

# Using Git Worktrees

Feature work happens on its own branch in its own worktree, so the user's checkout stays as they left it. If the user or project has said otherwise, follow that. Small fixes the user wants in place do not need one.

## 1. See where you are

```bash
git rev-parse --git-dir --git-common-dir --show-superproject-working-tree; git branch --show-current
```

If the first two paths differ and there is no superproject, you are already in a linked worktree: use it, and create a branch if HEAD is detached. If a superproject is printed, you are in a submodule; treat it as a normal checkout.

## 2. Create one if needed

Fetch first and branch from the up-to-date default branch, unless the work builds on something local. Uncommitted changes in the current checkout will not come along; if the work needs them, say so.

1. **Harness tool**, such as `EnterWorktree`, if you have one. It also handles cleanup.
2. **Git:** `git worktree add <path> -b <branch> <base>`. Use the location the user or project already uses, otherwise `.worktrees/<branch>` in the repo root. For a path inside the repo, make sure it is ignored (`git check-ignore`); adding it to `.git/info/exclude` does that without changing the project.

If creation is blocked by a sandbox, tell the user and ask how they want to proceed.

## 3. Make it usable

Install dependencies with the project's own command and run its tests once. If they already fail, note which ones, so later failures can be told apart, and carry on unless they block the work.

Subagent worktrees are created by `scripts/task-worktree.sh`, not by this skill.
