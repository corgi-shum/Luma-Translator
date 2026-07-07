#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
checker="$repo_root/Scripts/check-sparkle-release-state.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

app="$tmp/Luma Translator.app"
info="$app/Contents/Info.plist"
dmg="$tmp/Luma-Translator-1.2.3.dmg"
appcast="$tmp/appcast.xml"
sign_update="$tmp/sign_update"
expected_url="https://github.com/example/repo/releases/download/v1.2.3/Luma-Translator-1.2.3.dmg"
mkdir -p "$app/Contents"
printf 'release archive\n' >"$dmg"
dmg_length="$(stat -f %z "$dmg")"

cat >"$sign_update" <<'SIGN_UPDATE'
#!/usr/bin/env bash
set -euo pipefail
cat >/dev/null
printf '%s\n' "$*" >>"$SIGN_UPDATE_LOG"
SIGN_UPDATE
chmod +x "$sign_update"

write_info() {
  local version="$1"
  local build="$2"
  plutil -create xml1 "$info"
  plutil -insert CFBundleShortVersionString -string "$version" "$info"
  plutil -insert CFBundleVersion -string "$build" "$info"
}

write_appcast() {
  local build="$1"
  local url="${2:-$expected_url}"
  cat >"$appcast" <<APPCAST
<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <item>
      <sparkle:version>$build</sparkle:version>
      <enclosure url="$url" length="$dmg_length" sparkle:edSignature="test-signature" />
    </item>
  </channel>
</rss>
APPCAST
}

run_checker() {
  local state="$1"
  shift
  APP_PATH="$app" \
  DMG_PATH="$dmg" \
  VERSION="1.2.3" \
  BUILD_NUMBER="42" \
  RELEASE_STATE="$state" \
  EXPECTED_ASSET_URL="$expected_url" \
  EXISTING_APPCAST_PATH="$appcast" \
  SIGN_UPDATE_PATH="$sign_update" \
  SIGN_UPDATE_LOG="$tmp/sign-update.log" \
  SPARKLE_PRIVATE_KEY="test-private-key" \
    "$checker" "$@"
}

expect_failure() {
  local message="$1"
  shift
  local output
  if output="$("$@" 2>&1)"; then
    fail "expected failure containing: $message"
  fi
  grep -F "$message" <<<"$output" >/dev/null ||
    fail "missing failure message '$message': $output"
}

write_info 1.2.3 42
write_appcast 42
: >"$tmp/sign-update.log"
run_checker published
[[ "$(wc -l <"$tmp/sign-update.log" | tr -d ' ')" == "2" ]] ||
  fail "published equal-build rerun must execute the complete validator"

write_info 9.9.9 42
expect_failure "Marketing version 9.9.9 does not match release version 1.2.3" \
  run_checker published

expect_failure "Marketing version 9.9.9 does not match release version 1.2.3" \
  run_checker created

write_info 1.2.3 42
write_appcast 42
expect_failure "Non-published release build 42 must be greater than published build 42" \
  run_checker draft

write_appcast 43
expect_failure "Published build 43 is newer than current build 42" \
  run_checker published

write_appcast not-a-number
expect_failure "Existing appcast published build is not numeric" \
  run_checker published

write_appcast 42 "https://example.invalid/wrong.dmg"
expect_failure "Existing appcast asset URL does not match the release asset" \
  run_checker published

write_info 1.2.3 41
write_appcast 40
expect_failure "App build 41 does not match workflow build 42" \
  run_checker published
expect_failure "App build 41 does not match workflow build 42" \
  run_checker created
expect_failure "App build 41 does not match workflow build 42" \
  run_checker draft

write_info 1.2.3 42
write_appcast 41
: >"$tmp/sign-update.log"
run_checker created
[[ ! -s "$tmp/sign-update.log" ]] ||
  fail "strictly newer created releases must not validate an unrelated old item"

printf 'Sparkle release state tests passed\n'
