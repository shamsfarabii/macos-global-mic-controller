#!/bin/bash
# Run the MicMute test suite.
#
# Uses the dependency-free harness so it works with Command Line Tools alone
# (no full Xcode required). If you have Xcode installed you can instead run the
# XCTest suite with:  swift test
#
# Note: the MicController tests briefly mute then restore your real microphone.
set -euo pipefail
cd "$(dirname "$0")"
swift run -c release MicMuteTests "$@"
