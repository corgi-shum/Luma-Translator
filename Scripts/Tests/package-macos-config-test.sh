#!/usr/bin/env bash
# shellcheck disable=SC1091,SC2034
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
output="$(VERSION=9.8.7 bash "$repo_root/Scripts/package-macos.sh" --print-config)"
public_key="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

grep -Fx 'APP_NAME=Luma Translator' <<<"$output" >/dev/null
grep -Fx 'PRODUCT_NAME=LumaTranslator' <<<"$output" >/dev/null
grep -Fx 'BUNDLE_IDENTIFIER=com.luma-translator.app' <<<"$output" >/dev/null
grep -Fx "APP_PATH=$repo_root/dist/Luma Translator.app" <<<"$output" >/dev/null
grep -Fx 'DMG_NAME=Luma-Translator-9.8.7.dmg' <<<"$output" >/dev/null
grep -Fx 'SPARKLE_FEED_URL=' <<<"$output" >/dev/null
grep -Fx 'REQUIRE_UPDATE_CONFIG=0' <<<"$output" >/dev/null

expect_config_failure() {
  local expected_message="$1"
  shift
  local failure_output
  if failure_output="$(env "$@" bash "$repo_root/Scripts/package-macos.sh" --print-config 2>&1)"; then
    echo "expected package configuration to fail" >&2
    exit 1
  fi
  grep -F "$expected_message" <<<"$failure_output" >/dev/null
}

expect_config_failure \
  'REQUIRE_UPDATE_CONFIG=1 requires SPARKLE_FEED_URL.' \
  REQUIRE_UPDATE_CONFIG=1
expect_config_failure \
  'REQUIRE_UPDATE_CONFIG must be 0 or 1.' \
  REQUIRE_UPDATE_CONFIG=true
expect_config_failure \
  'REQUIRE_UPDATE_CONFIG=1 requires SPARKLE_PUBLIC_ED_KEY.' \
  REQUIRE_UPDATE_CONFIG=1 \
  SPARKLE_FEED_URL=https://example.com/appcast.xml
expect_config_failure \
  'SPARKLE_FEED_URL must use HTTPS.' \
  SPARKLE_FEED_URL=http://example.com/appcast.xml \
  SPARKLE_PUBLIC_ED_KEY="$public_key"
expect_config_failure \
  'SPARKLE_FEED_URL must be a valid HTTPS URL with a host.' \
  'SPARKLE_FEED_URL=https://[' \
  SPARKLE_PUBLIC_ED_KEY="$public_key"
expect_config_failure \
  'SPARKLE_FEED_URL must be a valid HTTPS URL with a host.' \
  SPARKLE_FEED_URL=https:// \
  SPARKLE_PUBLIC_ED_KEY="$public_key"
expect_config_failure \
  'SPARKLE_FEED_URL must be a valid HTTPS URL with a host.' \
  'SPARKLE_FEED_URL=https://example.com/app cast.xml' \
  SPARKLE_PUBLIC_ED_KEY="$public_key"
expect_config_failure \
  'SPARKLE_FEED_URL and SPARKLE_PUBLIC_ED_KEY must be configured together.' \
  SPARKLE_FEED_URL=https://example.com/appcast.xml
expect_config_failure \
  'SPARKLE_FEED_URL and SPARKLE_PUBLIC_ED_KEY must be configured together.' \
  SPARKLE_PUBLIC_ED_KEY="$public_key"

configured_output="$(
  SPARKLE_FEED_URL=https://github.com/luma-translator/releases/latest/download/appcast.xml \
  SPARKLE_PUBLIC_ED_KEY="$public_key" \
  REQUIRE_UPDATE_CONFIG=1 \
  bash "$repo_root/Scripts/package-macos.sh" --print-config
)"
grep -Fx 'SPARKLE_FEED_URL=https://github.com/luma-translator/releases/latest/download/appcast.xml' <<<"$configured_output" >/dev/null
grep -Fx 'REQUIRE_UPDATE_CONFIG=1' <<<"$configured_output" >/dev/null

rendered_plist="$(mktemp)"
trap 'rm -f "$rendered_plist"' EXIT
SPARKLE_FEED_URL=https://example.com/appcast.xml
SPARKLE_PUBLIC_ED_KEY="$public_key"
REQUIRE_UPDATE_CONFIG=1
source "$repo_root/Scripts/package-macos.sh"
RESOURCES_DIR="$repo_root/Packaging/Resources"
render_info_plist "$rendered_plist"
[[ "$(plutil -extract SUFeedURL raw -o - "$rendered_plist")" == "https://example.com/appcast.xml" ]]
[[ "$(plutil -extract SUPublicEDKey raw -o - "$rendered_plist")" == "$public_key" ]]
[[ "$(plutil -extract SUVerifyUpdateBeforeExtraction raw -o - "$rendered_plist")" == "true" ]]
[[ "$(plutil -extract SURequireSignedFeed raw -o - "$rendered_plist")" == "true" ]]
apple_events_usage_description="$(
  plutil -extract NSAppleEventsUsageDescription raw -o - "$rendered_plist"
)"
[[ "$apple_events_usage_description" == \
  "Luma Translator uses browser automation to read selected text for translation." ]]

app_icon="$repo_root/Packaging/Resources/AppIcon.svg"
app_menu_icon="$repo_root/Sources/LumaTranslator/Resources/MenuBarIcon.svg"
panel_menu_icon="$repo_root/Sources/LumaTranslatorPanel/Resources/MenuBarIcon.svg"

grep -F 'id="lumaPrismGradient"' "$app_icon" >/dev/null
grep -F 'aria-label="Luma Translator LT monogram"' "$app_icon" >/dev/null
grep -F 'aria-label="Luma Translator LT monogram"' "$app_menu_icon" >/dev/null
cmp -s "$app_menu_icon" "$panel_menu_icon"

echo "package-macos config tests passed"
