<p align="center">
  <img src="Packaging/Resources/AppIcon.svg" width="144" alt="Luma Translator Logo">
</p>

<h1 align="center">Luma Translator</h1>

<p align="center">
  A native macOS menu bar translator powered by AI.
</p>

<p align="center">
  English | <a href="README.zh-CN.md">简体中文</a>
</p>

Luma Translator captures selected text across applications and streams its
translation into a floating panel near the pointer.

## Features

- System-wide selected-text capture through macOS Accessibility APIs
- Streaming translations from configurable model endpoints
- OpenAI-compatible, Anthropic, and Google Gemini provider protocols
- Built-in endpoint templates for OpenAI, Anthropic, OpenRouter, DeepSeek,
  Google Gemini, Ollama, and custom OpenAI-compatible services
- Configurable translate, hide-panel, and retranslate shortcuts
- Auto-detected or manually selected source language, plus primary and
  secondary target languages
- Opt-in enhanced capture: if normal Accessibility capture fails during a
  user-triggered translation, **Enable and Retry** turns on clipboard fallback
  and retries
- Keychain-backed API-key storage, ignored applications, appearance settings,
  optional automatic copy, and launch at login
- Sparkle updates in correctly configured packaged releases

## Requirements

- macOS 15.0 or later
- Swift 6.0 or later for source builds
- Accessibility permission for text capture and global shortcuts
- A configured model endpoint; remote services normally require your own API
  key, while endpoints such as Ollama may allow an empty key

## Install a Release

Download the latest DMG from
[GitHub Releases](https://github.com/DongqiShen/Luma-Translator/releases).
Current release downloads are unsigned and not notarized. Drag **Luma
Translator** from the DMG into `/Applications`, eject the DMG, then
Control-click the installed app and choose **Open**. If macOS still blocks it,
allow it in **System Settings → Privacy & Security**.

See [Installation](docs/INSTALLATION.md) for the full first-launch and
Gatekeeper troubleshooting guide.

## First-Use Setup

1. Open Luma Translator and complete onboarding.
2. Grant Accessibility permission when prompted.
3. Open **Settings → Models**, choose or add an endpoint, select a model, and
   save its API key when required.
4. Review languages and shortcuts. The defaults are Auto Detect source,
   Chinese primary target, English secondary target, OpenAI with `gpt-4.1`,
   `⌥ Space` to translate, `⌥ T` to hide the panel, and `⌥ R` to retranslate.

Enhanced text capture, automatic copy, and translation history are off by
default.

## Privacy

- Selected text is sent only to the model endpoint you configure. Remote
  providers receive that text under their own privacy terms.
- API keys are stored in macOS Keychain.
- Translation history is stored locally and disabled by default.
- Accessibility access is required for normal selected-text capture. Browser
  capture may also request macOS Automation permission.
- Enhanced text capture is optional and disabled by default. When normal
  Accessibility capture fails, it may temporarily use the clipboard.

## Usage

Select text in a supported, non-ignored application and press `⌥ Space`. The
translation streams into the floating panel. Use `⌥ R` to translate again and
`⌥ T` to hide the panel. All shortcuts are configurable in Settings.

## Build and Run

```bash
git clone https://github.com/DongqiShen/Luma-Translator.git
cd Luma-Translator
swift run LumaTranslator
```

You can also open `Package.swift` in Xcode and run the `LumaTranslator` scheme.

## Architecture

SwiftPM defines seven library targets and three executable targets:

```text
Sources/
├── LumaTranslatorCore/          # Library: shared models, protocols, settings keys
├── LumaSelectionProbeCore/      # Library: Accessibility tree scanning and extraction
├── LumaTranslatorPanel/         # Library: floating translation panel
├── LumaTranslatorOnboarding/    # Library: first-launch onboarding
├── LumaTranslatorServices/      # Library: providers, Keychain, shortcuts, updates
├── LumaTranslatorSettings/      # Library: settings interface
└── LumaTranslator/              # LumaTranslatorAppCore library + main executable

Demo/
├── LumaSelectionProbeDemo/      # Executable: selection-capture demo
└── LumaPanelDemo/               # Executable: panel UI demo
```

`LumaTranslatorAppCore` contains the application workflows and coordination
code selected from `Sources/LumaTranslator`; the `LumaTranslator` executable
contains the macOS app composition and UI shell.

## Development Demos

```bash
swift run LumaSelectionProbeDemo
swift run LumaPanelDemo
```

## Test, Lint, and CI

Run the complete local CI suite with:

```bash
Scripts/ci.sh
```

`Scripts/ci.sh` builds, runs the Swift test suite, and runs every shell test
under `Scripts/Tests/`. The GitHub Actions CI workflow runs the repository
pre-commit checks and this CI script. For focused checks during development:

```bash
swift test
Scripts/lint.sh
Scripts/Tests/check-architecture-boundaries-test.sh
Scripts/Tests/check-architecture-boundaries.sh
```

## Packaging and Releases

Create an unsigned local test package with:

```bash
Scripts/package-macos.sh
```

This writes `dist/Luma Translator.app` and
`dist/Luma-Translator-<version>.dmg`. Sparkle updates are available only when a
packaged release supplies a valid HTTPS `SUFeedURL` and a nonempty
`SUPublicEDKey` together. The release workflow enforces that configuration
with `REQUIRE_UPDATE_CONFIG=1`.

See [Installation](docs/INSTALLATION.md) for installation details and
[Releasing](docs/RELEASING.md) for signing, notarization, Sparkle, and release
procedures.

## Project Policies

- [Contributing](CONTRIBUTING.md)
- [Security](SECURITY.md)
- [License](LICENSE)
