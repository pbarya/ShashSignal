#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
APP="Builds/ShashSignal Beta.app"
A="$APP/Contents"
BUILD=$(mktemp -d "${TMPDIR:-/tmp}/shash-mac-XXXXXXXX")
trap 'rm -rf "$BUILD"' EXIT
mkdir -p "$A/MacOS" "$A/Resources"
cp Shared/{television,stations}.json "$A/Resources/"
cp 'Shared/Quick picks.m3u' "$A/Resources/picks.m3u"
cp macOS/Radio.icns "$A/Resources/"
cat > "$A/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.ptiwari.PTRadio</string>
<key>CFBundleName</key><string>ShashSignal Beta</string>
<key>CFBundleDisplayName</key><string>ShashSignal Beta</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>ShashSignal</string>
<key>CFBundleIconFile</key><string>Radio.icns</string>
<key>CFBundleShortVersionString</key><string>0.0.0</string>
<key>CFBundleVersion</key><string>10</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsForMedia</key><true/></dict>
</dict></plist>
PLIST
for arch in arm64 x86_64; do
 swiftc -swift-version 5 -target "$arch-apple-macos13.0" -module-cache-path "$BUILD/cache" -parse-as-library macOS/Radio.swift macOS/Views.swift -o "$BUILD/$arch"
done
lipo -create "$BUILD/arm64" "$BUILD/x86_64" -output "$A/MacOS/ShashSignal"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" Builds/ShashSignal-v0-Beta-macOS.zip
