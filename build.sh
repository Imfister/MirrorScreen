#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="MirrorScreen.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
[[ -f Mirror.icns ]] || bash icon.sh
cp Mirror.icns "$app/Contents/Resources/Mirror.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Mirror</string>
<key>CFBundleIdentifier</key><string>io.github.Imfister.MirrorScreen</string>
<key>CFBundleName</key><string>MirrorScreen</string>
<key>CFBundleIconFile</key><string>Mirror.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundleShortVersionString</key><string>1.2</string>
<key>LSMinimumSystemVersion</key><string>14.4</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
work=$(mktemp -d)
for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macos14.4" -module-cache-path "$work/cache" main.swift -o "$work/$arch"
done
lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/Mirror"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
