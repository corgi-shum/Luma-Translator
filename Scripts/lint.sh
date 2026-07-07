#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

swift format lint \
  --recursive \
  --strict \
  --configuration .swift-format \
  Sources Tests Demo Package.swift

mapfile_supported=0
if help mapfile >/dev/null 2>&1; then
  mapfile_supported=1
fi

if [[ "$mapfile_supported" -eq 1 ]]; then
  mapfile -d '' shell_files < <(git ls-files -z '*.sh')
else
  shell_files=()
  while IFS= read -r -d '' file; do
    shell_files+=("$file")
  done < <(git ls-files -z '*.sh')
fi

if [[ "${#shell_files[@]}" -gt 0 ]]; then
  shellcheck "${shell_files[@]}"
fi
