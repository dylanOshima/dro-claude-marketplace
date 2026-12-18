---
name: clarify-and-plan
description: This skill should be used when pool-party needs to clarify a feature idea and produce a structured written plan. Conducts up to 2 rounds of targeted questions (max 5 per round), then writes a plan markdown file with Problem Statement, Goals, Non-goals, Proposed Approach, and Open Questions sections.
---

Conduct structured feature clarification, then write a plan file. The input is a feature description; the output is a saved `<FEATURE_NAME>.plan.md`.

## Clarification Rounds

Conduct a maximum of **2 rounds** of questions, with up to **5 questions per round**. End questioning early if sufficient clarity has been achieved.

**Round 1 — Foundational understanding.** Cover:
- The core problem being solved and why it matters now
- Who the primary users or stakeholders are
- Key constraints (technical, business, timeline)
- What "done" looks like — concrete success signals
- Which existing systems, services, or files this touches

Present questions as a numbered list. Wait for the user's answers before proceeding.

**Assess sufficiency after Round 1.** If the answers provide enough to write a clear, actionable plan, skip Round 2 and proceed directly to writing.

**Round 2 (only if needed) — Resolve gaps uncovered in Round 1:**
- Ambiguities in the proposed approach
- Technical design decisions that affect task structure
- Edge cases the implementation must handle
- Anything that would cause the plan to be significantly wrong if guessed

If Round 2 is not needed, say so briefly and proceed.

## Writing the Plan

Write the plan file at the path provided by the calling skill. Use this structure:

```markdown
# <Feature Name> — Plan

## Problem Statement
What problem this solves, why it matters, and why now.

## Goals
- Concrete outcome 1
- Concrete outcome 2
- ...

## Non-Goals
- What is explicitly out of scope
- ...

## Proposed Approach
Describe the technical approach: components to build or modify, key design decisions, sequencing rationale, and any patterns or conventions to follow.

## Open Questions
Anything that remains unresolved and will need a decision during implementation. If none, write "None."
```

Keep each section concise. The plan is meant to give a sub-agent enough context to decompose the work — it is not a design document.

After writing the file, confirm to the user: "Plan written to `<path>`."
