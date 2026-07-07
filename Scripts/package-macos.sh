#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Luma Translator"
PRODUCT_NAME="LumaTranslator"
BUNDLE_IDENTIFIER="${BUNDLE_IDENTIFIER:-com.luma-translator.app}"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
CONFIGURATION="${CONFIGURATION:-release}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGING_DIR="$REPO_ROOT/Packaging"
RESOURCES_DIR="$PACKAGING_DIR/Resources"
ENTITLEMENTS_PATH="$RESOURCES_DIR/LumaTranslator.entitlements"
DIST_DIR="$REPO_ROOT/dist"
WORK_DIR="$REPO_ROOT/.packaging-build"
APP_PATH="$DIST_DIR/$APP_NAME.app"
DMG_NAME="Luma-Translator-$VERSION.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
VOLUME_NAME="Luma-Translator"
DMG_STAGING_DIR="$WORK_DIR/dmg-staging"
DMG_RW_PATH="$WORK_DIR/$APP_NAME-rw.dmg"
DMG_MOUNT_POINT="$WORK_DIR/mount-$VOLUME_NAME"
MOUNTED_DMG_VOLUME=""
NOTARIZE="${NOTARIZE:-0}"
DEVELOPER_ID_APPLICATION="${DEVELOPER_ID_APPLICATION:-}"
NOTARYTOOL_PROFILE="${NOTARYTOOL_PROFILE:-}"
SPARKLE_FEED_URL="${SPARKLE_FEED_URL:-}"
SPARKLE_PUBLIC_ED_KEY="${SPARKLE_PUBLIC_ED_KEY:-}"
REQUIRE_UPDATE_CONFIG="${REQUIRE_UPDATE_CONFIG:-0}"

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_tool() {
  command -v "$1" >/dev/null 2>&1 || fail "Required tool '$1' was not found."
}

validate_sparkle_feed_url() {
  require_tool ruby
  ruby -ruri -e '
    uri = URI.parse(ARGV.fetch(0))
    exit 1 unless uri.scheme&.downcase == "https"
    exit 1 if uri.host.nil? || uri.host.empty?
  ' "$SPARKLE_FEED_URL" || \
    fail "SPARKLE_FEED_URL must be a valid HTTPS URL with a host."
}

