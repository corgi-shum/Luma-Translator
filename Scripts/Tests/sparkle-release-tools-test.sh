#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail
export private_key=old

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export EXPECTED_BUILD_NUMBER=42
generator="$repo_root/Scripts/generate-sparkle-appcast.sh"
validator="$repo_root/Scripts/validate-sparkle-release.sh"
tmp="$(mktemp -d)"
sparkle_generator="$tmp/generate_appcast"
sparkle_verifier="$tmp/sign_update"
output_dir="$repo_root/dist/sparkle-release-tools-test-$$"

cleanup() {
  rm -f "$repo_root/appcast.xml"
  rm -rf "$output_dir"
  rm -rf "$tmp"
}
trap cleanup EXIT

if "$generator" >/dev/null 2>&1; then
  echo "generator accepted missing configuration" >&2
  exit 1
fi

touch "$tmp/Luma-Translator-1.2.3.dmg"
printf '# Version 1.2.3\n' >"$tmp/release-notes.md"
if DMG_PATH="$tmp/Luma-Translator-1.2.3.dmg" \
   RELEASE_NOTES_PATH="$tmp/release-notes.md" \
   DOWNLOAD_URL_PREFIX="https://downloads.example.test/releases/" \
   RELEASE_NOTES_URL_PREFIX="https://example.test/notes/" \
   "$generator" >/dev/null 2>&1; then
  echo "generator accepted a missing key" >&2
  exit 1
fi

cat >"$sparkle_generator" <<'FAKE_GENERATOR'
#!/usr/bin/env bash
set -euo pipefail
if env | grep -Eq '^(SPARKLE_PRIVATE_KEY|private_key)='; then
  echo "private key leaked through the generator environment" >&2
  exit 1
