#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK_SCRIPT="${SCRIPT_DIR}/check-architecture-boundaries.sh"

cleanup() {
  rm -rf "${TMP_ROOT}"
}

if [ "${1:-}" = "--cleanup-probe-child" ]; then
  probe_parent="${2:-}"
  probe_basename="$(basename "${probe_parent}")"
  if [ ! -d "${probe_parent}" ]; then
    echo "Cleanup probe parent must be an existing directory." >&2
    exit 1
  fi
  case "${probe_basename}" in
    architecture-boundaries-probe.*) ;;
    *)
      echo "Cleanup probe parent has an invalid name." >&2
      exit 1
      ;;
  esac
  probe_child="${probe_parent}/child-sentinel"
  mkdir "${probe_child}"
  trap 'rm -rf "${probe_child}"' EXIT
  exit 0
fi

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/architecture-boundaries.XXXXXX")"
trap cleanup EXIT

make_fixture() {
  local root="$1"
  mkdir -p \
    "${root}/Sources/LumaTranslator" \
    "${root}/Sources/LumaTranslatorPanel" \
    "${root}/Sources/LumaTranslatorServices" \
    "${root}/Sources/LumaSelectionProbeCore"

  : > "${root}/Sources/LumaTranslator/AppCoordinator.swift"
  : > "${root}/Sources/LumaTranslator/CaptureWorkflow.swift"
  : > "${root}/Sources/LumaTranslator/TranslationSession.swift"
  : > "${root}/Sources/LumaTranslator/TranslationSessionCoordinator.swift"
  : > "${root}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
  : > "${root}/Sources/LumaTranslatorServices/TranslationService.swift"
  : > "${root}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
}

assert_fails_with() {
  local root="$1"
  local expected="$2"
  local output

  if output="$(ARCHITECTURE_ROOT="${root}" "${CHECK_SCRIPT}" 2>&1)"; then
    echo "Expected architecture check to fail for: ${expected}" >&2
    exit 1
  fi

  case "${output}" in
    *"${expected}"*) ;;
    *)
      echo "Expected failure output to contain: ${expected}" >&2
      echo "${output}" >&2
      exit 1
      ;;
  esac
}

defaults_fixture="${TMP_ROOT}/defaults"
make_fixture "${defaults_fixture}"
echo 'let defaults = UserDefaults.standard' > "${defaults_fixture}/Sources/LumaTranslator/CaptureWorkflow.swift"
assert_fails_with "${defaults_fixture}" "UserDefaults.standard"

import_fixture="${TMP_ROOT}/import"
make_fixture "${import_fixture}"
echo 'import LumaTranslatorServices' > "${import_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
assert_fails_with "${import_fixture}" "import LumaTranslatorServices"

modified_import_fixture="${TMP_ROOT}/modified-import"
make_fixture "${modified_import_fixture}"
echo 'internal import LumaTranslatorSettings' > "${modified_import_fixture}/Sources/LumaTranslatorPanel/PanelState.swift"
assert_fails_with "${modified_import_fixture}" "internal import LumaTranslatorSettings"

implementation_only_fixture="${TMP_ROOT}/implementation-only-import"
make_fixture "${implementation_only_fixture}"
echo '@_implementationOnly import LumaTranslatorServices' > "${implementation_only_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
assert_fails_with "${implementation_only_fixture}" "@_implementationOnly import LumaTranslatorServices"

exported_fixture="${TMP_ROOT}/exported-import"
make_fixture "${exported_fixture}"
echo '@_exported public import LumaTranslatorPanel' > "${exported_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
assert_fails_with "${exported_fixture}" "@_exported public import LumaTranslatorPanel"

preconcurrency_fixture="${TMP_ROOT}/preconcurrency-import"
make_fixture "${preconcurrency_fixture}"
echo '@preconcurrency internal import LumaTranslatorAppCore' > "${preconcurrency_fixture}/Sources/LumaTranslatorPanel/PanelState.swift"
assert_fails_with "${preconcurrency_fixture}" "@preconcurrency internal import LumaTranslatorAppCore"

selective_import_fixture="${TMP_ROOT}/selective-import"
make_fixture "${selective_import_fixture}"
echo 'import struct LumaTranslatorServices.SomeType' > "${selective_import_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
assert_fails_with "${selective_import_fixture}" "import struct LumaTranslatorServices.SomeType"

