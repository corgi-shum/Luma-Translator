#!/usr/bin/env bash
# shellcheck disable=SC1091,SC2030,SC2031,SC2034
set -euo pipefail

if [[ $# -gt 1 ]]; then
  echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--onboarding|--print-config]" >&2
  exit 2
fi

MODE="${1:-run}"
PRODUCT_NAME="LumaTranslator"
PROCESS_NAME="LumaTranslatorDev"
APP_DISPLAY_NAME="Luma Translator Dev"
BUNDLE_ID="com.luma-translator.app.debug"
PREFERENCES_DOMAIN="$BUNDLE_ID"
CONFIGURATION="debug"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_DISPLAY_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
INFO_PLIST="$CONTENTS_DIR/Info.plist"
APP_BINARY="$MACOS_DIR/$PROCESS_NAME"
APP_ICON_SOURCE="$ROOT_DIR/Packaging/Resources/AppIcon.svg"

stop_app() {
  pkill -x "$PROCESS_NAME" >/dev/null 2>&1 || true
  for _ in {1..20}; do
    pgrep -x "$PROCESS_NAME" >/dev/null || return 0
    sleep 0.1
  done
  pkill -9 -x "$PROCESS_NAME" >/dev/null 2>&1 || true
  for _ in {1..20}; do
    pgrep -x "$PROCESS_NAME" >/dev/null || return 0
    sleep 0.1
  done
  echo "error: $APP_DISPLAY_NAME did not terminate after SIGKILL" >&2
  return 1
}

generate_app_icon() (
  source "$ROOT_DIR/Scripts/package-macos.sh"
  APP_PATH="$APP_BUNDLE"
  RESOURCES_DIR="$ROOT_DIR/Packaging/Resources"
  WORK_DIR="$ROOT_DIR/.packaging-build/dev-icon"
  create_icns
)

build_bundle() {
  cd "$ROOT_DIR"
  swift build -c "$CONFIGURATION" --product "$PRODUCT_NAME"

  local build_dir
  build_dir="$(swift build -c "$CONFIGURATION" --show-bin-path)"
  local built_binary="$build_dir/$PRODUCT_NAME"
  local sparkle_framework="$build_dir/Sparkle.framework"

  [[ -x "$built_binary" ]] || {
    echo "error: missing executable at $built_binary" >&2
    return 1
  }
  [[ -d "$sparkle_framework" ]] || {
    echo "error: missing Sparkle framework at $sparkle_framework" >&2
    return 1
  }

  rm -rf "$APP_BUNDLE"
  mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
  cp "$built_binary" "$APP_BINARY"
  chmod +x "$APP_BINARY"
  cp -R "$sparkle_framework" "$MACOS_DIR/"

  find "$build_dir" -maxdepth 1 -type d -name 'LumaTranslator_*.bundle' -print0 |
    while IFS= read -r -d '' bundle; do
      cp -R "$bundle" "$RESOURCES_DIR/"
    done

  cp "$ROOT_DIR/Packaging/Resources/Info.plist.in" "$INFO_PLIST"
  plutil -replace CFBundleExecutable -string "$PROCESS_NAME" "$INFO_PLIST"
  plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$INFO_PLIST"
  plutil -replace CFBundleDisplayName -string "$APP_DISPLAY_NAME" "$INFO_PLIST"
  plutil -replace CFBundleName -string "$APP_DISPLAY_NAME" "$INFO_PLIST"
  plutil -replace CFBundleShortVersionString -string "$VERSION" "$INFO_PLIST"
  plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$INFO_PLIST"
  plutil -replace NSPrincipalClass -string "NSApplication" "$INFO_PLIST"
  plutil -lint "$INFO_PLIST" >/dev/null
  generate_app_icon
}

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

verify_app() {
  for _ in {1..100}; do
    if pgrep -x "$PROCESS_NAME" >/dev/null; then
      echo "Verified $APP_DISPLAY_NAME process."
      return 0
    fi
    sleep 0.1
  done
  echo "error: $APP_DISPLAY_NAME did not launch" >&2
  return 1
}

case "$MODE" in
  run|--debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify|--onboarding|onboarding|--print-config) ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--onboarding|--print-config]" >&2
    exit 2
    ;;
esac

if [[ "$MODE" == "--print-config" ]]; then
  printf 'APP_DISPLAY_NAME=%s\n' "$APP_DISPLAY_NAME"
  printf 'BUNDLE_ID=%s\n' "$BUNDLE_ID"
  printf 'PROCESS_NAME=%s\n' "$PROCESS_NAME"
  printf 'APP_BUNDLE=%s\n' "$APP_BUNDLE"
  printf 'PREFERENCES_DOMAIN=%s\n' "$PREFERENCES_DOMAIN"
  printf 'VERSION=%s\n' "$VERSION"
  printf 'BUILD_NUMBER=%s\n' "$BUILD_NUMBER"
  printf 'APP_ICON_SOURCE=%s\n' "$APP_ICON_SOURCE"
  exit 0
fi

stop_app

if [[ "$MODE" == "--onboarding" || "$MODE" == "onboarding" ]]; then
  "$ROOT_DIR/Scripts/reset-onboarding.sh"
fi

build_bundle

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$PROCESS_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact \
      --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    verify_app
    ;;
  --onboarding|onboarding)
    open_app
    verify_app
    ;;
esac
