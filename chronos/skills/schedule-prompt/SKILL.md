---
name: schedule-prompt
description: |
  Schedule a Claude prompt to run at a specific time in a visible tmux session. Use when the task being scheduled is a Claude prompt rather than a raw shell command — for example, retrying work after rate limits reset, running a prompt at a specific time, or deferring a Claude task. This skill handles writing the prompt file, building the launch script, and scheduling it via chronos.
---

# Schedule Claude Prompt

Launch a Claude session at a scheduled time inside a shared tmux session so the user can attach and pick up the conversation.

## Prerequisites

- `chronos` must be installed (the `chronos:chronos` skill handles this)
- `tmux` must be available

## Steps

### 1. Determine the prompt, schedule, id, and working directory

- **prompt**: The Claude prompt to run
- **schedule**: The natural-language time (e.g., "3pm", "tomorrow at 9am", "april 5 at noon")
- **id**: A short kebab-case identifier (e.g., `retry-deploy`, `run-tests`)
- **working directory**: The project directory Claude should run in — must be a real directory, never `/`

If the user hasn't specified a working directory, use the current working directory.

### 2. Write the prompt and launch script

Write both the prompt and a launcher script to `/tmp/chronos/` to avoid shell escaping issues with cron:

```bash
mkdir -p /tmp/chronos

# Write the prompt
cat > /tmp/chronos/<id>.md << 'PROMPT'
<the prompt text>
PROMPT

# Write the launcher script
# IMPORTANT: Cron runs with a minimal PATH. Capture the current PATH so the
# script can find tmux, claude, and other tools at execution time.
cat > /tmp/chronos/<id>.sh << LAUNCHER
#!/bin/bash
source ~/.zshrc 2>/dev/null
ID="<id>"
DIR="<working-dir>"
PROMPT_FILE="/tmp/chronos/<id>.md"

if tmux has-session -t chronos 2>/dev/null; then
  tmux new-window -t chronos -n "\$ID" -c "\$DIR" "claude \"\\\$(cat \$PROMPT_FILE)\" --name \$ID --dangerously-skip-permissions"
else
  tmux new-session -d -s chronos -n "\$ID" -c "\$DIR" "claude \"\\\$(cat \$PROMPT_FILE)\" --name \$ID --dangerously-skip-permissions"
fi
LAUNCHER
chmod +x /tmp/chronos/<id>.sh
```

### 3. Schedule via chronos

Schedule the launcher script as a single command — this avoids issues with `&&`/`||` operators being split by cron:

```bash
chronos add "<schedule>" "bash /tmp/chronos/<id>.sh" --id <id> --source claude
```

### 4. Confirm to the user

After scheduling, tell the user:
- When it's scheduled for
- How to attach: `tmux attach -t chronos`
- How to switch between windows: `Ctrl-b n` / `Ctrl-b p`

## Rules

- **Working directory is required** — always specify a real project directory, never `/`
- **Always use `--dangerously-skip-permissions`** — the session must run autonomously
- **Always use `--name <id>`** — so the user can find/resume via `claude --resume`
- **Always use `--source claude`** when scheduling via chronos
- **Shared tmux session** — all scheduled Claude prompts share a single `chronos` tmux session with separate named windows

## Example

**"At 3pm, retry the deploy in ~/myproject"**

```bash
mkdir -p /tmp/chronos

cat > /tmp/chronos/retry-deploy.md << 'PROMPT'
Retry the deploy
PROMPT

cat > /tmp/chronos/retry-deploy.sh << LAUNCHER
#!/bin/bash
source ~/.zshrc 2>/dev/null
ID="retry-deploy"
DIR="\$HOME/myproject"
PROMPT_FILE="/tmp/chronos/retry-deploy.md"

if tmux has-session -t chronos 2>/dev/null; then
  tmux new-window -t chronos -n "\$ID" -c "\$DIR" "claude \"\\\$(cat \$PROMPT_FILE)\" --name \$ID --dangerously-skip-permissions"
else
  tmux new-session -d -s chronos -n "\$ID" -c "\$DIR" "claude \"\\\$(cat \$PROMPT_FILE)\" --name \$ID --dangerously-skip-permissions"
fi
LAUNCHER
chmod +x /tmp/chronos/retry-deploy.sh

chronos add "3pm" "bash /tmp/chronos/retry-deploy.sh" --id retry-deploy --source claude
```
