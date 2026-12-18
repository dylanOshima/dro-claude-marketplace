---
name: pool-party
description: This skill should be used when the user runs /pool-party to transform a feature idea into an executable parallel agent swarm. Drives the full workflow from git check through clarification, plan approval, task DAG breakdown, and parallel execution. Trigger phrases include "pool-party", "/pool-party", "start a pool party", "run pool party on".
---
<plugin-root> is the directory two levels above this SKILL.md.

Transform a feature idea into a running agent swarm. This skill drives the complete Pool Party workflow: git check → clarification → plan approval → task breakdown → DAG confirmation → parallel execution.

## Launch Banner

Print this at the very start of every invocation, before doing anything else:

```
  ╔══════════════════════════════════════════════════════╗
  ║  ██████╗  ██████╗  ██████╗ ██╗                      ║
  ║  ██╔══██╗██╔═══██╗██╔═══██╗██║                      ║
  ║  ██████╔╝██║   ██║██║   ██║██║                      ║
  ║  ██╔═══╝ ██║   ██║██║   ██║██║                      ║
  ║  ██║     ╚██████╔╝╚██████╔╝███████╗                 ║
  ║  ╚═╝      ╚═════╝  ╚═════╝ ╚══════╝                 ║
  ║  ██████╗  █████╗ ██████╗ ████████╗██╗   ██╗         ║
  ║  ██╔══██╗██╔══██╗██╔══██╗╚══██╔══╝╚██╗ ██╔╝         ║
  ║  ██████╔╝███████║██████╔╝   ██║    ╚████╔╝          ║
  ║  ██╔═══╝ ██╔══██║██╔══██╗   ██║     ╚██╔╝           ║
  ║  ██║     ██║  ██║██║  ██║   ██║      ██║            ║
  ║  ╚═╝     ╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝      ╚═╝           ║
  ╠══════════════════════════════════════════════════════╣
  ║  ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ║
  ║       |       |       |       |       |       |      ║
  ║      / \     / \     / \     / \     / \     / \     ║
  ╠══════════════════════════════════════════════════════╣
  ║    feature → clarify → plan → DAG → parallel swarm  ║
  ╚══════════════════════════════════════════════════════╝
```

## Step 1: Git Repository Check

Run:
```
bash <plugin-root>/scripts/check-git.sh
```

If the script exits 0, continue.

If it exits 1 (prints `NOT_A_GIT_REPO:`), ask the user conversationally:

> "Pool Party needs a git repository to manage parallel task worktrees. No repository was found in the current directory. Initialize one here with `git init`? [yes / no]"

- **yes** → run `git init`, then continue
- **no** → stop; tell the user Pool Party cannot run without a git repository

## Step 2: Derive Feature Name

Slugify the first 4–6 meaningful words from the feature description into kebab-case. Skip stop words (a, the, with, for, to, in, an).

Examples:
- "Add user authentication with JWT tokens" → `user-authentication-jwt`
- "Build a real-time notification system" → `real-time-notification-system`
- "Refactor the payment processing pipeline" → `payment-processing-pipeline`

Store this as `FEATURE_NAME`.

## Step 3: Determine Artifact Directory

Default artifact directory: `.pool-party/` at project root.

Check if `.pool-party/config` exists. This is a plain key=value text file (one `key=value` per line, no quotes, no spaces around `=`). If it contains an `artifact_dir` line, use that path instead. Example config:

```
artifact_dir=docs/pool-party-artifacts
```

Create the artifact directory if it doesn't exist: `mkdir -p <artifact_dir>`

## Step 4: Check for Existing Work

Check whether `<artifact_dir>/<FEATURE_NAME>.prd.jsonl` already exists.

If it does, count tasks by status (open/in_progress/closed/blocked) and present:

```
Found existing PRD for `<FEATURE_NAME>`:
  Open: N  |  In Progress: N  |  Closed: N  |  Blocked: N

Resume execution? [yes / show-tasks / no-start-fresh]
```

- **yes** → skip to "Step 7: Launch Orchestrator"
- **show-tasks** → run `python3 <plugin-root>/scripts/display-dag.py <artifact_dir>/<FEATURE_NAME>.prd.jsonl`, then ask again
- **no-start-fresh** → confirm overwrite, then proceed from Step 5

## Step 5: Clarify and Plan

Tell the user: "Let me ask a few questions to understand the feature before writing the plan."

Use the Skill tool to invoke the `clarify-and-plan` skill with the feature description as context. Save the resulting plan to:

```
<artifact_dir>/<FEATURE_NAME>.plan.md
```

Show the plan to the user and ask:

```
Does this plan look right? [yes / edit / no]
```

- **yes** → proceed to Step 6
- **edit** → ask what to change, update the plan file, show updated plan, ask again
- **no** → ask what's wrong, restart clarification with that feedback

## Step 6: Break Down into Tasks

Use the Skill tool to invoke the `task-breakdown` skill with:
- Plan file path: `<artifact_dir>/<FEATURE_NAME>.plan.md`
- Output path: `<artifact_dir>/<FEATURE_NAME>.prd.jsonl`
- Feature name: `<FEATURE_NAME>`

After writing the prd.jsonl, display the DAG:

```
python3 <plugin-root>/scripts/display-dag.py <artifact_dir>/<FEATURE_NAME>.prd.jsonl
```

Ask the user:

```
Does this task breakdown look right? [yes / edit / no]
```

- **yes** → proceed to Step 7
- **edit** → ask which tasks to add/remove/split/merge, update prd.jsonl directly, re-display DAG
- **no** → ask what's wrong, re-run breakdown incorporating the feedback

## Step 7: Launch Orchestrator

Count tasks with no dependencies (parallel start candidates). Show pre-flight summary:

```
──────────────────────────────────────────
  Feature   : <FEATURE_NAME>
  Plan      : <artifact_dir>/<FEATURE_NAME>.plan.md
  Tasks     : <N> total, <M> ready to start in parallel
  Max agents: 5
──────────────────────────────────────────

Ready to execute — proceed? [yes / no]
```

If **yes**: spawn the orchestrator agent using the Agent tool, providing this information in the prompt:
- prd.jsonl path: `<artifact_dir>/<FEATURE_NAME>.prd.jsonl`
- Feature name: `<FEATURE_NAME>`
- Artifact directory: `<artifact_dir>`
- Directive: "Begin execution immediately. Assign all initially-ready tasks in parallel. Maximize throughput."

If **no**: tell the user they can resume at any time by running `/pool-party <FEATURE_NAME>`.
