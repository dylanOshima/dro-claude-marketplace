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

--commit commits only the task file, and does nothing when the file lives
outside a git work tree. Exit codes: 0 ok, 1 error (message on stderr).
"""

import argparse
import json
import os
import subprocess
import sys

STATUSES = ("open", "in_progress", "closed", "blocked")


def die(message):
    print(f"Error: {message}", file=sys.stderr)
    sys.exit(1)


def load(path):
    """Return (raw lines, {id: (line index, task)})."""
    try:
        with open(path, encoding="utf-8") as f:
            lines = f.read().splitlines()
    except FileNotFoundError:
        die(f"file not found: {path}")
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
    tmp = f"{path}.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(tmp, path)


def commit(path, message):
    path = os.path.abspath(path)
    git = ["git", "-C", os.path.dirname(path)]
    inside = subprocess.run(git + ["rev-parse", "--is-inside-work-tree"],
                            capture_output=True, text=True)
    if inside.returncode != 0:
        return
    for args in (["add", "--", path], ["commit", "-q", "-m", message, "--", path]):
        result = subprocess.run(git + args, capture_output=True, text=True)
        if result.returncode != 0:
            die(f"git {args[0]} failed: {(result.stderr or result.stdout).strip()}")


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
    if task.get("status") == args.status:
        print(f"{args.id} already {args.status}")
        return
    task["status"] = args.status
    lines[index] = json.dumps(task, ensure_ascii=False)
    save(args.file, lines)
    if args.commit:
        commit(args.file, f"mvp: {args.id} {args.status}")
    print(f"{args.id} -> {args.status}")


def cmd_add(args):
    try:
        new = json.load(sys.stdin)
    except json.JSONDecodeError as exc:
        die(f"stdin is not JSON: {exc}")
    if not isinstance(new, list) or not new:
        die("expected a non-empty JSON array of tasks")
    lines, tasks = load(args.file) if os.path.exists(args.file) else ([], {})
    number = max((int(i[1:]) for i in tasks if i[1:].isdigit()), default=0)
    added = []
    for item in new:
        if not isinstance(item, dict) or not item.get("goal") or not item.get("success_criteria"):
            die("every task needs a goal and success_criteria")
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
        commit(args.file, f"mvp: add {ids} ({args.feature})")
    print(f"added {ids}")


def main():
    parser = argparse.ArgumentParser(prog="tasks.py", description="Query and update an mvp tasks.jsonl")
    sub = parser.add_subparsers(dest="command", required=True)
    for name, func, extra in (("check", cmd_check, ["feature"]), ("status", cmd_status, ["feature"]),
                              ("ready", cmd_ready, ["feature"]), ("show", cmd_show, ["id"]),
                              ("set", cmd_set, ["id", "status"]), ("add", cmd_add, ["feature"])):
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
    args.func(args)


if __name__ == "__main__":
    main()
