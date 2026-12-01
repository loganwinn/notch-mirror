#!/bin/zsh
# Builds Notch Mirror.app (universal: Apple silicon + Intel) into build/ and zips it.
# Outside CI it also installs to ~/Applications and relaunches.
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${VERSION:-1.1.0}"
APP="build/Notch Mirror.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" main.swift -o "build/NotchMirror-$arch"
done
lipo -create build/NotchMirror-arm64 build/NotchMirror-x86_64 -output "$APP/Contents/MacOS/NotchMirror"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.loganwinn.notchmirror</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleName</key><string>Notch Mirror</string>
<key>CFBundleExecutable</key><string>NotchMirror</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSCameraUsageDescription</key><string>Notch Mirror shows your camera so you can check how you look.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" "build/Notch Mirror.zip"
echo "Built $APP ($VERSION) and build/Notch Mirror.zip"

if [[ -z "${CI:-}" ]]; then
  rm -rf ~/Applications/"Notch Mirror.app"
  ditto "$APP" ~/Applications/"Notch Mirror.app"
  pkill -x NotchMirror || true
  open ~/Applications/"Notch Mirror.app"
fi
