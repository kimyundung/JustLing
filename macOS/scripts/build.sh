#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$PWD/build/Reading Lens.app"
mkdir -p "$APP/Contents/MacOS"
swiftc -module-cache-path "$PWD/build/ModuleCache" -swift-version 5 TranslateE/Main.swift -o "$APP/Contents/MacOS/TranslateE" -framework AppKit -framework SwiftUI -framework ApplicationServices
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>cn.translatee.readinglens</string><key>CFBundleName</key><string>Reading Lens</string><key>CFBundleExecutable</key><string>TranslateE</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/><key>LSMinimumSystemVersion</key><string>13.0</string></dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "$APP"
