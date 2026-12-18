---
name: finishing-a-development-branch
description: Use when implementation is complete, all tests pass, and you need to decide how to integrate the work - and whenever your human partner says to merge, wrap up, or clean up a branch. Merging or wrapping up always ends with the branch, its worktree and the session's temp files deleted.
---
<plugin-root> is the directory two levels above this SKILL.md.

# Finishing a Development Branch

## Overview

**Core principle:** Verify tests → Detect environment → Present options → Execute choice → Clean up → Delete temp files.

**"Merge", "wrap up" and "clean up" are instructions, not menu prompts.** When your human partner
says one of them:

- **"Merge <branch>" / "merge this"**: that is Option 1 (or merge-and-push if they also say push).
  Skip the menu. A finished merge always includes Step 6 (worktree), the branch deletion, and
  Step 7 (temp files). Merging and then leaving the branch, worktree or scratch files behind is
  an unfinished merge.
- **"Wrap up" / "clean up"**: for a branch that is already merged into its base, go straight to
  Steps 6-7 and delete the branch. For a branch with unmerged commits, show the commits and ask
  whether to merge first. Wrap-up never discards unmerged work on its own.

**Announce at start:** "I'm using the finishing-a-development-branch skill to complete this work."

## Step 1: Verify Tests

Run the project's full test suite with `bash <plugin-root>/scripts/ctx-test.sh` — it detects
the runner (`npm test` / `cargo test` / `pytest` / `go test ./...`), prints one PASS line on green, and
on red prints the failing tests rather than the whole reporter. Run the raw command instead if you need
its full output for a specific reason.

You are at the most expensive point of the session here: everything after the last code change is
re-read on every remaining turn, so a full green reporter dump is paid for many times over.

**If tests fail**, report the failures and stop — the menu comes after a green suite:

```
Tests failing (<N> failures). Must fix before completing:

[Show failures]
```

**If tests pass:** continue to Step 2.

## Step 2: Detect Environment

```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
# Capture now, while still inside the workspace — Step 5 changes directory
# before cleanup (Step 6) needs this value
WORKTREE_PATH=$(git rev-parse --show-toplevel)
```

This determines which menu to show and how cleanup works:

| State | Menu | Cleanup |
|-------|------|---------|
| `GIT_DIR == GIT_COMMON` (normal repo) | Standard 3 options | No worktree to clean up |
| `GIT_DIR != GIT_COMMON`, named branch | Standard 3 options | Provenance-based (see Step 6) |
| `GIT_DIR != GIT_COMMON`, detached HEAD | Reduced 2 options (no merge) | Externally managed — leave in place |

## Step 3: Determine Base Branch

The base branch is whatever this work forked from — usually named in the
plan, the conversation, or the branch's upstream. If it is not already
known, ask: "This branch split from <your best guess> - is that correct?"
Confirm before merging: merging into the wrong base is expensive to undo.

## Step 4: Present Options

**Normal repo and named-branch worktree — present exactly these 3 options:**

```
Implementation complete. What would you like to do?

1. Merge back to <base-branch> locally
2. Push and create a Pull Request
3. Keep the branch as-is (I'll handle it later)

Which option?
```

**Detached HEAD — present exactly these 2 options:**

```
Implementation complete. You're on a detached HEAD (externally managed workspace).

1. Push as new branch and create a Pull Request
2. Keep as-is (I'll handle it later)

Which option?
```

