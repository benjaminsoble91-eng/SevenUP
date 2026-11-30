#!/bin/sh
# Build SevenUP.app from the Swift package. Run on macOS 14+ with Xcode or the Swift toolchain.
set -eu
cd "$(dirname "$0")"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/SevenUP"
APP="build/SevenUP.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SevenUP"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"   # drawn by tools/make-icon.swift
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>SevenUP</string>
  <key>CFBundleDisplayName</key><string>SevenUP</string>
  <key>CFBundleIdentifier</key><string>com.benjaminsoble.sevenup</string>
  <key>CFBundleExecutable</key><string>SevenUP</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
