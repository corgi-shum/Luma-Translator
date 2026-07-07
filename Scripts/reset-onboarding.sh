#!/usr/bin/env bash
set -euo pipefail

DEFAULTS_BIN="${DEFAULTS_BIN:-/usr/bin/defaults}"
DOMAIN="com.luma-translator.app.debug"
KEY="onboarding.completedVersion"

usage() {
  printf 'usage: %s [--release]\n' "$0" >&2
}

if [[ $# -gt 1 ]]; then
  usage
  exit 2
fi

case "${1:-}" in
  "")
    ;;
  --release)
    DOMAIN="com.luma-translator.app"
    ;;
  *)
    usage
    exit 2
    ;;
esac

if READ_ERROR="$("$DEFAULTS_BIN" read "$DOMAIN" "$KEY" 2>&1 >/dev/null)"; then
  READ_STATUS=0
else
  READ_STATUS=$?
fi

if [[ $READ_STATUS -ne 0 ]]; then
  if [[ "$READ_ERROR" == *"The domain/default pair"* &&
    "$READ_ERROR" == *"does not exist"* ]] ||
    [[ "$READ_ERROR" == *"Domain "* &&
      "$READ_ERROR" == *"does not exist"* ]]; then
    printf 'Onboarding is already reset: domain=%s key=%s\n' "$DOMAIN" "$KEY"
    exit 0
  fi

  printf 'Failed to read onboarding state: domain=%s key=%s\n' \
    "$DOMAIN" "$KEY" >&2
  printf '%s\n' "$READ_ERROR" >&2
  exit "$READ_STATUS"
fi

printf 'Resetting onboarding: domain=%s key=%s\n' "$DOMAIN" "$KEY"
"$DEFAULTS_BIN" delete "$DOMAIN" "$KEY"
printf 'Onboarding reset complete: domain=%s key=%s\n' "$DOMAIN" "$KEY"
