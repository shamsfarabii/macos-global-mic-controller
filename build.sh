#!/bin/bash
# Build MicMute.app — a menu-bar microphone mute toggle.
set -euo pipefail
cd "$(dirname "$0")"

APP="MicMute.app"
VERSION="$(tr -d '[:space:]' < VERSION)"
BUNDLE_ID="io.github.micmute"

echo "==> Building release binary ($(swift --version | head -1))"
swift build -c release --product MicMute
BIN="$(swift build -c release --product MicMute --show-bin-path)/MicMute"

echo "==> Assembling $APP bundle"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/MicMute"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>              <string>MicMute</string>
    <key>CFBundleDisplayName</key>       <string>MicMute</string>
    <key>CFBundleIdentifier</key>        <string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key>           <string>${VERSION}</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleExecutable</key>        <string>MicMute</string>
    <key>CFBundlePackageType</key>       <string>APPL</string>
    <key>LSMinimumSystemVersion</key>    <string>13.0</string>
    <key>LSUIElement</key>               <true/>
    <key>NSMicrophoneUsageDescription</key>
        <string>MicMute toggles the system input device mute state.</string>
</dict>
</plist>
PLIST

# Ad-hoc code signature so Gatekeeper/TCC treat it as a stable identity.
echo "==> Code signing (ad-hoc)"
if ! codesign --force --deep --sign - "$APP" 2>/dev/null; then
    echo "warning: codesign failed — app may still run locally but Gatekeeper may block it"
fi

echo "==> Done: $(pwd)/$APP"
