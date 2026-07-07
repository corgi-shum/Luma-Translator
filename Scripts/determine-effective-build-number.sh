#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

: "${RELEASE_STATE:?RELEASE_STATE is required}"
: "${CURRENT_BUILD_NUMBER:?CURRENT_BUILD_NUMBER is required}"
: "${APP_PATH:?APP_PATH is required}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

[[ "$CURRENT_BUILD_NUMBER" =~ ^[0-9]+$ ]] ||
  fail "Current workflow build is not numeric: $CURRENT_BUILD_NUMBER"

case "$RELEASE_STATE" in
  created|draft)
    effective_build_number="$CURRENT_BUILD_NUMBER"
    ;;
  published)
    info="$APP_PATH/Contents/Info.plist"
    [[ -f "$info" ]] || fail "Missing published app Info.plist: $info"
    effective_build_number="$(plutil -extract CFBundleVersion raw -o - "$info")"
    [[ "$effective_build_number" =~ ^[0-9]+$ ]] ||
      fail "Published app build is not numeric: $effective_build_number"
    ;;
  *)
    fail "Unexpected release state: $RELEASE_STATE"
    ;;
esac

printf 'effective_build_number=%s\n' "$effective_build_number" >>"$GITHUB_OUTPUT"