fi
key="$(cat)"
[[ "$key" == "test-private-key" ]]
printf '%s\n' "$@" >"$FAKE_ARGUMENTS_PATH"
output_path=
while (($#)); do
  if [[ "$1" == "-o" ]]; then
    output_path="$2"
    break
  fi
  shift
done
[[ -n "$output_path" ]]
printf '<rss>signed feed</rss>\n' >"$output_path"
FAKE_GENERATOR
chmod +x "$sparkle_generator"

expect_failure() {
  local expected_message="$1"
  shift
  local failure_output
  if failure_output="$(env "$@" "$generator" 2>&1)"; then
    echo "generator unexpectedly succeeded: $expected_message" >&2
    exit 1
  fi
  grep -F "$expected_message" <<<"$failure_output" >/dev/null
}

common_environment=(
  "DMG_PATH=$tmp/Luma-Translator-1.2.3.dmg"
  "RELEASE_NOTES_PATH=$tmp/release-notes.md"
  "DOWNLOAD_URL_PREFIX=https://downloads.example.test/releases/"
  "RELEASE_NOTES_URL_PREFIX=https://example.test/notes/"
  "SPARKLE_PRIVATE_KEY=test-private-key"
  "GENERATE_APPCAST_PATH=$sparkle_generator"
)

expect_failure "OUTPUT_DIR must be inside" \
  "${common_environment[@]}" \
  "OUTPUT_DIR=$tmp/external-output"

overlap_dir="$repo_root/dist/sparkle-release-tools-overlap-$$"
mkdir -p "$overlap_dir"
cp "$tmp/Luma-Translator-1.2.3.dmg" "$overlap_dir/update.dmg"
expect_failure "DMG_PATH must not be inside OUTPUT_DIR." \
  "${common_environment[@]}" \
  "DMG_PATH=$overlap_dir/update.dmg" \
  "OUTPUT_DIR=$overlap_dir"
rm -rf "$overlap_dir"

FAKE_ARGUMENTS_PATH="$tmp/arguments" \
DMG_PATH="$tmp/Luma-Translator-1.2.3.dmg" \
RELEASE_NOTES_PATH="$tmp/release-notes.md" \
DOWNLOAD_URL_PREFIX="https://downloads.example.test/releases/" \
RELEASE_NOTES_URL_PREFIX="https://example.test/notes/" \
SPARKLE_PRIVATE_KEY="test-private-key" \
GENERATE_APPCAST_PATH="$sparkle_generator" \
OUTPUT_DIR="$output_dir" \
"$generator" >/dev/null

[[ ! -e "$output_dir/Luma-Translator-1.2.3.dmg" ]]
cmp "$tmp/release-notes.md" "$output_dir/Luma-Translator-1.2.3.md"
grep -Fx -- '--ed-key-file' "$tmp/arguments" >/dev/null
grep -Fx -- '-' "$tmp/arguments" >/dev/null
grep -Fx -- '--maximum-deltas' "$tmp/arguments" >/dev/null
grep -Fx -- '0' "$tmp/arguments" >/dev/null
grep -Fx -- '--maximum-versions' "$tmp/arguments" >/dev/null
grep -Fx -- '3' "$tmp/arguments" >/dev/null
grep -Fx -- 'https://downloads.example.test/releases/' "$tmp/arguments" >/dev/null
grep -Fx -- 'https://example.test/notes/' "$tmp/arguments" >/dev/null
grep -Fx -- '-o' "$tmp/arguments" >/dev/null
grep -Fx -- "$output_dir/appcast.xml" "$tmp/arguments" >/dev/null
grep -F '<rss>signed feed</rss>' "$output_dir/appcast.xml" >/dev/null
[[ ! -e "$repo_root/appcast.xml" ]]

app_path="$tmp/Luma Translator.app"
info_plist="$app_path/Contents/Info.plist"
dmg_path="$tmp/Luma-Translator.dmg"
appcast_path="$tmp/appcast.xml"
mkdir -p "$app_path/Contents"
cat >"$info_plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleVersion</key>
  <string>42</string>
</dict>
</plist>
PLIST
printf 'release archive\n' >"$dmg_path"
dmg_length="$(stat -f %z "$dmg_path")"

write_appcast() {
  local version="$1"
  local length="$2"
  local signature="$3"
  local url="$4"
  cat >"$appcast_path" <<APPCAST
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <item>
      <sparkle:version>$version</sparkle:version>
      <enclosure url="$url" length="$length" sparkle:edSignature="$signature" />
    </item>
  </channel>
</rss>
APPCAST
}

expect_validator_failure() {
  local expected_message="$1"
  shift
  local failure_output
  if failure_output="$(env \
      APP_PATH="$app_path" \
      APPCAST_PATH="$appcast_path" \
      DMG_PATH="$dmg_path" \
      SPARKLE_PRIVATE_KEY="test-private-key" \
      SIGN_UPDATE_PATH="$sparkle_verifier" \
      "$@" \
      "$validator" 2>&1)"; then
    echo "validator unexpectedly succeeded: $expected_message" >&2
    exit 1
  fi
  grep -F "$expected_message" <<<"$failure_output" >/dev/null
}

expect_command_failure() {
  local description="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "command unexpectedly succeeded: $description" >&2
    exit 1
  fi
}

cat >"$sparkle_verifier" <<'FAKE_VERIFIER'
#!/usr/bin/env bash
set -euo pipefail
if env | grep -Eq '^(SPARKLE_PRIVATE_KEY|private_key)='; then
  echo "private key leaked through the verifier environment" >&2
  exit 1
fi
key="$(cat)"
[[ "$key" == "test-private-key" ]]
call=1
[[ ! -e "$FAKE_VERIFY_COUNT" ]] || call="$(( $(cat "$FAKE_VERIFY_COUNT") + 1 ))"
printf '%s\n' "$call" >"$FAKE_VERIFY_COUNT"
printf '%s\n' "$@" >"$FAKE_VERIFY_ARGUMENTS.$call"
if [[ "${FAKE_VERIFY_FAIL_CALL:-}" == "$call" ]]; then
  exit 9
fi
FAKE_VERIFIER
chmod +x "$sparkle_verifier"

write_appcast 42 "$dmg_length" test-signature https://downloads.example.test/Luma-Translator.dmg
for missing_input in \
  APP_PATH \
  APPCAST_PATH \
  DMG_PATH \
  SIGN_UPDATE_PATH \
  SPARKLE_PRIVATE_KEY; do
  expect_command_failure "missing $missing_input" \
    env \
      APP_PATH="$app_path" \
      APPCAST_PATH="$appcast_path" \
      DMG_PATH="$dmg_path" \
      SPARKLE_PRIVATE_KEY="test-private-key" \
      SIGN_UPDATE_PATH="$sparkle_verifier" \
      bash -c 'unset "$1"; exec "$2"' _ "$missing_input" "$validator"
done

expect_validator_failure "App, appcast, and DMG must exist." \
  "DMG_PATH=$tmp/missing.dmg"

non_executable_verifier="$tmp/non-executable-sign-update"
touch "$non_executable_verifier"
expect_validator_failure "SIGN_UPDATE_PATH must be an executable" \
  "SIGN_UPDATE_PATH=$non_executable_verifier"

cp "$info_plist" "$tmp/valid-info.plist"
printf 'not a plist\n' >"$info_plist"
expect_command_failure "invalid Info.plist" \
  env APP_PATH="$app_path" \
    APPCAST_PATH="$appcast_path" \
    DMG_PATH="$dmg_path" \
    SPARKLE_PRIVATE_KEY="test-private-key" \
    SIGN_UPDATE_PATH="$sparkle_verifier" \
    "$validator"
cp "$tmp/valid-info.plist" "$info_plist"

printf '<rss><channel>\n' >"$appcast_path"
expect_command_failure "invalid appcast XML" \
  env APP_PATH="$app_path" \
    APPCAST_PATH="$appcast_path" \
    DMG_PATH="$dmg_path" \
    SPARKLE_PRIVATE_KEY="test-private-key" \
    SIGN_UPDATE_PATH="$sparkle_verifier" \
    "$validator"

write_appcast 41 "$dmg_length" test-signature https://downloads.example.test/Luma-Translator.dmg
expect_validator_failure "does not match appcast build"

write_appcast 42 999 test-signature https://downloads.example.test/Luma-Translator.dmg
expect_validator_failure "does not match appcast length"

write_appcast 42 "$dmg_length" "" https://downloads.example.test/Luma-Translator.dmg
expect_validator_failure "Missing EdDSA signature."

write_appcast 42 "$dmg_length" test-signature http://downloads.example.test/Luma-Translator.dmg
expect_validator_failure "Enclosure URL must use HTTPS."

write_appcast 42 "$dmg_length" test-signature https://downloads.example.test/Luma-Translator.dmg
FAKE_VERIFY_COUNT="$tmp/verify-count" \
FAKE_VERIFY_ARGUMENTS="$tmp/verify-arguments" \
APP_PATH="$app_path" \
APPCAST_PATH="$appcast_path" \
DMG_PATH="$dmg_path" \
SPARKLE_PRIVATE_KEY="test-private-key" \
SIGN_UPDATE_PATH="$sparkle_verifier" \
"$validator" >/dev/null

[[ "$(cat "$tmp/verify-count")" == 2 ]]
diff -u <(printf '%s\n' --verify --ed-key-file - "$dmg_path" test-signature) \
  "$tmp/verify-arguments.1"
diff -u <(printf '%s\n' --verify --ed-key-file - "$appcast_path") \
  "$tmp/verify-arguments.2"

rm -f "$tmp/verify-count" "$tmp/verify-arguments."*
expect_command_failure "archive signature verifier failure" \
  env FAKE_VERIFY_COUNT="$tmp/verify-count" \
    FAKE_VERIFY_ARGUMENTS="$tmp/verify-arguments" \
    FAKE_VERIFY_FAIL_CALL=1 \
    APP_PATH="$app_path" \
    APPCAST_PATH="$appcast_path" \
    DMG_PATH="$dmg_path" \
    SPARKLE_PRIVATE_KEY="test-private-key" \
    SIGN_UPDATE_PATH="$sparkle_verifier" \
    "$validator"
[[ "$(cat "$tmp/verify-count")" == 1 ]]
[[ ! -e "$tmp/verify-arguments.2" ]]

rm -f "$tmp/verify-count" "$tmp/verify-arguments."*
expect_command_failure "feed signature verifier failure" \
  env FAKE_VERIFY_COUNT="$tmp/verify-count" \
    FAKE_VERIFY_ARGUMENTS="$tmp/verify-arguments" \
    FAKE_VERIFY_FAIL_CALL=2 \
    APP_PATH="$app_path" \
    APPCAST_PATH="$appcast_path" \
    DMG_PATH="$dmg_path" \
    SPARKLE_PRIVATE_KEY="test-private-key" \
    SIGN_UPDATE_PATH="$sparkle_verifier" \
    "$validator"
[[ "$(cat "$tmp/verify-count")" == 2 ]]

printf 'sparkle release tool contract tests passed\n'
