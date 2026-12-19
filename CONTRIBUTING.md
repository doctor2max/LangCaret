# Contributing to LangCaret

Contributions, bug reports, and feature ideas are welcome!

## Development Setup

1. Fork and clone the repository.
2. Make sure Xcode Command Line Tools are installed (`xcode-select --install`).
3. Build locally:
   ```bash
   ./build.sh
   open LangCaret.app
   ```

## Guidelines

- Keep the project dependency-free (pure Swift + Apple frameworks: `AppKit`, `Carbon`, `ApplicationServices`).
- Test caret tracking across both native apps (Notes, Safari, TextEdit) and Chromium/Electron apps (Chrome, VS Code) as well as RTL (Arabic) and LTR (English) layouts.
- Open a clear pull request describing what changed and why.
