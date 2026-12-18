#!/usr/bin/env bash
# Runs every test file, then shellcheck if available.
set -u
cd "$(dirname "$0")" || exit 1
overall=0
for t in test-*.sh; do
  echo "== $t"
  bash "$t" || overall=1
done
if command -v shellcheck >/dev/null 2>&1; then
  echo "== shellcheck"
  shellcheck ../scripts/*.sh helpers.sh test-*.sh run-tests.sh || overall=1
else
  echo "== shellcheck not installed, skipped"
fi
exit "$overall"
