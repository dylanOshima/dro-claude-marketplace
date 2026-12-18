# Install dylanoshimas-skills

After the first push, install the generated build from the `skillz-build` branch. `skillz-report.json` at the root of that branch lists every plugin and whether it was built or excluded for each target.

- Claude: `claude plugin marketplace add dylanOshima/dro-claude-marketplace@skillz-build` then `claude plugin install <plugin>@dylanoshimas-skills`
- Codex: `codex plugin marketplace add dylanOshima/dro-claude-marketplace --ref skillz-build` then `codex plugin add <plugin>@dylanoshimas-skills`. Custom agents for Codex are collected in `codex-agents/`; link them into `~/.codex/agents/`.
