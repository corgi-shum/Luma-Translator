#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
workflow="$repo_root/.github/workflows/release.yml"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

[[ -f "$workflow" ]] || fail "release workflow is missing"

ruby -ryaml -e 'YAML.safe_load(File.read(ARGV.fetch(0)), aliases: true)' "$workflow" ||
  fail "release workflow is not valid YAML"

require_text() {
  local text="$1"
  local message="$2"
  grep -F -- "$text" "$workflow" >/dev/null || fail "$message"
}

line_of() {
  local text="$1"
  grep -nF -- "$text" "$workflow" | head -1 | cut -d: -f1
}

last_line_of() {
  local text="$1"
  grep -nF -- "$text" "$workflow" | tail -1 | cut -d: -f1
}

assert_before() {
  local earlier="$1"
  local later="$2"
  local earlier_line later_line
  earlier_line="$(line_of "$earlier")"
  later_line="$(line_of "$later")"
  [[ -n "$earlier_line" && -n "$later_line" && "$earlier_line" -lt "$later_line" ]] ||
    fail "expected '$earlier' before '$later'"
}

require_text 'tags: ["v[0-9]+.[0-9]+.[0-9]+"]' "release tags must use vX.Y.Z"
require_text 'contents: write' "contents write permission is missing"
require_text 'pages: write' "pages write permission is missing"
require_text 'id-token: write' "id-token write permission is missing"
require_text 'group: release' "release concurrency group is missing"
require_text 'cancel-in-progress: false' "release runs must not cancel in progress"
require_text 'runs-on: macos-15' "release must run on macos-15"
require_text 'fetch-depth: 0' "checkout must fetch full history"
require_text 'BUILD_NUMBER: ${{ github.run_number }}' "build number must use github.run_number"
require_text 'id: effective_build' "effective build number step must expose its output"
require_text 'Scripts/determine-effective-build-number.sh' \
  "effective build number helper is missing"
require_text 'CURRENT_BUILD_NUMBER: ${{ github.run_number }}' \
  "effective build number must begin with the current workflow run number"
require_text 'BUILD_NUMBER: ${{ steps.effective_build.outputs.effective_build_number }}' \
  "release state checks must use the effective build number"
require_text 'EXPECTED_BUILD_NUMBER: ${{ steps.effective_build.outputs.effective_build_number }}' \
  "post-deploy polling must use the effective build number"
require_text "DEVELOPER_ID_APPLICATION: '-'" \
  "release packaging must ad-hoc sign the app for Sparkle appcast generation"
require_text 'Sparkle-2.9.2.tar.xz' "full Sparkle 2.9.2 release archive is not pinned"
require_text '1cb340cbbef04c6c0d162078610c25e2221031d794a3449d89f2f56f4df77c95' \
  "Sparkle archive checksum is not pinned"
require_text 'GENERATE_APPCAST_PATH:' "generator path must be injected explicitly"
require_text 'SIGN_UPDATE_PATH:' "validator tool path must be injected explicitly"
require_text 'Scripts/prepare-github-release.sh' "create-or-resume release helper is missing"
require_text 'id: release' "release preparation step must expose its state"
require_text "if: steps.release.outputs.release_state != 'published'" \
  "only non-published releases may be published"
require_text "if: steps.release.outputs.release_state == 'published'" \
  "published releases must restore the app matching the reused DMG"
require_text 'run: Scripts/check-sparkle-release-state.sh' \
  "release state and existing feed safety checks are missing"
require_text 'RELEASE_STATE: ${{ steps.release.outputs.release_state }}' \
  "release state must be passed to the safety checker"
require_text 'EXPECTED_ASSET_URL:' \
  "the safety checker must receive the exact release asset URL"
