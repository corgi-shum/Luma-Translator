#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_REF_NAME:?GITHUB_REF_NAME is required}"
: "${VERSION:?VERSION is required}"
: "${DMG_PATH:?DMG_PATH is required}"
: "${RELEASE_NOTES_PATH:?RELEASE_NOTES_PATH is required}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

[[ -f "$DMG_PATH" ]] || {
  printf 'error: Missing DMG: %s\n' "$DMG_PATH" >&2
  exit 1
}
[[ -f "$RELEASE_NOTES_PATH" ]] || {
  printf 'error: Missing release notes: %s\n' "$RELEASE_NOTES_PATH" >&2
  exit 1
}

title="Luma Translator $VERSION"
if is_draft="$(gh release view "$GITHUB_REF_NAME" --json isDraft --jq '.isDraft')"; then
  case "$is_draft" in
    true)
      gh release edit "$GITHUB_REF_NAME" \
        --title "$title" \
        --notes-file "$RELEASE_NOTES_PATH"
      gh release upload "$GITHUB_REF_NAME" "$DMG_PATH" --clobber
      release_state="draft"
      ;;
    false)
      gh release download "$GITHUB_REF_NAME" \
        --pattern "$(basename "$DMG_PATH")" \
        --output "$DMG_PATH" \
        --clobber
      release_state="published"
      ;;
    *)
      printf 'error: Unexpected release draft state: %s\n' "$is_draft" >&2
      exit 1
      ;;
  esac
else
  gh release create "$GITHUB_REF_NAME" \
    "$DMG_PATH" \
    --draft \
    --verify-tag \
    --title "$title" \
    --notes-file "$RELEASE_NOTES_PATH"
  release_state="created"
fi

printf 'release_state=%s\n' "$release_state" >>"$GITHUB_OUTPUT"
