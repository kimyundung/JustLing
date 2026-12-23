#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
APP="$PWD/build/JustLing.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# 用原图生成普通屏和 Retina 屏的应用图标。
swift -module-cache-path "$PWD/build/ModuleCache" scripts/icons.swift
SOURCE="$PWD/build/JL.png"
ICONSET="$PWD/build/JustLing.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    sips -z "$size" "$size" "$SOURCE" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z "$retina" "$retina" "$SOURCE" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/JustLing.icns"

python3 scripts/build-pinyin.py
cp JustLing/phrase-pinyin-data/LICENSE "$APP/Contents/Resources/phrase-pinyin-data-LICENSE.txt"
cp build/pinyin.json "$APP/Contents/Resources/"
swiftc -module-cache-path "$PWD/build/ModuleCache" -swift-version 5 JustLing/Main.swift JustLing/Pinyin.swift JustLing/LocalTranslation.swift -o "$APP/Contents/MacOS/JustLing" -framework AppKit -framework SwiftUI -framework ApplicationServices
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>cn.translatee.readinglens</string><key>CFBundleIconFile</key><string>JustLing.icns</string><key>CFBundleName</key><string>JustLing</string><key>CFBundleExecutable</key><string>JustLing</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/><key>LSMinimumSystemVersion</key><string>13.0</string></dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "$APP"