Present the menu exactly as written — concise, with every option coming
from the list above. Discarding the work happens only in response to your
human partner explicitly asking for it (see "If your human partner asks to
discard the work" below). Wait for their answer; the integration decision
is theirs.

## Step 5: Execute Choice

### Option 1: Merge Locally

```bash
# Get main repo root for CWD safety
MAIN_ROOT=$(git -C "$(git rev-parse --git-common-dir)/.." rev-parse --show-toplevel)
cd "$MAIN_ROOT"

# Merge first — verify success before removing anything
git checkout <base-branch>
git pull
git merge <feature-branch>

# Verify tests on merged result
<test command>
```

If tests fail on the merged result: stop, leave the worktree and branch in
place, and investigate — nothing has been pushed, so the merge is local
and recoverable.

Once the merged result is green (and pushed, if that was asked): clean up the
worktree (Step 6), delete the branch, then delete temp files (Step 7):

```bash
git branch -d <feature-branch>
# If the branch was ever pushed, delete the remote copy too, now that it is merged:
git ls-remote --exit-code --heads origin <feature-branch> && git push origin --delete <feature-branch>
```

`-d` (not `-D`) refuses to delete a branch that is not fully merged: if it refuses,
stop and show your human partner rather than forcing it.

### Option 2: Push and Create PR

```bash
git push -u origin <feature-branch>
# From a detached HEAD, name the new branch on the remote:
# git push origin HEAD:refs/heads/<new-branch>
```

Then create the pull/merge request against <base-branch> with the forge's
tooling — its CLI if one is available, or the creation URL most forges
print when you push — following the repo's PR template and conventions if
present, and report the URL to your human partner.

Keep the worktree — your human partner iterates on PR feedback there.

### Option 3: Keep As-Is

Report: "Keeping branch <name>. Worktree preserved at <path>."

### If your human partner asks to discard the work

This path exists only as a response to an explicit request to throw the
work away. Confirm first:

```
This will permanently delete:
- Branch <name>
- All commits: <commit-list>
- Worktree at <path>

Type 'discard' to confirm.
```

Wait for that exact confirmation. When it arrives:

```bash
MAIN_ROOT=$(git -C "$(git rev-parse --git-common-dir)/.." rev-parse --show-toplevel)
cd "$MAIN_ROOT"
```

Then clean up the worktree (Step 6) and force-delete the branch:

```bash
git branch -D <feature-branch>
```

## Step 6: Cleanup Workspace

**Runs for Option 1 and confirmed discards.** Options 2 and 3 always
preserve the worktree. Both callers have already changed directory to the
main repo root — worktree removal must run from outside the worktree —
and use the `GIT_DIR`/`GIT_COMMON`/`WORKTREE_PATH` values captured in
Step 2, from before that directory change.

**If `GIT_DIR == GIT_COMMON`:** Normal repo, no worktree to clean up. Done.

**If `WORKTREE_PATH` is under `.worktrees/` or `worktrees/`:** Superpowers
created this worktree — we own cleanup:

```bash
git worktree remove "$WORKTREE_PATH"
git worktree prune  # Self-healing: clean up any stale registrations
```

**First remove artifacts you created in the worktree yourself** and that can be recreated:
dependency symlinks (e.g. `node_modules` linked to the main checkout), build or tool caches
(`.wrangler/`, a `-derivedDataPath` inside the worktree, `.next/`), and generated scratch files you
wrote there. Check each with `git -C "$WORKTREE_PATH" status --porcelain --ignored` and delete only
what you know you made. Symlinks: `rm` the link, never `rm -r` through it (that deletes the target).

**If removal is refused** (`contains modified or untracked files`) after that: the
worktree holds files that exist nowhere else — uncommitted plans, notes,
or scratch work. Never `--force` on your own initiative. Show your human
partner what is at stake and ask:

```bash
git -C "$WORKTREE_PATH" status --porcelain -uall
```

```
Worktree removal refused — these files were never committed:

<file list>

1. Commit them to <branch> before cleanup
2. Move them into <main repo root>
3. Delete them (unrecoverable)

Which?
```

Carry out the choice, then remove the worktree.

**Otherwise:** The host environment owns this workspace — leave it in
place. If your platform provides a workspace-exit tool, use it.

## Step 7: Delete Temp Files

**Runs after every merge, wrap-up and clean-up** (Option 1, an already-merged wrap-up, and
confirmed discards). Delete what this session created outside the repo:

- Files in the session scratchpad: scripts, rendered previews, extracted archives, build
  archives (`.xcarchive`, export folders), test DerivedData, logs.
- One-off secret files handed over for a single task (for example a `request_secret` file).
  Delete them; never copy their contents anywhere first.
- Temp files you wrote under `/tmp` or the system temp dir for this work.

Keep:
- Anything your human partner asked to keep.
- Anything that is the durable record of the work: notes, the vault, committed files, and assets
  copied into the repo or the notes.
- Anything another session or tool owns. If you didn't create it, leave it.

Then report one line per category: what was deleted, and anything kept and why.

## Quick Reference

| Option | Merge | Push | Keep Worktree | Cleanup Branch |
|--------|-------|------|---------------|----------------|
| 1. Merge locally (also "merge" / "wrap up") | yes | if asked | - | yes, local + remote, then temp files |
| 2. Create PR | - | yes | yes | - |
| 3. Keep as-is | - | - | yes | - |
| Already merged + "wrap up" / "clean up" | - | - | - | yes, local + remote, then temp files |
| Discard (explicit request only) | - | - | - | yes (force) |

## Common Rationalizations

| Excuse | Reality |
|--------|---------|
| "Tests passed earlier this session" | Run the suite on the tree you are about to integrate. A green run only proves the tree it ran on. |
| "They obviously want it merged" | Integration is your human partner's decision. Present the menu and wait, unless they already said "merge". |
| "Merged and pushed, so I'm done" | A merge ends with the branch (local and remote), the worktree and the temp files deleted. Report what you removed. |
| "I'll leave the scratch files in case they're useful" | If it matters, it belongs in the repo or the notes. Delete the rest at wrap-up. |
| "Wrap-up means delete the branch even with unmerged commits" | Wrap-up never discards unmerged work. Show the commits and ask whether to merge first. |
| "They seem done with this feature — I'll offer to discard it" | The menu is complete as written. Discard happens only when your human partner asks for it in so many words. |
| "'Yeah, get rid of it' counts as confirmation" | Only the typed word `discard` authorizes deletion. |
| "The PR is up, so the worktree is clutter now" | PR feedback gets fixed in that worktree. It stays until the work lands. |
| "This other worktree looks stale — I'll clean it too" | Clean up only worktrees under `.worktrees/` or `worktrees/`. Everything else belongs to the host. |
| "Removal refused — `--force` is just finishing the cleanup" | The refusal means files exist only in that worktree. `--force` destroys them permanently. Show your human partner and ask. |
| "The merged-result failure is probably flaky" | A failing merged result stops everything. Branch and worktree stay put while you investigate. |
| "The base branch is obviously main" | Confirm the fork point or ask. Merging into the wrong base is expensive to undo. |
| "The push was rejected — force-push will fix it" | A rejected push means the remote moved. Investigate; force-push only on your human partner's explicit request. |
