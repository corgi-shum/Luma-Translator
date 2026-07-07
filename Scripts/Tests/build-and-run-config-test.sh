#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RUNNER="$ROOT_DIR/script/build_and_run.sh"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

OUTPUT="$("$RUNNER" --print-config)"

grep -Fx 'APP_DISPLAY_NAME=Luma Translator Dev' <<<"$OUTPUT" >/dev/null ||
  fail "development display name is not isolated"
grep -Fx 'BUNDLE_ID=com.luma-translator.app.debug' <<<"$OUTPUT" >/dev/null ||
  fail "development bundle identifier is not isolated"
grep -Fx 'PROCESS_NAME=LumaTranslatorDev' <<<"$OUTPUT" >/dev/null ||
  fail "development process name is not isolated"
grep -Fx "APP_BUNDLE=$ROOT_DIR/dist/Luma Translator Dev.app" <<<"$OUTPUT" >/dev/null ||
  fail "development bundle path is incorrect"
grep -Fx 'PREFERENCES_DOMAIN=com.luma-translator.app.debug' <<<"$OUTPUT" >/dev/null ||
  fail "development preferences domain is incorrect"
grep -Fx 'VERSION=0.1.0' <<<"$OUTPUT" >/dev/null ||
  fail "development version does not match the packaging default"
grep -Fx 'BUILD_NUMBER=1' <<<"$OUTPUT" >/dev/null ||
  fail "development build number does not match the packaging default"
grep -Fx "APP_ICON_SOURCE=$ROOT_DIR/Packaging/Resources/AppIcon.svg" <<<"$OUTPUT" >/dev/null ||
  fail "development icon source is incorrect"

OVERRIDDEN_OUTPUT="$(
  VERSION=2.3.4 BUILD_NUMBER=56 "$RUNNER" --print-config
)"
grep -Fx 'VERSION=2.3.4' <<<"$OVERRIDDEN_OUTPUT" >/dev/null ||
  fail "development version override is ignored"
grep -Fx 'BUILD_NUMBER=56' <<<"$OVERRIDDEN_OUTPUT" >/dev/null ||
  fail "development build number override is ignored"

if "$RUNNER" --print-config unexpected >/dev/null 2>&1; then
  fail "extra arguments should fail"
fi

printf 'build-and-run config tests passed\n'
