#!/usr/bin/env bash
# Test helpers for afk hook scripts: temp state dir, PATH-shim mocks, asserts.
set -u

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$TESTS_DIR/../scripts"
FIXTURES_DIR="$TESTS_DIR/fixtures"
export TESTS_DIR SCRIPTS_DIR FIXTURES_DIR

PASSES=0
FAILS=0

setup_env() {
  TMP_DIR="$(mktemp -d)"
  export AFK_STATE_DIR="$TMP_DIR/state"
  export MOCK_LOG="$TMP_DIR/mock.log"
  mkdir -p "$AFK_STATE_DIR" "$TMP_DIR/bin"
  : > "$MOCK_LOG"

  cat > "$TMP_DIR/bin/npx" <<'MOCK'
#!/usr/bin/env bash
echo "npx $*" >> "$MOCK_LOG"
cat "${MOCK_CCUSAGE_FIXTURE:?MOCK_CCUSAGE_FIXTURE not set}"
MOCK

  cat > "$TMP_DIR/bin/chronos" <<'MOCK'
#!/usr/bin/env bash
echo "chronos $*" >> "$MOCK_LOG"
exit "${MOCK_CHRONOS_EXIT:-0}"
MOCK

  cat > "$TMP_DIR/bin/tmux" <<'MOCK'
#!/usr/bin/env bash
echo "tmux $*" >> "$MOCK_LOG"
if [ "${1:-}" = "list-panes" ]; then printf '%s\n' "${MOCK_PANES:-}"; fi
exit 0
MOCK

  chmod +x "$TMP_DIR/bin/npx" "$TMP_DIR/bin/chronos" "$TMP_DIR/bin/tmux"
  PATH="$TMP_DIR/bin:$PATH"
  export PATH
}

teardown_env() {
  rm -rf "$TMP_DIR"
}

# stdin_json <session_id> <hook_event_name> [prompt]
stdin_json() {
  jq -cn --arg s "$1" --arg e "$2" --arg p "${3:-}" \
    '{session_id: $s, hook_event_name: $e, prompt: $p}'
}

assert_eq() {
  if [ "$2" = "$3" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — expected '$2', got '$3'"
  fi
}

assert_contains() {
  case "$2" in
    *"$3"*) PASSES=$((PASSES + 1)) ;;
    *) FAILS=$((FAILS + 1)); echo "  FAIL: $1 — '$3' not found in: $2" ;;
  esac
}

assert_not_contains() {
  case "$2" in
    *"$3"*) FAILS=$((FAILS + 1)); echo "  FAIL: $1 — unexpected '$3' in: $2" ;;
    *) PASSES=$((PASSES + 1)) ;;
  esac
}

assert_file_exists() {
  if [ -f "$2" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — missing file $2"
  fi
}

assert_file_absent() {
  if [ ! -f "$2" ]; then PASSES=$((PASSES + 1)); else
    FAILS=$((FAILS + 1)); echo "  FAIL: $1 — file should not exist: $2"
  fi
}

report() {
  echo "  passed=$PASSES failed=$FAILS"
  [ "$FAILS" -eq 0 ]
}
