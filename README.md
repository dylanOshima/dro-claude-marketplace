# Skills Marketplace

A curated marketplace of Claude Code skills and plugins.

## Available Plugins

| Plugin | Description |
|--------|-------------|
| [pool-party](./pool-party) | Feature idea → clarification → planning → DAG task breakdown → parallel agent swarm |
| [remember-that](./remember-that) | Reflect on sessions and persist learnings to the right documentation |
| [brandy](./brand-design) | Brand creation + design system generation — strategy, visual identity, portable token/logo export |
| [mocktail](./mocktail) | Brand → product design — sitemap, real-component mockups (LAN-UI studio), interaction states, per-page polish |
| [promptly](./promptly) | Prompt engineering workbench - generate, evaluate, and iterate on prompts against validation datasets |
| [visualize](./visualize) | Self-contained HTML visualizations — slide decks, dashboards, infographics, flowcharts, timelines, posters (local fork of [careerhackeralex/visualize](https://github.com/careerhackeralex/visualize), MIT) |
| [afk](./afk) | Go AFK — Claude continues autonomously, records decisions, and auto-resumes via tmux + chronos after a usage-limit reset. |
| [mvp](./mvp) | Fast-flow software methodology — brainstorm → growing task JSONL → parallel subagent delivery with TDD + review (fork of [obra/superpowers](https://github.com/obra/superpowers) v6.3.0 with pool-party as the implementation engine, MIT) |

## Installation

### Add the marketplace

```
/plugin marketplace add dylanOshima/dro-claude-marketplace
```

### Browse available skills

```
/browse
```

### Install a plugin

```
/install-skill pool-party
```

Or directly via CLI:

```bash
claude plugin install skills-marketplace@pool-party
```

## Adding a Plugin

Each plugin lives in its own subdirectory with a standard Claude Code plugin structure:

```
plugin-name/
├── .claude-plugin/
│   └── plugin.json
├── commands/
├── agents/
├── skills/
└── README.md
```

Plugins can be added as local directories (default) or as git submodules for externally-hosted repos.

To add a new plugin:

1. Create a subdirectory (or `git submodule add` for external repos)
2. Add an entry to `.claude-plugin/marketplace.json`
3. Update this README
