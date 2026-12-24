#!/usr/bin/env python3
"""
tasks.py — read and update an mvp tasks.jsonl without loading it into context.

The task file grows for the life of a project. Agents should ask this script
for the few lines they need instead of reading the whole file.

Usage:
  tasks.py check  <file> <feature>                 validate the feature's DAG
  tasks.py status <file> <feature>                 counts plus unfinished tasks
  tasks.py ready  <file> <feature> [--visual|--no-visual]
                                                   runnable tasks, one JSON per line
  tasks.py show   <file> <id>                      one task
  tasks.py set    <file> <id> <status> [--commit]  change one task's status
  tasks.py add    <file> <feature> [--commit]      append tasks (JSON array on stdin)
  tasks.py export <file> <feature>                 the feature as a Markdown plan, for
                                                   subagent-driven-development

--commit commits only the task file, and does nothing when git does not track
its location (outside a work tree, or ignored). If the commit fails, the file
is put back as it was. Writers take a lock, so parallel sessions are safe. Exit codes: 0 ok, 1 error (message on stderr).
"""

import argparse
import contextlib
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

STATUSES = ("open", "in_progress", "closed", "blocked")


def die(message):
    print(f"Error: {message}", file=sys.stderr)
    sys.exit(1)


def load(path):
    """Return (raw lines, {id: (line index, task)})."""
    try:
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")  # not splitlines(): U+2028 is legal inside JSON
    except FileNotFoundError:
        die(f"file not found: {path}")
    while lines and not lines[-1].strip():
        lines.pop()
    tasks = {}
    for index, line in enumerate(lines):
        if not line.strip():
            continue
        try:
            task = json.loads(line)
            task_id = task["id"]
        except (json.JSONDecodeError, KeyError, TypeError) as exc:
            die(f"{path}:{index + 1}: not a task line ({exc})")
        if task_id in tasks:
            die(f"{path}:{index + 1}: duplicate id {task_id}")
        tasks[task_id] = (index, task)
    return lines, tasks


def save(path, lines):
    write(path, "\n".join(lines) + "\n")


def write(path, text):
    path = os.path.realpath(path)
    mode = os.stat(path).st_mode & 0o777 if os.path.exists(path) else 0o644
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tasks-")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(text)
    os.chmod(tmp, mode)
    os.replace(tmp, path)


