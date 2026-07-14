# Contributing to MicMute

Thanks for your interest in contributing! This is a small, focused utility — keep changes minimal and well-tested.

## Getting started

1. Fork and clone the repository.
2. Ensure you have macOS 13+ and Swift 5.9+ installed.
3. Build and test before opening a PR:

```bash
./build.sh
./test.sh
swift test    # optional, if you have full Xcode
```

## Code guidelines

- **MicMuteCore** holds all decision logic — keep it testable and UI-free where possible.
- **MicMute** is the AppKit shell — keep it thin.
- Match existing naming, formatting, and comment style.
- Add or update tests for any behavior change.
- If you change logic in `Tests/MicMuteCoreTests/`, mirror the change in `Sources/MicMuteTests/main.swift` (or vice versa). Both suites must stay in sync.

## Pull requests

- One logical change per PR.
- Include a clear description of what changed and why.
- Confirm tests pass locally.
- Update `README.md` if user-facing behavior changes.
- Bump `VERSION` for releases.

## Reporting bugs

Open an issue with:

- macOS version
- Input device type (built-in, USB, Bluetooth)
- Steps to reproduce
- Expected vs. actual behavior

## Feature requests

MicMute is intentionally minimal. Open an issue to discuss larger features before investing significant effort.
