#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

: "${APP_PATH:?APP_PATH is required}"
: "${DMG_PATH:?DMG_PATH is required}"
: "${VERSION:?VERSION is required}"
: "${BUILD_NUMBER:?BUILD_NUMBER is required}"
: "${RELEASE_STATE:?RELEASE_STATE is required}"
: "${EXPECTED_ASSET_URL:?EXPECTED_ASSET_URL is required}"

case "$RELEASE_STATE" in
  created|draft|published) ;;
  *) fail "Unexpected release state: $RELEASE_STATE" ;;
esac
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || fail "Workflow build is not numeric: $BUILD_NUMBER"

info="$APP_PATH/Contents/Info.plist"
[[ -f "$info" && -f "$DMG_PATH" ]] || fail "App and DMG must exist."
marketing_version="$(plutil -extract CFBundleShortVersionString raw -o - "$info")"
[[ "$marketing_version" == "$VERSION" ]] ||
  fail "Marketing version $marketing_version does not match release version $VERSION"

app_build="$(plutil -extract CFBundleVersion raw -o - "$info")"
[[ "$app_build" =~ ^[0-9]+$ ]] || fail "App build is not numeric: $app_build"
[[ "$app_build" == "$BUILD_NUMBER" ]] ||
  fail "App build $app_build does not match workflow build $BUILD_NUMBER"

if [[ -z "${EXISTING_APPCAST_PATH:-}" ]]; then
  exit 0
fi
[[ -f "$EXISTING_APPCAST_PATH" ]] ||
  fail "Missing existing appcast: $EXISTING_APPCAST_PATH"
xmllint --noout "$EXISTING_APPCAST_PATH"

item_xpath='/*[local-name()="rss"]/*[local-name()="channel"]/*[local-name()="item"][1]'
published_build="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"version\"])" \
  "$EXISTING_APPCAST_PATH")"
[[ "$published_build" =~ ^[0-9]+$ ]] ||
  fail "Existing appcast published build is not numeric: $published_build"

if ((10#$published_build > 10#$BUILD_NUMBER)); then
  fail "Published build $published_build is newer than current build $BUILD_NUMBER"
fi

if [[ "$RELEASE_STATE" != "published" ]]; then
  ((10#$BUILD_NUMBER > 10#$published_build)) ||
    fail "Non-published release build $BUILD_NUMBER must be greater than published build $published_build"
  exit 0
fi

if ((10#$published_build < 10#$BUILD_NUMBER)); then
  exit 0
fi

feed_url="$(xmllint --xpath \
  "string($item_xpath/*[local-name()=\"enclosure\"]/@url)" \
  "$EXISTING_APPCAST_PATH")"
[[ "$feed_url" == "$EXPECTED_ASSET_URL" ]] ||
  fail "Existing appcast asset URL does not match the release asset"

: "${SIGN_UPDATE_PATH:?SIGN_UPDATE_PATH is required for equal-build validation}"
: "${SPARKLE_PRIVATE_KEY:?SPARKLE_PRIVATE_KEY is required for equal-build validation}"
private_key="$SPARKLE_PRIVATE_KEY"
unset SPARKLE_PRIVATE_KEY
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
env \
  APP_PATH="$APP_PATH" \
  APPCAST_PATH="$EXISTING_APPCAST_PATH" \
  DMG_PATH="$DMG_PATH" \
  EXPECTED_BUILD_NUMBER="$BUILD_NUMBER" \
  SIGN_UPDATE_PATH="$SIGN_UPDATE_PATH" \
  SPARKLE_PRIVATE_KEY="$private_key" \
  "$repo_root/Scripts/validate-sparkle-release.sh"
unset private_key
