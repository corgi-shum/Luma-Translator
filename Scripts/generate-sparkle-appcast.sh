#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

: "${DMG_PATH:?DMG_PATH is required}"
: "${RELEASE_NOTES_PATH:?RELEASE_NOTES_PATH is required}"
: "${DOWNLOAD_URL_PREFIX:?DOWNLOAD_URL_PREFIX is required}"
: "${RELEASE_NOTES_URL_PREFIX:?RELEASE_NOTES_URL_PREFIX is required}"
: "${SPARKLE_PRIVATE_KEY:?SPARKLE_PRIVATE_KEY is required}"
private_key="$SPARKLE_PRIVATE_KEY"
export -n private_key
unset SPARKLE_PRIVATE_KEY

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${OUTPUT_DIR:-$REPO_ROOT/dist/appcast}"
GENERATOR="${GENERATE_APPCAST_PATH:-${SPARKLE_GENERATE_APPCAST:-}}"

canonicalize_path() {
  local path="$1"
  local -a missing_components=()
  local component

  [[ "$path" == /* ]] || path="$PWD/$path"
  while [[ ! -e "$path" ]]; do
    component="$(basename "$path")"
    if ((${#missing_components[@]})); then
      missing_components=("$component" "${missing_components[@]}")
    else
      missing_components=("$component")
    fi
    path="$(dirname "$path")"
  done
  if [[ -d "$path" ]]; then
    path="$(cd "$path" && pwd -P)"
  else
    path="$(realpath "$path")"
  fi
  if ((${#missing_components[@]})); then
    for component in "${missing_components[@]}"; do
      case "$component" in
        .) ;;
        ..) path="$(dirname "$path")" ;;
        *) path="$path/$component" ;;
      esac
    done
  fi
  printf '%s\n' "$path"
}

[[ -f "$DMG_PATH" ]] || fail "Missing DMG: $DMG_PATH"
[[ -f "$RELEASE_NOTES_PATH" ]] ||
  fail "Missing release notes: $RELEASE_NOTES_PATH"
[[ "$DOWNLOAD_URL_PREFIX" == https://* ]] ||
  fail "Download URL must use HTTPS."
[[ "$RELEASE_NOTES_URL_PREFIX" == https://* ]] ||
  fail "Release-notes URL must use HTTPS."
[[ -n "$GENERATOR" ]] ||
  fail "GENERATE_APPCAST_PATH is required."
[[ -x "$GENERATOR" ]] || fail "Sparkle generate_appcast was not found."

mkdir -p "$REPO_ROOT/dist"
dist_root="$(cd "$REPO_ROOT/dist" && pwd -P)"
OUTPUT_DIR="$(canonicalize_path "$OUTPUT_DIR")"
[[ "$OUTPUT_DIR" == "$dist_root/"* ]] ||
  fail "OUTPUT_DIR must be inside $dist_root."

dmg_path_canonical="$(realpath "$DMG_PATH")"
release_notes_path_canonical="$(realpath "$RELEASE_NOTES_PATH")"
[[ "$dmg_path_canonical" != "$OUTPUT_DIR/"* ]] ||
  fail "DMG_PATH must not be inside OUTPUT_DIR."
[[ "$release_notes_path_canonical" != "$OUTPUT_DIR/"* ]] ||
  fail "RELEASE_NOTES_PATH must not be inside OUTPUT_DIR."
if [[ -n "${EXISTING_APPCAST_PATH:-}" ]]; then
  [[ -f "$EXISTING_APPCAST_PATH" ]] ||
    fail "Missing existing appcast: $EXISTING_APPCAST_PATH"
  existing_appcast_path_canonical="$(realpath "$EXISTING_APPCAST_PATH")"
  [[ "$existing_appcast_path_canonical" != "$OUTPUT_DIR/"* ]] ||
    fail "EXISTING_APPCAST_PATH must not be inside OUTPUT_DIR."
fi

rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"
archive_name="$(basename "$DMG_PATH")"
cp "$DMG_PATH" "$OUTPUT_DIR/$archive_name"
cp "$RELEASE_NOTES_PATH" "$OUTPUT_DIR/${archive_name%.dmg}.md"
if [[ -n "${EXISTING_APPCAST_PATH:-}" ]]; then
  cp "$EXISTING_APPCAST_PATH" "$OUTPUT_DIR/appcast.xml"
fi

printf '%s' "$private_key" |
  "$GENERATOR" \
    --ed-key-file - \
    --maximum-deltas 0 \
    --maximum-versions 3 \
    --download-url-prefix "$DOWNLOAD_URL_PREFIX" \
    --release-notes-url-prefix "$RELEASE_NOTES_URL_PREFIX" \
    -o "$OUTPUT_DIR/appcast.xml" \
    "$OUTPUT_DIR"

[[ -s "$OUTPUT_DIR/appcast.xml" ]] || fail "Appcast was not generated."
rm "$OUTPUT_DIR/$archive_name"
printf 'Generated %s\n' "$OUTPUT_DIR/appcast.xml"
