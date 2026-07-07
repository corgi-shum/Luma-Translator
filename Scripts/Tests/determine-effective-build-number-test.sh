#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$repo_root/Scripts/determine-effective-build-number.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

make_app() {
  local build="$1"
  local app="$tmp/Luma Translator.app"
  mkdir -p "$app/Contents"
  plutil -create xml1 "$app/Contents/Info.plist"
  plutil -insert CFBundleVersion -string "$build" "$app/Contents/Info.plist"
}

run_case() {
  local state="$1"
  local current="$2"
  local output="$tmp/output"
  : >"$output"
  RELEASE_STATE="$state" \
    CURRENT_BUILD_NUMBER="$current" \
    APP_PATH="$tmp/Luma Translator.app" \
    GITHUB_OUTPUT="$output" \
    "$script"
  sed -n 's/^effective_build_number=//p' "$output"
}

make_app 41
[[ "$(run_case published 42)" == 41 ]]
[[ "$(run_case created 42)" == 42 ]]
[[ "$(run_case draft 42)" == 42 ]]

make_app invalid
if RELEASE_STATE=published \
  CURRENT_BUILD_NUMBER=42 \
  APP_PATH="$tmp/Luma Translator.app" \
  GITHUB_OUTPUT="$tmp/output" \
  "$script" >"$tmp/stdout" 2>"$tmp/stderr"; then
  printf 'published release unexpectedly accepted a nonnumeric app build\n' >&2
  exit 1
fi
grep -F 'Published app build is not numeric: invalid' "$tmp/stderr" >/dev/null

printf 'effective build number tests passed\n'