attributed_selective_fixture="${TMP_ROOT}/attributed-selective-import"
make_fixture "${attributed_selective_fixture}"
echo '@_implementationOnly internal import protocol LumaTranslatorSettings.SomeProtocol' > "${attributed_selective_fixture}/Sources/LumaTranslatorPanel/PanelState.swift"
assert_fails_with "${attributed_selective_fixture}" "@_implementationOnly internal import protocol LumaTranslatorSettings.SomeProtocol"

nested_then_import_fixture="${TMP_ROOT}/nested-then-import"
make_fixture "${nested_then_import_fixture}"
printf '%s\n' \
  '/* outer /* nested */ outer */' \
  'public import LumaTranslatorServices' \
  > "${nested_then_import_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
assert_fails_with "${nested_then_import_fixture}" "public import LumaTranslatorServices"

panel_fixture="${TMP_ROOT}/panel"
make_fixture "${panel_fixture}"
echo 'let request = TranslationRequest(text: "hello")' > "${panel_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${panel_fixture}" "TranslationRequest("

panel_init_fixture="${TMP_ROOT}/panel-init"
make_fixture "${panel_init_fixture}"
echo 'let request = TranslationRequest.init(text: "hello")' > "${panel_init_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${panel_init_fixture}" "TranslationRequest("

panel_multiline_fixture="${TMP_ROOT}/panel-multiline"
make_fixture "${panel_multiline_fixture}"
printf '%s\n' \
  'let request = TranslationRequest' \
  '    (' \
  '        text: "hello"' \
  '    )' \
  > "${panel_multiline_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${panel_multiline_fixture}" "TranslationRequest("

ordinary_interpolation_fixture="${TMP_ROOT}/ordinary-interpolation"
make_fixture "${ordinary_interpolation_fixture}"
echo 'let value = "\(NSPasteboard.general)"' > "${ordinary_interpolation_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${ordinary_interpolation_fixture}" "NSPasteboard.general"

multiline_interpolation_fixture="${TMP_ROOT}/multiline-interpolation"
make_fixture "${multiline_interpolation_fixture}"
printf '%s\n' \
  'let value = """' \
  '\(selectModel())' \
  '"""' \
  > "${multiline_interpolation_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${multiline_interpolation_fixture}" "selectModel"

nested_interpolation_fixture="${TMP_ROOT}/nested-interpolation"
make_fixture "${nested_interpolation_fixture}"
echo 'let value = "\(wrapper(")") + nested(call()) + TranslationProvider.self)"' > "${nested_interpolation_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
assert_fails_with "${nested_interpolation_fixture}" "TranslationProvider"

clean_fixture="${TMP_ROOT}/clean"
make_fixture "${clean_fixture}"
printf '%s\n' \
  'import LumaTranslatorCore' \
  'import struct LumaTranslatorCore.AllowedType' \
  '// import LumaTranslatorServices' \
  '/* import LumaTranslatorSettings' \
  '   /* import LumaTranslatorOnboarding */' \
  '   internal import LumaTranslatorServices' \
  '*/' \
  'let value = 1 /* import LumaTranslatorPanel */ + 2' \
  > "${clean_fixture}/Sources/LumaSelectionProbeCore/SelectionProbe.swift"
printf '%s\n' \
  '// TranslationRequest(text: "comment only")' \
  '/* TranslationRequest.init(' \
  '     text: "block comment only"' \
  '   ) */' \
  'let ordinary = "TranslationProvider selectModel TranslationRequest("' \
  'let escaped = "quote: \" setPrimaryTargetLanguage NSPasteboard.general"' \
  'let multiline = """' \
  'TranslationProvider' \
  'TranslationRequest(' \
  'selectModel' \
  '"""' \
  'let SomeTranslationProviderFactory = 1' \
  'let selectModels = 2' \
  'struct TranslationPanelAdapter {}' \
  > "${clean_fixture}/Sources/LumaTranslatorPanel/TranslationPanelAdapter.swift"
ARCHITECTURE_ROOT="${clean_fixture}" "${CHECK_SCRIPT}"

cleanup_probe_parent="$(mktemp -d "${TMPDIR:-/tmp}/architecture-boundaries-probe.XXXXXX")"
"${BASH_SOURCE[0]}" --cleanup-probe-child "${cleanup_probe_parent}"
if [ -e "${cleanup_probe_parent}/child-sentinel" ]; then
  echo "Expected EXIT trap to remove child sentinel." >&2
  exit 1
fi
rmdir "${cleanup_probe_parent}"

echo "Architecture boundary fixture tests passed."
