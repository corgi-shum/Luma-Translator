#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

swift build
swift test

for test_script in Scripts/Tests/*.sh; do
  printf 'Running %s\n' "$test_script"
  bash "$test_script"
done
