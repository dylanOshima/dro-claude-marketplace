---
name: brainstorming
description: Use when a feature or change has open product or design decisions, spans several components, or the user wants to think an idea through. Turns the idea into an agreed design. Not needed for small, clear changes.
---

# Brainstorming

Reach a design the user agrees with, at the lowest cost to them. Their attention is for decisions only they can make; the rest is yours to work out.

## Size the work

- **Clear and reversible** (a fix, a flag, a well-described change): do it. State the assumptions you made. No design step, no approval.
- **Feasibility question**: find out as cheaply as correctness allows and report a recommendation. Say what is throwaway.
- **Large or genuinely ambiguous** (a new project or subsystem, changed interfaces or stored data, several reasonable products): agree a design first, as below.

If work turns out bigger than it looked, say so and move up.

## Agree a design

1. **Learn before asking.** Read the code, docs and notes. For a broad area, send subagents to explore and keep only their conclusions.
2. **Ask only what changes the design** and that you cannot find out or sensibly default. Group related questions into one message, each with your recommendation.
3. **Present the whole design once**: the approach and why, the main alternative and why not, components and data flow, what is out of scope, how it will be tested, and the assumptions you made. Match length to complexity. Mark which decisions you most want checked.
4. **Get one approval.** That covers the design, the spec, the task breakdown and delivery. Come back only if something you learn would change what was agreed.

If the user already said to go ahead without them, record your decisions in the spec and carry on.

For questions that are easier to see than read, such as layout options, show a mockup. `visual-companion.md` describes a browser companion for this; its first use needs the user's OK.

## Write it down

Save the design to `<artifacts_dir>/specs/YYYY-MM-DD-<topic>-design.md` (default `docs/mvp`; see `mvp:configuring-mvp`) and commit it on the feature branch. Subagents will build from it without this conversation, so include the decisions and constraints they need. For visual work that means the intended look and feel, references, existing design tokens and components, and the states to cover.

Reread it once for contradictions and gaps, then continue with `mvp:task-breakdown`. If the work is one coherent piece, skip the breakdown and hand it to a single subagent or build it directly.

`mvp:writing-plans` is available when the user asks for a prose plan.
