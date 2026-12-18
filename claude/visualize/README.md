# visualize

Create beautiful, self-contained HTML visualizations from any content or idea — slide
decks, dashboards, infographics, flowcharts, timelines, cheat sheets, posters, and more.

## Usage

Invoke the `visualize` skill (or ask Claude to "visualize this", "make a deck", "build an
infographic", etc.). The skill guides Claude to produce a single self-contained HTML file.

- `skills/visualize/SKILL.md` — the skill entry point
- `skills/visualize/references/` — design system, CSS techniques, animation, type menus, rubric
- `examples/` — a gallery of finished outputs (open any `.html` in a browser)

## Fork notice

This is a **local fork** vendored into this marketplace from
[careerhackeralex/visualize](https://github.com/careerhackeralex/visualize) (v0.4.0), MIT
licensed — see `LICENSE` (© 2025 SangHyeon (Alex) Ahn). Maintained here so it can be
modified independently of upstream.

**Not vendored:** the upstream `eval/` pipeline and eval-round archives (dev tooling). The
condensed scoring rubric is kept at `skills/visualize/references/eval.md`; the full protocol
lives in the upstream repo.
