#!/bin/bash
# Build "RepriseOS Eject.app" (helper app + Finder Sync extension) with the
# Command Line Tools only: universal (Apple silicon + Intel), ad-hoc signed.
#   ./build.sh            build into ./build
#   ./build.sh install    also install to ~/Applications and enable the extension
#   ./build.sh zip        also make build/RepriseOS-Eject-<version>.zip
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/build"
APP="$OUT/RepriseOS Eject.app"
EXT="$APP/Contents/PlugIns/RepriseEjectFinder.appex"
APP_ID="local.repriseos.eject"
EXT_ID="$APP_ID.finder"
VERSION="1.0.2"
ARCHS="arm64 x86_64"

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$EXT/Contents/MacOS"

ICONSET="$OUT/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    base="$ICONSET/icon_${size}x${size}"
    sips -z "$size" "$size" "$HERE/Assets/RepriseOS-Eject-black.png" --out "$base.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" "$HERE/Assets/RepriseOS-Eject-black.png" --out "$base@2x.png" >/dev/null
done
swift "$HERE/Sources/SidebarIcon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
# Ensure the sidebar templates survived packaging before signing the app.
iconutil -c iconset "$APP/Contents/Resources/AppIcon.icns" -o "$OUT/Verify.iconset"
for size in 16 18 32; do
    for suffix in "" "@2x"; do
        test -s "$OUT/Verify.iconset/template_${size}x${size}${suffix}.png"
    done
done

cat >"$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$APP_ID</string>
  <key>CFBundleName</key><string>RepriseOS Eject</string>
  <key>CFBundleExecutable</key><string>RepriseEject</string>
  <key>CFBundleIconFile</key><string>AppIcon.icns</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>$APP_ID</string>
    <key>CFBundleURLSchemes</key><array><string>reprise-eject</string></array>
  </dict></array>
</dict></plist>
EOF

cat >"$EXT/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$EXT_ID</string>
  <key>CFBundleName</key><string>RepriseOS Eject</string>
  <key>CFBundleDisplayName</key><string>RepriseOS Eject</string>
  <key>CFBundleExecutable</key><string>RepriseEjectFinder</string>
  <key>CFBundlePackageType</key><string>XPC!</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSExtension</key><dict>
    <key>NSExtensionPointIdentifier</key><string>com.apple.FinderSync</string>
    <key>NSExtensionPrincipalClass</key><string>FinderSync</string>
    <key>NSExtensionAttributes</key><dict/>
  </dict>
</dict></plist>
EOF

# Finder Sync extensions must be sandboxed; reading /Volumes is enough to spot an iPod.
cat >"$OUT/ext.entitlements" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.app-sandbox</key><true/>
  <key>com.apple.security.temporary-exception.files.absolute-path.read-only</key>
  <array><string>/Volumes/</string></array>
</dict></plist>
EOF

# compile NAME OUTPUT SOURCE [extra swiftc flags...] — one slice per arch, then lipo.
compile() {
    local name=$1 out=$2 src=$3; shift 3
    local slices=()
    for arch in $ARCHS; do
        swiftc -swift-version 5 -O -target "$arch-apple-macos13.0" -module-name "$name" \
            -framework Cocoa "$@" "$src" -o "$OUT/$name-$arch"
        slices+=("$OUT/$name-$arch")
    done
    lipo -create "${slices[@]}" -output "$out"
    rm -f "${slices[@]}"
}
compile RepriseEjectFinder "$EXT/Contents/MacOS/RepriseEjectFinder" "$HERE/Sources/FinderSync.swift" \
    -parse-as-library -application-extension -framework FinderSync -Xlinker -e -Xlinker _NSExtensionMain
compile RepriseEject "$APP/Contents/MacOS/RepriseEject" "$HERE/Sources/HelperApp.swift"
cp "$HERE/eject-reload.sh" "$APP/Contents/Resources/eject-reload.sh"

codesign --force --sign - --entitlements "$OUT/ext.entitlements" "$EXT"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "built: $APP ($(lipo -archs "$APP/Contents/MacOS/RepriseEject"))"

if [ "${1:-}" = zip ]; then
    ZIP="$OUT/RepriseOS-Eject-$VERSION.zip"
    ditto -c -k --keepParent "$APP" "$ZIP"
    echo "zipped: $ZIP"
fi

if [ "${1:-}" = install ]; then
    DEST="$HOME/Applications/RepriseOS Eject.app"
    mkdir -p "$HOME/Applications"
    pluginkit -r "$DEST/Contents/PlugIns/RepriseEjectFinder.appex" 2>/dev/null || true
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"
    pluginkit -a "$DEST/Contents/PlugIns/RepriseEjectFinder.appex"
    # Drop the build copy so Finder can't load the extension from it instead.
    pluginkit -r "$EXT" 2>/dev/null || true
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" 2>/dev/null || true
    rm -rf "$OUT"
    pluginkit -e use -i "$EXT_ID"
    echo "installed: $DEST"
    pluginkit -m -v -i "$EXT_ID"
fi
