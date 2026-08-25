#!/usr/bin/env bash
#
# Bounded file reading. Outlines by default instead of dumping the whole file.
#
# Usage:
#   scripts/ctx-read.sh FILE [FILE ...] [--full] [--range A,B] [--max N]
#
# Default prints an outline: markdown headings, or top-level definitions for
# code, each with its line number — enough to decide what to read next without
# paying for the body. --range A,B prints those lines; --full prints all of it
# (still capped by --max, default 400 lines).
set -euo pipefail

usage() {
  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
}

die() {
  echo "error: $*" >&2
  exit 1
}

mode="outline"
range=""
max_lines=400
files=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --full) mode="full" ;;
    --range)
      shift
      [[ $# -gt 0 ]] || die "--range needs A,B"
      range="$1"
      mode="range"
      ;;
    --max)
      shift
      [[ $# -gt 0 ]] || die "--max needs a number"
      max_lines="$1"
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*) die "unknown option: $1" ;;
    *) files+=("$1") ;;
  esac
  shift
done

[[ "${#files[@]}" -gt 0 ]] || {
  usage
  exit 1
}

outline_pattern='^[[:space:]]*(#{1,6} |(export )?(async )?(function|class|interface|type|enum|const|let|var) [A-Za-z_]|def |class |func |fn |impl |pub fn |module |describe\(|it\(|test\()'

for file in "${files[@]}"; do
  [[ -f "$file" ]] || {
    echo "missing: $file" >&2
    continue
  }
  total="$(wc -l <"$file" | tr -d ' ')"
  printf '=== %s (%s lines) ===\n' "$file" "$total"

  case "$mode" in
    range)
      start="${range%%,*}"
      end="${range##*,}"
      sed -n "${start},${end}p" "$file" | head -n "$max_lines" | cat -n \
        | awk -v off="$((start - 1))" '{ $1 += off; print }'
      ;;
    full)
      if [[ "$total" -gt "$max_lines" ]]; then
        head -n "$max_lines" "$file" | cat -n
        printf '... %d more lines (use --range %d,%d)\n' \
          "$((total - max_lines))" "$((max_lines + 1))" "$total"
      else
        cat -n "$file"
      fi
      ;;
    outline)
      hits="$(grep -nE "$outline_pattern" "$file" 2>/dev/null | head -n "$max_lines" || true)"
      if [[ -n "$hits" ]]; then
        printf '%s\n' "$hits" | sed 's/^/  /'
        printf '  (outline only — use --range A,B for a slice, --full for everything)\n'
      else
        head -n 20 "$file" | cat -n
        [[ "$total" -gt 20 ]] && printf '... no outline markers; %d more lines\n' "$((total - 20))"
      fi
      ;;
  esac
done
