# MicMute

A lightweight macOS menu-bar app that toggles your system microphone mute state from anywhere — no Accessibility permission required.

![macOS](https://img.shields.io/badge/macOS-13%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange)
![License](https://img.shields.io/badge/license-MIT-green)

## Features

- **Global hotkeys** — mute, unmute, or toggle from any app (default: `⌃⌥⌘M`)
- **Menu-bar only** — no Dock icon, stays out of the way
- **Live status** — icon turns red when muted, adapts to light/dark menu bar
- **Customizable shortcuts** — record per-action bindings with modifier safety rules
- **Bluetooth fallback** — devices without a hardware mute property use volume control
- **No Accessibility API** — uses Carbon hotkeys and CoreAudio only

## Requirements

- macOS 13 (Ventura) or later
- Swift 5.9+ (Xcode 15+ or Command Line Tools)

## Quick start

```bash
git clone https://github.com/shamsfarabii/macos-global-mic-controller.git
cd macos-global-mic-controller

# Build the app bundle
./build.sh

# Open it (first launch may prompt for microphone permission)
open MicMute.app
```

## Usage

| Action | Default shortcut |
|--------|------------------|
| Toggle mute | `⌃⌥⌘M` |
| Mute | — (configure in preferences) |
| Unmute | — (configure in preferences) |

- **Left-click** the menu-bar icon to toggle mute.
- **Right-click** (or Control-click) to open the menu.
- Choose **Customize Shortcuts…** to record new bindings.

> **Note:** Some Bluetooth headsets do not expose a hardware mute property. MicMute falls back to setting input volume to zero and restores it on unmute.

## Development

### Project layout

```
MicMute/
├── Sources/
│   ├── MicMuteCore/          # Testable core: mic control, hotkeys, shortcuts
│   ├── MicMute/              # AppKit shell (menu bar, preferences window)
│   └── MicMuteTests/         # CLI test harness (no Xcode required)
├── Tests/
│   └── MicMuteCoreTests/     # XCTest suite (requires Xcode)
├── build.sh                  # Build MicMute.app
├── test.sh                   # Run CLI test harness
├── Package.swift
└── VERSION
```

### Build

```bash
swift build                          # debug binary
swift build -c release --product MicMute
./build.sh                           # release .app bundle
```

### Test

Two test suites cover the same logic for different environments:

```bash
./test.sh                            # CLI harness — works with CLT only
swift test                           # XCTest — requires full Xcode
```

> MicController tests briefly mute and restore your real microphone. Run them on a machine with an input device connected.

## Architecture

```
┌─────────────────────────────────────────┐
│  MicMute (AppKit)                       │
│  AppDelegate · PreferencesWindow        │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│  MicMuteCore                            │
│  MicController · HotKeyCenter · Shortcut│
└────────────────┬────────────────────────┘
                 │
         CoreAudio · Carbon
```

- **MicMuteCore** — pure logic, fully unit-tested, no UI dependencies beyond AppKit modifier flags.
- **MicMute** — thin shell wiring menu bar, preferences UI, and app lifecycle.
- **MicMuteTests** — custom harness so CI and CLT-only machines can run tests without XCTest.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Security

See [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) — see [LICENSE](LICENSE) for details.
