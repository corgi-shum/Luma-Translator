#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RESET_SCRIPT="$ROOT_DIR/Scripts/reset-onboarding.sh"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

FAKE_DEFAULTS="$TEMP_DIR/defaults"
CALLS_FILE="$TEMP_DIR/calls"

cat > "$FAKE_DEFAULTS" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

printf '%s\n' "$*" >> "$DEFAULTS_CALLS_FILE"

if [[ "$1" == "read" ]]; then
  case "${DEFAULTS_READ_MODE:-present}" in
    present)
      printf '1\n'
      exit 0
      ;;
    missing-key)
      printf 'The domain/default pair of (%s, %s) does not exist\n' "$2" "$3" >&2
      exit 1
      ;;
    prefixed-missing-key)
      printf '2026-06-28 15:42:17.123 defaults[4312:98765] \nThe domain/default pair of (%s, %s) does not exist\n' \
        "$2" "$3" >&2
      exit 1
      ;;
    missing-domain)
      printf 'Domain %s does not exist\n' "$2" >&2
      exit 1
      ;;
    prefixed-missing-domain)
      printf '2026-06-28 12:50:06.336 defaults[92569:22116419] \nDomain %s does not exist\n' \
        "$2" >&2
      exit 1
      ;;
    permission)
      printf 'Permission denied while reading %s\n' "$2" >&2
      exit 13
      ;;
    generic)
      printf 'defaults read failed unexpectedly\n' >&2
      exit 1
      ;;
  esac
fi

if [[ "$1" == "delete" ]]; then
  exit 0
fi

exit 99
EOF
chmod +x "$FAKE_DEFAULTS"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_calls() {
  local expected="$1"
  local actual
  actual="$(cat "$CALLS_FILE" 2>/dev/null || true)"
  [[ "$actual" == "$expected" ]] || fail "unexpected defaults calls
expected:
$expected
actual:
$actual"
}

run_reset() {
  : > "$CALLS_FILE"
  DEFAULTS_BIN="$FAKE_DEFAULTS" \
    DEFAULTS_CALLS_FILE="$CALLS_FILE" \
    DEFAULTS_READ_MODE="${DEFAULTS_READ_MODE:-present}" \
    bash "$RESET_SCRIPT" "$@"
}

output="$(run_reset)"
[[ "$output" == *"com.luma-translator.app.debug"* ]] ||
  fail "default output did not name the debug domain"
[[ "$output" == *"onboarding.completedVersion"* ]] ||
  fail "default output did not name the key"
assert_calls $'read com.luma-translator.app.debug onboarding.completedVersion\ndelete com.luma-translator.app.debug onboarding.completedVersion'

output="$(run_reset --release)"
[[ "$output" == *"com.luma-translator.app"* ]] ||
  fail "release output did not name the release domain"
[[ "$output" == *"onboarding.completedVersion"* ]] ||
  fail "release output did not name the key"
assert_calls $'read com.luma-translator.app onboarding.completedVersion\ndelete com.luma-translator.app onboarding.completedVersion'

for missing_mode in missing-key prefixed-missing-key missing-domain; do
  DEFAULTS_READ_MODE="$missing_mode" output="$(run_reset)"
  [[ "$output" == *"already reset"* ]] ||
    fail "$missing_mode output did not report an idempotent reset"
  [[ "$output" == *"com.luma-translator.app.debug"* ]] ||
    fail "$missing_mode output did not name the domain"
  [[ "$output" == *"onboarding.completedVersion"* ]] ||
    fail "$missing_mode output did not name the key"
  assert_calls 'read com.luma-translator.app.debug onboarding.completedVersion'
done
unset DEFAULTS_READ_MODE

set +e
DEFAULTS_READ_MODE=prefixed-missing-domain output="$(run_reset 2>&1)"
status=$?
set -e
[[ $status -eq 0 ]] ||
  fail "default reset before first dev launch exited $status instead of 0"
[[ "$output" == *"already reset"* ]] ||
  fail "prefixed missing-domain output did not report an idempotent reset"
assert_calls 'read com.luma-translator.app.debug onboarding.completedVersion'
unset DEFAULTS_READ_MODE

for failure_mode in permission generic; do
  : > "$CALLS_FILE"
  set +e
  output="$(DEFAULTS_READ_MODE="$failure_mode" run_reset 2>&1)"
  status=$?
  set -e
  [[ $status -ne 0 ]] || fail "$failure_mode read failure exited successfully"
  [[ "$output" == *"${failure_mode/permission/Permission denied}"* ||
    "$output" == *"defaults read failed unexpectedly"* ]] ||
    fail "$failure_mode read failure did not print its diagnostic"
  [[ "$output" != *"already reset"* ]] ||
    fail "$failure_mode read failure was reported as already reset"
  assert_calls 'read com.luma-translator.app.debug onboarding.completedVersion'
done

: > "$CALLS_FILE"
set +e
output="$(DEFAULTS_BIN="$TEMP_DIR/does-not-exist" \
  DEFAULTS_CALLS_FILE="$CALLS_FILE" bash "$RESET_SCRIPT" 2>&1)"
status=$?
set -e
[[ $status -ne 0 ]] || fail "missing defaults executable exited successfully"
[[ "$output" == *"does-not-exist"* ]] ||
  fail "missing defaults executable did not print a diagnostic"
[[ "$output" != *"already reset"* ]] ||
  fail "missing defaults executable was reported as already reset"
assert_calls ''

: > "$CALLS_FILE"
set +e
output="$(DEFAULTS_BIN="$FAKE_DEFAULTS" DEFAULTS_CALLS_FILE="$CALLS_FILE" \
  bash "$RESET_SCRIPT" --unknown 2>&1)"
status=$?
set -e
[[ $status -eq 2 ]] || fail "unknown option exited $status instead of 2"
[[ "$output" == *"usage:"* ]] || fail "unknown option did not print usage"
assert_calls ''

: > "$CALLS_FILE"
set +e
output="$(DEFAULTS_BIN="$FAKE_DEFAULTS" DEFAULTS_CALLS_FILE="$CALLS_FILE" \
  bash "$RESET_SCRIPT" --release --release 2>&1)"
status=$?
set -e
[[ $status -eq 2 ]] || fail "multiple options exited $status instead of 2"
[[ "$output" == *"usage:"* ]] || fail "multiple options did not print usage"
assert_calls ''

printf 'reset-onboarding tests passed\n'
