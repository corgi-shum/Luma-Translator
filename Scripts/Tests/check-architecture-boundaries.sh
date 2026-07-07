#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
ROOT="${ARCHITECTURE_ROOT:-${DEFAULT_ROOT}}"
FAILED=0

strip_swift_comments() {
  awk '
  BEGIN {
    comment_depth = 0
    string_mode = 0
    outer_string_mode = 0
    interpolation_depth = 0
    escaped = 0
  }
  {
    output = ""
    for (i = 1; i <= length($0); i++) {
      current = substr($0, i, 1)
      next_character = substr($0, i + 1, 1)
      next_two_characters = substr($0, i, 3)

      if (comment_depth > 0) {
        if (current == "/" && next_character == "*") {
          comment_depth++
          i++
        } else if (current == "*" && next_character == "/") {
          comment_depth--
          i++
          if (comment_depth == 0) {
            output = output " "
          }
        }
        continue
      }

      if (string_mode == 3) {
        if (interpolation_depth == 0 && current == "\\" && next_character == "(") {
          outer_string_mode = string_mode
          string_mode = 0
          interpolation_depth = 1
          output = output " ("
          i++
        } else if (next_two_characters == "\"\"\"") {
          string_mode = 0
          output = output "   "
          i += 2
        } else {
          output = output " "
        }
        continue
      }

      if (string_mode == 1) {
        if (interpolation_depth == 0 && !escaped && current == "\\" && next_character == "(") {
          outer_string_mode = string_mode
          string_mode = 0
          interpolation_depth = 1
          output = output " ("
          i++
        } else {
          output = output " "
        }
        if (string_mode == 0) {
          escaped = 0
        } else if (escaped) {
          escaped = 0
        } else if (current == "\\") {
          escaped = 1
        } else if (current == "\"") {
          string_mode = 0
        }
        continue
      }

      if (next_two_characters == "\"\"\"") {
        string_mode = 3
        output = output "   "
        i += 2
      } else if (current == "\"") {
        string_mode = 1
        output = output " "
      } else if (current == "/" && next_character == "/") {
        break
      } else if (current == "/" && next_character == "*") {
        comment_depth++
        i++
        output = output " "
      } else if (interpolation_depth > 0 && current == "(") {
        interpolation_depth++
        output = output current
      } else if (interpolation_depth > 0 && current == ")") {
        interpolation_depth--
        output = output current
        if (interpolation_depth == 0) {
          string_mode = outer_string_mode
          outer_string_mode = 0
          escaped = 0
        }
      } else {
        output = output current
      }
    }
    print output
  }
  ' "$1"
}

report_matches() {
  local path="$1"
  local pattern="$2"
  local rule="$3"
  local matches

  if [ ! -f "${ROOT}/${path}" ]; then
    echo "error: required architecture boundary file is missing: ${path}" >&2
    FAILED=1
    return
  fi

  matches="$(strip_swift_comments "${ROOT}/${path}" | grep -En "${pattern}" || true)"
  if [ -n "${matches}" ]; then
    echo "error: ${path}: ${rule}" >&2
    echo "${matches}" >&2
    FAILED=1
  fi
}

report_collapsed_matches() {
  local path="$1"
  local pattern="$2"
  local rule="$3"
  local matches

  if [ ! -f "${ROOT}/${path}" ]; then
    echo "error: required architecture boundary file is missing: ${path}" >&2
    FAILED=1
    return
  fi

  matches="$(
    strip_swift_comments "${ROOT}/${path}" \
      | tr '\n' ' ' \
      | grep -Eo "${pattern}" \
      || true
  )"
  if [ -n "${matches}" ]; then
    echo "error: ${path}: ${rule}" >&2
    echo "${matches}" >&2
    FAILED=1
  fi
}

runtime_files=(
  "Sources/LumaTranslator/AppCoordinator.swift"
  "Sources/LumaTranslator/CaptureWorkflow.swift"
  "Sources/LumaTranslator/TranslationSession.swift"
  "Sources/LumaTranslator/TranslationSessionCoordinator.swift"
  "Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
  "Sources/LumaTranslatorServices/TranslationService.swift"
)

for path in "${runtime_files[@]}"; do
  report_matches \
    "${path}" \
    'UserDefaults\.standard' \
    "runtime workflows must not access UserDefaults.standard"
done

for directory in Sources/LumaSelectionProbeCore Sources/LumaTranslatorPanel; do
  while IFS= read -r path; do
    relative_path="${path#"${ROOT}"/}"
    report_matches \
      "${relative_path}" \
      '^[[:space:]]*([^[:space:]]+[[:space:]]+)*import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func|operator)[[:space:]]+)?(LumaTranslatorSettings|LumaTranslatorPanel|LumaTranslatorOnboarding|LumaTranslatorServices|LumaTranslatorAppCore)(\.[^[:space:];]+)?([[:space:]]*$|;)' \
      "lower-level modules must not import LumaTranslatorSettings, LumaTranslatorPanel, LumaTranslatorOnboarding, LumaTranslatorServices, or LumaTranslatorAppCore"
  done < <(find "${ROOT}/${directory}" -type f -name '*.swift' | sort)
done

panel_adapter="Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
report_collapsed_matches \
  "${panel_adapter}" \
  '(^|[^[:alnum:]_])(TranslationProvider|setPrimaryTargetLanguage|selectModel|NSPasteboard\.general)([^[:alnum:]_]|$)|(^|[^[:alnum:]_])TranslationRequest[[:space:]]*(\.init[[:space:]]*)?\(' \
  "adapter must not use TranslationProvider, TranslationRequest(, setPrimaryTargetLanguage, selectModel, or NSPasteboard.general"

if [ "${FAILED}" -ne 0 ]; then
  exit 1
fi

echo "Architecture boundary checks passed."