@contextlib.contextmanager
def locked(path):
    """Serialize writers. The lock lives in the temp dir to keep the repo clean."""
    key = hashlib.sha256(os.path.realpath(path).encode()).hexdigest()[:16]
    with open(os.path.join(tempfile.gettempdir(), f"mvp-tasks-{key}.lock"), "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def commit(path, message, before):
    """Commit the task file alone; on failure restore `before` and exit."""
    path = os.path.realpath(path)
    git = ["git", "-C", os.path.dirname(path)]
    inside = subprocess.run(git + ["rev-parse", "--is-inside-work-tree"],
                            capture_output=True, text=True)
    if inside.returncode != 0:
        return
    if subprocess.run(git + ["check-ignore", "-q", "--", path]).returncode == 0:
        return
    if not subprocess.run(git + ["status", "--porcelain", "--", path],
                          capture_output=True, text=True).stdout.strip():
        return
    for args in (["add", "--", path], ["commit", "-q", "-m", message, "--", path]):
        result = subprocess.run(git + args, capture_output=True, text=True)
        if result.returncode != 0:
            subprocess.run(git + ["reset", "-q", "--", path], capture_output=True)
            if before is None:
                os.unlink(path)
            else:
                write(path, before)
            die(f"nothing changed: git {args[0]} failed: {(result.stderr or result.stdout).strip()}")


def read(path):
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as f:
        return f.read()


def in_feature(tasks, feature):
    found = {i: t for i, (_, t) in tasks.items() if t.get("feature") == feature}
    if not found:
        die(f"no tasks for feature '{feature}'")
    return found


def is_closed(tasks, task_id):
    return task_id in tasks and tasks[task_id][1].get("status") == "closed"


def problems(tasks, mine):
    found = []
    for task_id, task in mine.items():
        if task.get("status", "open") not in STATUSES:
            found.append(f"{task_id}: unknown status '{task.get('status')}'")
        for dep in task.get("dependencies", []):
            if dep not in tasks:
                found.append(f"{task_id}: depends on missing task {dep}")
            elif dep not in mine and not is_closed(tasks, dep):
                found.append(f"{task_id}: depends on {dep}, an unfinished task of another feature")
    # Kahn's algorithm: whatever cannot be ordered is in, or behind, a cycle.
    waiting = {i: {d for d in t.get("dependencies", []) if d in mine} for i, t in mine.items()}
    while True:
        free = [i for i, deps in waiting.items() if not deps]
        if not free:
            break
        for i in free:
            del waiting[i]
        for deps in waiting.values():
            deps.difference_update(free)
    if waiting:
        found.append(f"dependency cycle involving {', '.join(sorted(waiting))}")
    return found


def cmd_check(args):
    _, tasks = load(args.file)
    mine = in_feature(tasks, args.feature)
    found = problems(tasks, mine)
    if found:
        die("; ".join(found))
    print(f"OK: {len(mine)} tasks")


def cmd_status(args):
    _, tasks = load(args.file)
    mine = in_feature(tasks, args.feature)
    counts = {s: sum(t.get("status", "open") == s for t in mine.values()) for s in STATUSES}
    print(f"{args.feature}: {len(mine)} tasks — " + ", ".join(f"{n} {s}" for s, n in counts.items() if n))
    for task_id, task in mine.items():
        if task.get("status", "open") == "closed":
            continue
        waits = [d for d in task.get("dependencies", []) if not is_closed(tasks, d)]
        kind = " visual" if task.get("kind") == "visual" else ""
        print(f"  {task_id} [{task.get('status', 'open')}{kind}] {task.get('goal', '')}"
              + (f"  (waits on {', '.join(waits)})" if waits else ""))


def cmd_ready(args):
    _, tasks = load(args.file)
    for task in in_feature(tasks, args.feature).values():
        if task.get("status", "open") != "open":
            continue
        if not all(is_closed(tasks, d) for d in task.get("dependencies", [])):
            continue
        visual = task.get("kind") == "visual"
        if (args.visual and not visual) or (args.no_visual and visual):
            continue
        print(json.dumps(task, ensure_ascii=False))


def cmd_show(args):
    _, tasks = load(args.file)
    if args.id not in tasks:
        die(f"no task {args.id}")
    print(json.dumps(tasks[args.id][1], ensure_ascii=False))


def cmd_set(args):
    lines, tasks = load(args.file)
    if args.id not in tasks:
        die(f"no task {args.id}")
    index, task = tasks[args.id]
    before = read(args.file)
    if task.get("status") != args.status:
        task["status"] = args.status
        lines[index] = json.dumps(task, ensure_ascii=False)
        save(args.file, lines)
    if args.commit:  # also when unchanged: an earlier write may be uncommitted
        commit(args.file, f"mvp: {args.id} {args.status}", before)
    print(f"{args.id} -> {args.status}")


def cmd_add(args):
    try:
        new = json.load(sys.stdin)
    except json.JSONDecodeError as exc:
        die(f"stdin is not JSON: {exc}")
    if not isinstance(new, list) or not new:
        die("expected a non-empty JSON array of tasks")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", args.feature):
        die("feature may only contain letters, digits, - and _")
    before = read(args.file)
    lines, tasks = load(args.file) if before is not None else ([], {})
    number = max((int(i[1:]) for i in tasks if i[1:].isdigit()), default=0)
    added = []
    for item in new:
        if not isinstance(item, dict) or not item.get("goal") or not item.get("success_criteria"):
            die("every task needs a goal and success_criteria")
        for field in ("dependencies", "resources"):
            value = item.setdefault(field, [])
            if not isinstance(value, list) or not all(isinstance(v, str) for v in value):
                die(f"{field} must be a list of strings: {item['goal']}")
        if item.get("complexity", "medium") not in ("low", "medium", "high"):
            die(f"complexity must be low, medium or high: {item['goal']}")
        if item.get("kind") not in (None, "", "visual"):
            die(f'kind can only be "visual": {item["goal"]}')
        number += 1
        task = {"id": f"T{number:03d}", "feature": args.feature, "goal": item["goal"],
                "success_criteria": item["success_criteria"], "status": "open",
                "complexity": item.get("complexity", "medium"),
                "dependencies": item.get("dependencies", []), "resources": item.get("resources", [])}
        if item.get("kind"):
            task["kind"] = item["kind"]
        added.append(task)
        tasks[task["id"]] = (len(lines), task)
        lines.append(json.dumps(task, ensure_ascii=False))
    found = problems(tasks, {i: t for i, (_, t) in tasks.items() if t.get("feature") == args.feature})
    if found:
        die("not written: " + "; ".join(found))
    os.makedirs(os.path.dirname(os.path.abspath(args.file)), exist_ok=True)
    save(args.file, lines)
    ids = f"{added[0]['id']}-{added[-1]['id']}" if len(added) > 1 else added[0]["id"]
    if args.commit:
        commit(args.file, f"mvp: add {ids} ({args.feature})", before)
    print(f"added {ids}")


def cmd_export(args):
    _, tasks = load(args.file)
    print(f"# {args.feature}\n")
    for number, (task_id, task) in enumerate(in_feature(tasks, args.feature).items(), 1):
        print(f"## Task {number}: {task_id} — {task.get('goal', '')}\n")
        print(f"- Status: {task.get('status', 'open')}\n- Done when: {task.get('success_criteria', '')}")
        print(f"- Depends on: {', '.join(task.get('dependencies', [])) or 'nothing'}")
        print(f"- Read first: {', '.join(task.get('resources', [])) or 'nothing listed'}\n")


def main():
    parser = argparse.ArgumentParser(prog="tasks.py", description="Query and update an mvp tasks.jsonl")
    sub = parser.add_subparsers(dest="command", required=True)
    for name, func, extra in (("check", cmd_check, ["feature"]), ("status", cmd_status, ["feature"]),
                              ("ready", cmd_ready, ["feature"]), ("show", cmd_show, ["id"]),
                              ("set", cmd_set, ["id", "status"]), ("add", cmd_add, ["feature"]),
                              ("export", cmd_export, ["feature"])):
        p = sub.add_parser(name)
        p.set_defaults(func=func)
        p.add_argument("file")
        for arg in extra:
            p.add_argument(arg, **({"choices": STATUSES} if arg == "status" else {}))
        if name in ("set", "add"):
            p.add_argument("--commit", action="store_true")
        if name == "ready":
            group = p.add_mutually_exclusive_group()
            group.add_argument("--visual", action="store_true")
            group.add_argument("--no-visual", action="store_true")
    args = parser.parse_args()
    if args.command in ("set", "add"):
        with locked(args.file):
            args.func(args)
    else:
        args.func(args)


if __name__ == "__main__":
    main()
