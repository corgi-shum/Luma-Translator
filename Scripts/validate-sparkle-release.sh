#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

: "${APP_PATH:?APP_PATH is required}"
: "${APPCAST_PATH:?APPCAST_PATH is required}"
: "${DMG_PATH:?DMG_PATH is required}"
: "${SIGN_UPDATE_PATH:?SIGN_UPDATE_PATH is required}"
: "${SPARKLE_PRIVATE_KEY:?SPARKLE_PRIVATE_KEY is required for signature validation}"
: "${EXPECTED_BUILD_NUMBER:?EXPECTED_BUILD_NUMBER is required}"
private_key="$SPARKLE_PRIVATE_KEY"
export -n private_key
unset SPARKLE_PRIVATE_KEY

info="$APP_PATH/Contents/Info.plist"
[[ -f "$info" && -f "$APPCAST_PATH" && -f "$DMG_PATH" ]] ||
  fail "App, appcast, and DMG must exist."
[[ -x "$SIGN_UPDATE_PATH" ]] ||
  fail "SIGN_UPDATE_PATH must be an executable Sparkle sign_update."

plutil -lint "$info" >/dev/null
xmllint --noout "$APPCAST_PATH"

item_xpath='/*[local-name()="rss"]/*[local-name()="channel"]/*[local-name()="item"][1]'
build="$(plutil -extract CFBundleVersion raw -o - "$info")"
[[ "$EXPECTED_BUILD_NUMBER" =~ ^[0-9]+$ ]] ||
  fail "Expected build is not numeric: $EXPECTED_BUILD_NUMBER"
[[ "$build" == "$EXPECTED_BUILD_NUMBER" ]] ||
  fail "Bundle build $build does not match expected build $EXPECTED_BUILD_NUMBER."
feed_build="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"version\"])" \
  "$APPCAST_PATH")"
[[ "$build" == "$feed_build" ]] ||
  fail "Bundle build $build does not match appcast build $feed_build."

actual_length="$(stat -f %z "$DMG_PATH")"
feed_length="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"enclosure\"]/@length)" \
  "$APPCAST_PATH")"
[[ "$actual_length" == "$feed_length" ]] ||
  fail "DMG length $actual_length does not match appcast length $feed_length."

feed_url="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"enclosure\"]/@url)" \
  "$APPCAST_PATH")"
[[ "$feed_url" == https://* ]] || fail "Enclosure URL must use HTTPS."

signature="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"enclosure\"]/@*[local-name()=\"edSignature\"])" \
  "$APPCAST_PATH")"
[[ -n "$signature" ]] || fail "Missing EdDSA signature."

printf '%s' "$private_key" |
  "$SIGN_UPDATE_PATH" --verify --ed-key-file - "$DMG_PATH" "$signature"
printf '%s' "$private_key" |
  "$SIGN_UPDATE_PATH" --verify --ed-key-file - "$APPCAST_PATH"

printf 'Validated Sparkle release build %s\n' "$build"
