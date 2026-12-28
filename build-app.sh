#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

EXEC_NAME="RMConnect"
APP_NAME="RM Connect"
BUNDLE_ID="ai.byrabbymia.RMConnect"
VERSION="3.2.0"
BUILD_NUMBER="8"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
RESOURCES_BIN_DIR="$RESOURCES_DIR/bin"
RESOURCES_EXT_DIR="$RESOURCES_DIR/BrowserExtension"
EXTENSION_SRC="$ROOT_DIR/browser-extension"
ICONSET_DIR="$ROOT_DIR/.build/AppIcon.iconset"
APP_ICON_SRC="$ROOT_DIR/assets/AppIcon.png"
BRAND_LOGO="$ROOT_DIR/Sources/RMConnect/Resources/BrandLogo.png"
MENUBAR_ICON="$ROOT_DIR/Sources/RMConnect/Resources/MenuBarIcon.png"
MENUBAR_ICON_2X="$ROOT_DIR/Sources/RMConnect/Resources/MenuBarIcon@2x.png"
VENDOR_BIN="$ROOT_DIR/Vendor/bin"
DMG_STAGING="$ROOT_DIR/.build/dmg-staging"
DMG_PATH="$DIST_DIR/RM-Connect-macOS.dmg"

for required_bin in yt-dlp ffmpeg ffprobe deno; do
  if [[ ! -x "$VENDOR_BIN/$required_bin" ]]; then
    echo "✗ Missing standalone binary: $VENDOR_BIN/$required_bin" >&2
    exit 1
  fi
done

if [[ ! -f "$EXTENSION_SRC/manifest.json" ]]; then
  echo "✗ Missing browser extension manifest: $EXTENSION_SRC/manifest.json" >&2
  exit 1
fi

echo "▶ Building $APP_NAME (Universal release: arm64 + x86_64)..."
swift build -c release --arch arm64 --arch x86_64

BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
BIN_PATH="$BIN_DIR/$EXEC_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "✗ Compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "▶ Generating macOS app icon from RM Electric Blue artwork..."
rm -rf "$ICONSET_DIR"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$APP_ICON_SRC" "$ICONSET_DIR"
mkdir -p "$DIST_DIR"
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$RESOURCES_BIN_DIR"

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "▶ Assembling $APP_BUNDLE with bundled universal binaries..."
cp "$BIN_PATH" "$MACOS_DIR/$EXEC_NAME"
chmod +x "$MACOS_DIR/$EXEC_NAME"
cp "$BRAND_LOGO" "$RESOURCES_DIR/BrandLogo.png"
cp "$MENUBAR_ICON" "$RESOURCES_DIR/MenuBarIcon.png"
cp "$MENUBAR_ICON_2X" "$RESOURCES_DIR/MenuBarIcon@2x.png"
cp "$VENDOR_BIN/yt-dlp" "$RESOURCES_BIN_DIR/yt-dlp"
cp "$VENDOR_BIN/ffmpeg" "$RESOURCES_BIN_DIR/ffmpeg"
cp "$VENDOR_BIN/ffprobe" "$RESOURCES_BIN_DIR/ffprobe"
cp "$VENDOR_BIN/deno" "$RESOURCES_BIN_DIR/deno"
chmod +x "$RESOURCES_BIN_DIR"/*
cp -R "$EXTENSION_SRC" "$RESOURCES_EXT_DIR"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXEC_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>${BUNDLE_ID}.url</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>rmconnect</string>
                <string>izzvideo</string>
                <string>editsgrab</string>
            </array>
        </dict>
    </array>
    <key>LSMultipleInstancesProhibited</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.video</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSRequiresAquaSystemAppearance</key>
    <false/>
</dict>
</plist>
EOF

echo "▶ Signing $APP_BUNDLE (preserving nested universal binary payloads)..."
xattr -cr "$APP_BUNDLE"
codesign --force --sign - "$APP_BUNDLE"

echo "▶ Verifying bundle signature & bundled yt-dlp execution..."
codesign --verify --deep --strict "$APP_BUNDLE"
"$RESOURCES_BIN_DIR/yt-dlp" --version >/dev/null
"$RESOURCES_BIN_DIR/ffmpeg" -version >/dev/null
"$RESOURCES_BIN_DIR/ffprobe" -version >/dev/null
"$RESOURCES_BIN_DIR/deno" --version >/dev/null

echo "▶ Creating distributable DMG: $DMG_PATH..."
rm -rf "$DMG_STAGING" "$DMG_PATH"
mkdir -p "$DMG_STAGING"
cp -R "$APP_BUNDLE" "$DMG_STAGING/${APP_NAME}.app"
ln -s /Applications "$DMG_STAGING/Applications"

cat > "$DMG_STAGING/READ ME FIRST.txt" <<'TXT'
RM Connect — macOS Video, Audio & Thumbnail Downloader
by @byrabbymia (https://www.instagram.com/byrabbymia/)

INSTALL:
1. Drag "RM Connect.app" into the Applications folder.

FIRST LAUNCH (macOS Gatekeeper note):
Because RM Connect is distributed independently outside the Mac App Store without paid Apple Developer ID notarization, macOS may show an "unverified developer" prompt the first time you open it.

To open it cleanly:
- Option A: Open System Settings -> Privacy & Security -> scroll down and click "Open Anyway" next to "RM Connect".
- Option B: Run in Terminal once:
  xattr -cr "/Applications/RM Connect.app"

No Homebrew, Python, yt-dlp, or ffmpeg installation is required — everything is bundled inside RM Connect.app!
TXT

hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_STAGING" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

rm -rf "$DMG_STAGING"

echo ""
echo "✓ Built standalone Universal bundle: $APP_BUNDLE"
echo "✓ Built distributable macOS DMG:    $DMG_PATH"
du -sh "$APP_BUNDLE" "$DMG_PATH"