preflight_distribution_settings() {
  case "$REQUIRE_UPDATE_CONFIG" in
    0|1) ;;
    *) fail "REQUIRE_UPDATE_CONFIG must be 0 or 1." ;;
  esac

  if [[ "$REQUIRE_UPDATE_CONFIG" == "1" ]]; then
    [[ -n "$SPARKLE_FEED_URL" ]] || fail "REQUIRE_UPDATE_CONFIG=1 requires SPARKLE_FEED_URL."
    [[ -n "$SPARKLE_PUBLIC_ED_KEY" ]] || fail "REQUIRE_UPDATE_CONFIG=1 requires SPARKLE_PUBLIC_ED_KEY."
  fi

  if [[ -n "$SPARKLE_FEED_URL" && "$SPARKLE_FEED_URL" != https://* ]]; then
    fail "SPARKLE_FEED_URL must use HTTPS."
  fi

  if [[ -n "$SPARKLE_FEED_URL" ]]; then
    validate_sparkle_feed_url
  fi

  if [[ -n "$SPARKLE_FEED_URL" && -z "$SPARKLE_PUBLIC_ED_KEY" ]] || \
     [[ -z "$SPARKLE_FEED_URL" && -n "$SPARKLE_PUBLIC_ED_KEY" ]]; then
    fail "SPARKLE_FEED_URL and SPARKLE_PUBLIC_ED_KEY must be configured together."
  fi

  if [[ "$NOTARIZE" == "1" ]]; then
    [[ -n "$DEVELOPER_ID_APPLICATION" ]] || fail "NOTARIZE=1 requires DEVELOPER_ID_APPLICATION."
    [[ -n "$NOTARYTOOL_PROFILE" ]] || fail "NOTARIZE=1 requires NOTARYTOOL_PROFILE."
  fi
}

render_info_plist() {
  local output="$1"
  cp "$RESOURCES_DIR/Info.plist.in" "$output"
  plutil -replace CFBundleExecutable -string "$PRODUCT_NAME" "$output"
  plutil -replace CFBundleIdentifier -string "$BUNDLE_IDENTIFIER" "$output"
  plutil -replace CFBundleShortVersionString -string "$VERSION" "$output"
  plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$output"
  if [[ -n "$SPARKLE_FEED_URL" ]]; then
    plutil -insert SUFeedURL -string "$SPARKLE_FEED_URL" "$output"
    plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_ED_KEY" "$output"
    plutil -insert SUVerifyUpdateBeforeExtraction -bool true "$output"
    plutil -insert SURequireSignedFeed -bool true "$output"
  fi
}

copy_swiftpm_resources() {
  local build_dir="$1"
  local app_resources="$2"
  find "$build_dir" -maxdepth 1 -type d -name 'LumaTranslator_*.bundle' -print0 | while IFS= read -r -d '' bundle; do
    cp -R "$bundle" "$app_resources/"
  done
}

copy_runtime_frameworks() {
  local build_dir="$1"
  local app_macos="$2"
  local sparkle_framework="$build_dir/Sparkle.framework"
  [[ -d "$sparkle_framework" ]] || fail "Missing $sparkle_framework."
  cp -R "$sparkle_framework" "$app_macos/"
}

render_svg_to_png() {
  local source_svg="$1"
  local output_png="$2"
  local size="$3"
  local tmp_dir
  tmp_dir="$(mktemp -d "$WORK_DIR/quicklook.XXXXXX")"

  qlmanage -t -s "$size" -o "$tmp_dir" "$source_svg" >/dev/null 2>&1 || {
    rm -rf "$tmp_dir"
    fail "Failed to render $source_svg."
  }

  local rendered_png=""
  while IFS= read -r -d '' candidate; do
    rendered_png="$candidate"
    break
  done < <(find "$tmp_dir" -type f -name '*.png' -print0)

  [[ -n "$rendered_png" ]] || {
    rm -rf "$tmp_dir"
    fail "qlmanage did not produce a PNG for $source_svg."
  }

  mkdir -p "$(dirname "$output_png")"
  mv "$rendered_png" "$output_png"
  rm -rf "$tmp_dir"
}

resize_png() {
  local source_png="$1"
  local output_png="$2"
  local width="$3"
  local height="$4"

  sips -z "$height" "$width" "$source_png" --out "$output_png" >/dev/null
}

verify_png_dimensions() {
  local png_path="$1"
  local expected_width="$2"
  local expected_height="$3"
  local actual_width
  local actual_height

  actual_width="$(sips -g pixelWidth "$png_path" | awk '/pixelWidth/ {print int($2)}')"
  actual_height="$(sips -g pixelHeight "$png_path" | awk '/pixelHeight/ {print int($2)}')"
  [[ "$actual_width" == "$expected_width" && "$actual_height" == "$expected_height" ]] || \
    fail "Expected $png_path to be ${expected_width}x${expected_height}, got ${actual_width}x${actual_height}."
}

render_svg_to_png_exact() {
  local source_svg="$1"
  local output_png="$2"
  local width="$3"
  local height="$4"
  local tmp_dir
  local rendered_png

  tmp_dir="$(mktemp -d "$WORK_DIR/sips-render.XXXXXX")"
  rendered_png="$tmp_dir/rendered.png"
  sips -s format png "$source_svg" --out "$rendered_png" >/dev/null

  mkdir -p "$(dirname "$output_png")"
  if sips -g pixelWidth -g pixelHeight "$rendered_png" | awk -v width="$width" -v height="$height" '
    /pixelWidth/ { actualWidth = int($2) }
    /pixelHeight/ { actualHeight = int($2) }
    END { exit !(actualWidth == width && actualHeight == height) }
  '; then
    mv "$rendered_png" "$output_png"
  else
    resize_png "$rendered_png" "$output_png" "$width" "$height"
  fi

  rm -rf "$tmp_dir"
  verify_png_dimensions "$output_png" "$width" "$height"
}

create_icns() {
  require_tool qlmanage
  require_tool sips
  require_tool iconutil

  local source_svg="$RESOURCES_DIR/AppIcon.svg"
  local output_icns="$APP_PATH/Contents/Resources/AppIcon.icns"
  local iconset_dir="$WORK_DIR/AppIcon.iconset"
  local source_png="$WORK_DIR/AppIcon-1024.png"

  [[ -f "$source_svg" ]] || fail "Missing $source_svg."
  rm -rf "$iconset_dir" "$output_icns" "$source_png"
  mkdir -p "$iconset_dir"

  render_svg_to_png "$source_svg" "$source_png" 1024

  sips -z 16 16 "$source_png" --out "$iconset_dir/icon_16x16.png" >/dev/null
  sips -z 32 32 "$source_png" --out "$iconset_dir/icon_16x16@2x.png" >/dev/null
  sips -z 32 32 "$source_png" --out "$iconset_dir/icon_32x32.png" >/dev/null
  sips -z 64 64 "$source_png" --out "$iconset_dir/icon_32x32@2x.png" >/dev/null
  sips -z 128 128 "$source_png" --out "$iconset_dir/icon_128x128.png" >/dev/null
  sips -z 256 256 "$source_png" --out "$iconset_dir/icon_128x128@2x.png" >/dev/null
  sips -z 256 256 "$source_png" --out "$iconset_dir/icon_256x256.png" >/dev/null
  sips -z 512 512 "$source_png" --out "$iconset_dir/icon_256x256@2x.png" >/dev/null
  sips -z 512 512 "$source_png" --out "$iconset_dir/icon_512x512.png" >/dev/null
  sips -z 1024 1024 "$source_png" --out "$iconset_dir/icon_512x512@2x.png" >/dev/null

  iconutil -c icns "$iconset_dir" -o "$output_icns"
}

build_app_bundle() {
  require_tool swift
  require_tool plutil

  rm -rf "$APP_PATH"
  mkdir -p "$DIST_DIR" "$WORK_DIR" "$APP_PATH/Contents/MacOS" "$APP_PATH/Contents/Resources"

  swift build -c "$CONFIGURATION" --product "$PRODUCT_NAME"
  local build_dir
  build_dir="$(swift build -c "$CONFIGURATION" --show-bin-path)"
  local executable="$build_dir/$PRODUCT_NAME"
  [[ -x "$executable" ]] || fail "Built executable was not found at $executable."

  cp "$executable" "$APP_PATH/Contents/MacOS/$PRODUCT_NAME"
  chmod 755 "$APP_PATH/Contents/MacOS/$PRODUCT_NAME"
  render_info_plist "$APP_PATH/Contents/Info.plist"
  plutil -lint "$APP_PATH/Contents/Info.plist" >/dev/null
  copy_swiftpm_resources "$build_dir" "$APP_PATH/Contents/Resources"
  copy_runtime_frameworks "$build_dir" "$APP_PATH/Contents/MacOS"
  create_icns
}

sign_code() {
  local path="$1"
  printf 'Signing %s\n' "$path"
  codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID_APPLICATION" "$path"
}

verify_signature() {
  local path="$1"
  codesign --verify --strict --verbose=2 "$path"
}

sign_swiftpm_resource_bundles() {
  local resources_dir="$APP_PATH/Contents/Resources"

  while IFS= read -r -d '' bundle; do
    sign_code "$bundle"
  done < <(find "$resources_dir" -maxdepth 1 -type d -name '*.bundle' -print0)
}

sign_sparkle_framework() {
  local sparkle_framework="$APP_PATH/Contents/MacOS/Sparkle.framework"
  local sparkle_version_dir="$sparkle_framework/Versions/B"
  [[ -d "$sparkle_framework" ]] || fail "Missing $sparkle_framework."
  [[ -d "$sparkle_version_dir" ]] || fail "Missing $sparkle_version_dir."

  local xpc_service
  for xpc_service in "$sparkle_version_dir"/XPCServices/*.xpc; do
    [[ -e "$xpc_service" ]] || continue
    sign_code "$xpc_service"
    verify_signature "$xpc_service"
  done

  local updater_app="$sparkle_version_dir/Updater.app"
  if [[ -d "$updater_app" ]]; then
    sign_code "$updater_app"
    verify_signature "$updater_app"
  fi

  local autoupdate="$sparkle_version_dir/Autoupdate"
  if [[ -e "$autoupdate" ]]; then
    sign_code "$autoupdate"
    verify_signature "$autoupdate"
  fi

  sign_code "$sparkle_framework"
  verify_signature "$sparkle_framework"
}

sign_app_if_requested() {
  if [[ -z "$DEVELOPER_ID_APPLICATION" ]]; then
    printf 'Skipping code signing because DEVELOPER_ID_APPLICATION is not set.\n'
    return 0
  fi

  require_tool codesign
  [[ -f "$ENTITLEMENTS_PATH" ]] || fail "Missing $ENTITLEMENTS_PATH."
  [[ -d "$APP_PATH" ]] || fail "Missing $APP_PATH."

  sign_swiftpm_resource_bundles
  sign_sparkle_framework

  printf 'Signing %s\n' "$APP_PATH"
  codesign --force --timestamp --options runtime \
    --entitlements "$ENTITLEMENTS_PATH" \
    --sign "$DEVELOPER_ID_APPLICATION" \
    "$APP_PATH"
  codesign --verify --deep --strict --verbose=2 "$APP_PATH"
}

create_dmg_staging_dir() {
  local background_png="$DMG_STAGING_DIR/.background/dmg-background.png"

  rm -rf "$DMG_STAGING_DIR"
  mkdir -p "$DMG_STAGING_DIR/.background"

  cp -R "$APP_PATH" "$DMG_STAGING_DIR/"
  ln -s /Applications "$DMG_STAGING_DIR/Applications"
  render_svg_to_png_exact "$RESOURCES_DIR/dmg-background.svg" "$background_png" 640 400
}

parse_attach_mount_point() {
  local plist="$1"
  local index
  local mount_point

  for index in {0..20}; do
    mount_point="$(printf '%s' "$plist" | plutil -extract "system-entities.$index.mount-point" raw -o - - 2>/dev/null || true)"
    if [[ -n "$mount_point" ]]; then
      printf '%s\n' "$mount_point"
      return 0
    fi
  done

  return 1
}

attach_dmg() {
  local dmg_path="$1"
  local mount_point="$2"
  local output_plist="$3"

  hdiutil attach "$dmg_path" \
    -readwrite \
    -noverify \
    -noautoopen \
    -mountpoint "$mount_point" \
    -plist > "$output_plist"
}

escape_applescript_string() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '%s' "$value"
}

apply_finder_layout() {
  local volume_path="$1"
  local escaped_volume_path
  escaped_volume_path="$(escape_applescript_string "$volume_path")"

  osascript <<APPLESCRIPT || return 1
set mountedDisk to POSIX file "$escaped_volume_path" as alias
tell application "Finder"
  open mountedDisk
  delay 1
  set targetWindow to container window of mountedDisk
  set current view of targetWindow to icon view
  try
    set toolbar visible of targetWindow to false
  end try
  try
    set statusbar visible of targetWindow to false
  end try
  set bounds of targetWindow to {100, 100, 740, 500}
  set theViewOptions to the icon view options of targetWindow
  set arrangement of theViewOptions to not arranged
  set icon size of theViewOptions to 96
  set background picture of theViewOptions to file ".background:dmg-background.png" of mountedDisk
  set position of item "$APP_NAME.app" of mountedDisk to {180, 185}
  set position of item "Applications" of mountedDisk to {460, 185}
  update mountedDisk without registering applications
  delay 1
  close targetWindow
end tell
APPLESCRIPT

  sync
}

cleanup_mounted_dmg() {
  if [[ -n "$MOUNTED_DMG_VOLUME" && -d "$MOUNTED_DMG_VOLUME" ]]; then
    detach_volume "$MOUNTED_DMG_VOLUME" || true
    MOUNTED_DMG_VOLUME=""
  fi
}

detach_volume() {
  local volume_path="$1"
  local attempts=0

  while (( attempts < 5 )); do
    if hdiutil detach "$volume_path" >/dev/null 2>&1; then
      return 0
    fi
    attempts=$((attempts + 1))
    sleep 1
  done

  hdiutil detach "$volume_path" -force >/dev/null
}

create_dmg() {
  require_tool hdiutil
  require_tool osascript
  require_tool qlmanage
  require_tool sips

  [[ -d "$APP_PATH" ]] || fail "Missing $APP_PATH."
  rm -f "$DMG_PATH" "$DMG_RW_PATH"
  rm -rf "$DMG_MOUNT_POINT"
  create_dmg_staging_dir

  hdiutil create \
    -volname "$VOLUME_NAME" \
    -srcfolder "$DMG_STAGING_DIR" \
    -fs HFS+ \
    -format UDRW \
    "$DMG_RW_PATH" >/dev/null

  local attach_plist="$WORK_DIR/dmg-attach.plist"
  local volume_path
  mkdir -p "$DMG_MOUNT_POINT"
  MOUNTED_DMG_VOLUME="$DMG_MOUNT_POINT"
  trap cleanup_mounted_dmg EXIT

  attach_dmg "$DMG_RW_PATH" "$DMG_MOUNT_POINT" "$attach_plist"
  volume_path="$(parse_attach_mount_point "$(cat "$attach_plist")" || true)"
  [[ -n "$volume_path" ]] || fail "Failed to parse mount point for $DMG_RW_PATH."
  MOUNTED_DMG_VOLUME="$volume_path"
  [[ "$volume_path" == "$DMG_MOUNT_POINT" ]] || fail "Mounted $DMG_RW_PATH at $volume_path, expected $DMG_MOUNT_POINT."
  [[ -d "$volume_path" ]] || fail "Mounted volume path does not exist: $volume_path."

  if ! apply_finder_layout "$volume_path"; then
    fail "Failed to apply Finder layout to $volume_path."
  fi

  detach_volume "$volume_path"
  MOUNTED_DMG_VOLUME=""
  trap - EXIT
  hdiutil convert "$DMG_RW_PATH" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null
  hdiutil verify "$DMG_PATH" >/dev/null
}

notarize_if_requested() {
  if [[ "$NOTARIZE" != "1" ]]; then
    printf 'Skipping notarization because NOTARIZE is not 1.\n'
    return 0
  fi

  [[ -n "$DEVELOPER_ID_APPLICATION" ]] || fail "NOTARIZE=1 requires DEVELOPER_ID_APPLICATION."
  [[ -n "$NOTARYTOOL_PROFILE" ]] || fail "NOTARIZE=1 requires NOTARYTOOL_PROFILE."
  require_tool xcrun
  [[ -f "$DMG_PATH" ]] || fail "Missing $DMG_PATH."

  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARYTOOL_PROFILE" --wait
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler validate "$DMG_PATH"
}

main() {
  if [[ "${1:-}" == "--print-config" ]]; then
    preflight_distribution_settings
    printf 'APP_NAME=%s\n' "$APP_NAME"
    printf 'PRODUCT_NAME=%s\n' "$PRODUCT_NAME"
    printf 'BUNDLE_IDENTIFIER=%s\n' "$BUNDLE_IDENTIFIER"
    printf 'APP_PATH=%s\n' "$APP_PATH"
    printf 'DMG_NAME=%s\n' "$DMG_NAME"
    printf 'SPARKLE_FEED_URL=%s\n' "$SPARKLE_FEED_URL"
    printf 'REQUIRE_UPDATE_CONFIG=%s\n' "$REQUIRE_UPDATE_CONFIG"
    return 0
  fi
  [[ -f "$RESOURCES_DIR/Info.plist.in" ]] || fail "Missing $RESOURCES_DIR/Info.plist.in."
  [[ -f "$RESOURCES_DIR/dmg-background.svg" ]] || fail "Missing $RESOURCES_DIR/dmg-background.svg."
  preflight_distribution_settings
  build_app_bundle
  sign_app_if_requested
  create_dmg
  notarize_if_requested
  printf 'Created %s\n' "$APP_PATH"
  printf 'Created %s\n' "$DMG_PATH"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