require_text 'EXISTING_APPCAST_PATH' "existing appcast must be supplied to preserve entries"
require_text 'releaseNotesLink' "published release notes for retained entries must be preserved"
require_text 'docs/releases/$VERSION.md' "versioned release notes must be required"
require_text 'SPARKLE_PRIVATE_KEY: ${{ secrets.SPARKLE_PRIVATE_KEY }}' \
  "Sparkle private key must come from secrets"
require_text 'unset SPARKLE_PRIVATE_KEY' "private key must be removed from the step environment"
require_text 'actions/configure-pages@' "Pages configuration action is missing"
require_text 'actions/upload-pages-artifact@' "Pages artifact upload is missing"
require_text 'actions/deploy-pages@' "Pages deployment is missing"
require_text 'xmllint --noout' "deployed feed XML validation is missing"

for command in \
  'swift test' \
  'Scripts/Tests/package-macos-config-test.sh' \
  'Scripts/Tests/sparkle-release-tools-test.sh' \
  'Scripts/Tests/prepare-github-release-test.sh' \
  'Scripts/Tests/determine-effective-build-number-test.sh' \
  'Scripts/Tests/check-sparkle-release-state-test.sh' \
  'Scripts/Tests/release-workflow-config-test.sh'; do
  require_text "$command" "required test is missing: $command"
done

assert_before 'swift test' 'Scripts/package-macos.sh'
assert_before 'Scripts/package-macos.sh' 'Scripts/prepare-github-release.sh'
assert_before 'Scripts/prepare-github-release.sh' 'Scripts/generate-sparkle-appcast.sh'
assert_before 'Scripts/determine-effective-build-number.sh' 'run: Scripts/check-sparkle-release-state.sh'
assert_before 'run: Scripts/check-sparkle-release-state.sh' 'Scripts/generate-sparkle-appcast.sh'
assert_before 'Scripts/generate-sparkle-appcast.sh' 'Scripts/validate-sparkle-release.sh'
assert_before 'Scripts/validate-sparkle-release.sh' 'gh release edit'
assert_before 'run: Scripts/check-sparkle-release-state.sh' 'gh release edit'
assert_before 'gh release edit' 'actions/upload-pages-artifact@'
assert_before 'name: Verify public release asset' 'actions/upload-pages-artifact@'
assert_before 'shasum -a 256 "$public_dmg"' 'actions/upload-pages-artifact@'
assert_before 'actions/deploy-pages@' 'name: Verify deployed appcast'

deploy_line="$(line_of 'actions/deploy-pages@')"
final_validator_line="$(last_line_of 'Scripts/validate-sparkle-release.sh')"
[[ "$deploy_line" -lt "$final_validator_line" ]] ||
  fail "the full release validator must run again after Pages deployment"

verify_deployed_line="$(line_of 'name: Verify deployed appcast')"
public_appcast_line="$(last_line_of 'deployed-appcast.xml')"
public_dmg_line="$(last_line_of 'deployed-Luma-Translator-')"
public_dmg_download_line="$(last_line_of '--output "$public_dmg"')"
[[ "$verify_deployed_line" -lt "$public_appcast_line" &&
   "$verify_deployed_line" -lt "$public_dmg_line" &&
   "$public_dmg_line" -lt "$public_dmg_download_line" &&
   "$public_dmg_download_line" -lt "$final_validator_line" ]] ||
  fail "post-deploy verification must download the public appcast and DMG before validation"

if grep -E '(echo|printf|tee).*\$SPARKLE_PRIVATE_KEY' "$workflow" >/dev/null; then
  fail "workflow must not print or redirect the private key"
fi

[[ "$(grep -Ec '^[[:space:]]+BUILD_NUMBER: \$\{\{ github\.run_number \}\}$' "$workflow")" == 1 ]] ||
  fail "only initial packaging may use github.run_number as BUILD_NUMBER"
if grep -F '"$GITHUB_RUN_NUMBER"' "$workflow" >/dev/null; then
  fail "post-prepare checks must not compare against GITHUB_RUN_NUMBER"
fi

printf 'release workflow config tests passed\n'
