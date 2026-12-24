---
name: dispatching-parallel-agents
description: Use when work contains two or more independent pieces, or needs a lot of reading of which only the conclusion matters - research, exploring a codebase, unrelated failures, edits in separate areas, reviews.
---

# Dispatching Parallel Agents

Subagents keep the main conversation small. The files they read, the dead ends and the test output stay with them; you get the conclusion. That keeps you sharp over a long session, and independent pieces finish sooner. Prefer them for any substantial work.

## Delegate

- Exploration that spans many files, or research across several sources.
- Independent failures, components, documents or options: one agent each.
- A self-contained piece of implementation, even if there is only one.
- A review you want from fresh eyes.

Do it yourself when it takes only a few tool calls, when writing the brief would take longer than the work, or when the pieces depend on one another so closely that agents would be guessing at each other's choices.

## Brief

An agent knows only what you tell it. Give it:

- the goal, and why it matters
- what you already know or have ruled out, and which files to start from
- boundaries: what it may change, and what other agents are changing
- how to check the result
- what to send back: the answer and the evidence, short; long material goes in a file, with the path returned

State goals and constraints rather than steps. Choose the cheapest model that will do it well.

## Run

- Start independent agents in the same message so they run at once. Five at a time is a sensible limit.
- Agents that edit the same repository at the same time each need their own worktree, and one agent does the merging.
- Do not repeat an agent's work while it runs.
- Substantial visual work goes to the visual executor; see `mvp:executing-tasks`.

## Bring it together

Reconcile what comes back. Where reports disagree, or a claim matters and looks shaky, check the source yourself. After merging edits, run the tests once on the combined result.
