#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
helper="$repo_root/Scripts/prepare-github-release.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

mkdir -p "$tmp/bin"
fake_gh="$tmp/bin/gh"
commands="$tmp/commands"

cat >"$fake_gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$FAKE_GH_COMMANDS"

case "$1 $2" in
  "release view")
    case "$FAKE_RELEASE_STATE" in
      missing) exit 1 ;;
      draft) printf 'true\n' ;;
      published) printf 'false\n' ;;
    esac
    ;;
  "release download")
    output=""
    while (($#)); do
      if [[ "$1" == "--output" ]]; then
        output="$2"
        break
      fi
      shift
    done
    [[ -n "$output" ]]
    cp "$FAKE_PUBLISHED_ASSET" "$output"
    ;;
esac
FAKE_GH
chmod +x "$fake_gh"

run_case() {
  local state="$1"
  local case_dir="$tmp/$state"
  mkdir -p "$case_dir"
  : >"$commands"
  printf 'local dmg for %s\n' "$state" >"$case_dir/update.dmg"
  printf '# Release notes\n' >"$case_dir/notes.md"
  printf 'published dmg\n' >"$case_dir/published.dmg"
  : >"$case_dir/output"

  PATH="$tmp/bin:$PATH" \
  FAKE_GH_COMMANDS="$commands" \
  FAKE_RELEASE_STATE="$state" \
  FAKE_PUBLISHED_ASSET="$case_dir/published.dmg" \
  GITHUB_OUTPUT="$case_dir/output" \
  GITHUB_REF_NAME="v1.2.3" \
  VERSION="1.2.3" \
  DMG_PATH="$case_dir/update.dmg" \
  RELEASE_NOTES_PATH="$case_dir/notes.md" \
    "$helper"
}

run_case missing
grep -Fx 'release_state=created' "$tmp/missing/output" >/dev/null ||
  fail "missing release must report created"
grep -F 'release view v1.2.3 --json isDraft --jq .isDraft' "$commands" >/dev/null ||
  fail "missing release must be inspected"
grep -F 'release create v1.2.3' "$commands" >/dev/null ||
  fail "missing release must be created"
if grep -E '^release (upload|edit|download) ' "$commands" >/dev/null; then
  fail "missing release used an unexpected resume command"
fi

run_case draft
grep -Fx 'release_state=draft' "$tmp/draft/output" >/dev/null ||
  fail "draft release must report draft"
grep -F 'release edit v1.2.3' "$commands" >/dev/null ||
  fail "draft release metadata must be refreshed"
grep -F 'release upload v1.2.3 ' "$commands" | grep -F -- '--clobber' >/dev/null ||
  fail "draft release asset must be uploaded with --clobber"
if grep -E '^release (create|download) ' "$commands" >/dev/null; then
  fail "draft release used an unexpected create or download command"
fi

run_case published
grep -Fx 'release_state=published' "$tmp/published/output" >/dev/null ||
  fail "published release must report published"
grep -F 'release download v1.2.3' "$commands" | grep -F -- '--output' >/dev/null ||
  fail "published release asset must be downloaded"
cmp "$tmp/published/published.dmg" "$tmp/published/update.dmg" ||
  fail "published asset was not reused at DMG_PATH"
if grep -E '^release (create|upload|edit) ' "$commands" >/dev/null; then
  fail "published release must not be mutated"
fi

printf 'prepare GitHub release tests passed\n'
