```
  ╔════════════════════════════════════════════════════════════╗
  ║  ██████╗  ██████╗  ██████╗ ██╗                            ║
  ║  ██╔══██╗██╔═══██╗██╔═══██╗██║                            ║
  ║  ██████╔╝██║   ██║██║   ██║██║                            ║
  ║  ██╔═══╝ ██║   ██║██║   ██║██║                            ║
  ║  ██║     ╚██████╔╝╚██████╔╝███████╗                       ║
  ║  ╚═╝      ╚═════╝  ╚═════╝ ╚══════╝                       ║
  ║                                                            ║
  ║  ██████╗  █████╗ ██████╗ ████████╗██╗   ██╗               ║
  ║  ██╔══██╗██╔══██╗██╔══██╗╚══██╔══╝╚██╗ ██╔╝               ║
  ║  ██████╔╝███████║██████╔╝   ██║    ╚████╔╝                ║
  ║  ██╔═══╝ ██╔══██║██╔══██╗   ██║     ╚██╔╝                 ║
  ║  ██║     ██║  ██║██║  ██║   ██║      ██║                  ║
  ║  ╚═╝     ╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝      ╚═╝                 ║
  ╠════════════════════════════════════════════════════════════╣
  ║  ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ \o/ ≈≈ ≈  ║
  ║        |       |       |       |       |       |           ║
  ║       / \     / \     / \     / \     / \     / \          ║
  ╠════════════════════════════════════════════════════════════╣
  ║    feature → clarify → plan → DAG → parallel swarm        ║
  ╚════════════════════════════════════════════════════════════╝
```

A Claude Code plugin that takes a vague feature idea all the way to parallel agent execution — via clarification, planning, DAG task breakdown, and an orchestrated agent swarm.

## What it does

1. **Clarifies** the feature idea with up to 2 rounds of targeted questions
2. **Writes a plan** (`<feature>.plan.md`) covering problem, goals, approach, and non-goals
3. **Breaks the plan into tasks** (`<feature>.prd.jsonl`) as a DAG where each task is minimal scope with verifiable success criteria
4. **Executes in parallel** — up to 5 sub-agents work simultaneously, each in an isolated git worktree, with automatic merging and conflict resolution

## Usage

```
/pool-party <feature description>
```

Examples:
```
/pool-party Add JWT authentication to the API
/pool-party Migrate the users table from MySQL to PostgreSQL
/pool-party Build a real-time notification system using WebSockets
```

## Requirements

- A git repository in the current directory (Pool Party will offer to initialize one)
- Python 3 (for DAG visualization)

## Artifacts

By default, all artifacts are stored in `.pool-party/` at the project root (added to `.gitignore`):

```
.pool-party/
├── user-auth-jwt.plan.md        # Written plan
└── user-auth-jwt.prd.jsonl      # Task DAG
```

### Custom artifact directory

Create `.pool-party/config` with:
```
artifact_dir=path/to/your/dir
```

## Task Schema

Each line in the `.prd.jsonl` is a JSON object:

```json
{
  "id": "T001",
  "goal": "Add POST /api/users endpoint",
  "success_criteria": "pytest tests/api/test_users.py::test_create_user passes",
  "status": "open",
  "dependencies": [],
  "resources": ["src/api/users/", ".pool-party/user-auth.plan.md"]
}
```

Status values: `open`, `in_progress`, `closed`, `blocked`

## DAG Visualization

After task breakdown, Pool Party renders the dependency graph in your terminal:

```
────────────────────────────────────────────────────────────────────
  Pool Party DAG  [5 tasks: 3 open, 1 in progress, 1 closed]
────────────────────────────────────────────────────────────────────
  ✓  [T001]  Add users table migration                 [CLOSED]

         │
         ▼

  ◉  [T002]  Implement User SQLAlchemy model           [IN PROGRESS]  ← T001

         │
         ▼

  ○  [T003]  Add POST /api/users endpoint              [OPEN]  ← T002
  ○  [T004]  Add GET /api/users/{id} endpoint          [OPEN]  ← T002

         │
         ▼

  ○  [T005]  Write integration tests for CRUD flow     [OPEN]  ← T003, T004

────────────────────────────────────────────────────────────────────
```

## Components

| Component | Type | Purpose |
|-----------|------|---------|
| `pool-party` | Skill + Command | Entry point — drives the full workflow |
| `clarify-and-plan` | Skill (auto) | Q&A clarification and plan writing |
| `task-breakdown` | Skill (auto) | Decompose plan into DAG tasks |
| `orchestrator` | Agent | Parallel task assignment, monitoring, merging |
| `task-executor` | Agent | Execute a single task in an isolated worktree |
| `merge-resolver` | Agent | Automatic merge conflict resolution |
| `check-git.sh` | Script | Git repo check |
| `merge-worktree.sh` | Script | Merge a completed worktree branch (exits 0/1/2) |
| `display-dag.py` | Script | ASCII DAG visualization |

## Installation

### From GitHub (recommended)

Add the repository as a plugin marketplace, then install:

```
/plugin marketplace add dylanOshima/pool-party
/plugin install pool-party@pool-party
```

To install for a specific project only, add `--scope project`:

```
/plugin install pool-party@pool-party --scope project
```

### From a local clone

```bash
git clone https://github.com/dylanOshima/pool-party.git
```

Then either install via the plugin system:

```
/plugin marketplace add /path/to/pool-party
/plugin install pool-party@pool-party
```

Or load it for a single session with the `--plugin-dir` flag:

```bash
claude --plugin-dir /path/to/pool-party
```

### After installation

Reload plugins to activate without restarting:

```
/reload-plugins
```

Then run `/pool-party <feature description>` to get started.
