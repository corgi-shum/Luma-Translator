# Contributing

Thank you for contributing to Luma Translator.

## Requirements

- macOS 15 or later
- Swift 6 or later

## Development

Fork the repository, create a focused branch, and keep each pull request limited
to one logical change.

Build and test the project before submitting:

```bash
Scripts/lint.sh
Scripts/ci.sh
```

Install the local checks with `pre-commit install`. The lint script requires
ShellCheck, which can be installed with `brew install shellcheck`.

## Pull Requests

Describe what changed, why it changed, and how it was tested. Update
documentation and localizations when user-facing behavior changes. Never
include API keys, credentials, signing certificates, or other secrets.

By contributing, you agree that your contributions are licensed under the MIT
License.
