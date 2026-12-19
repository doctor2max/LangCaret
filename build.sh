#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="LangCaret"
APP_BUNDLE="$PROJECT_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "🔨 Building ${APP_NAME}.app ..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

# Compile Swift sources
swiftc \
  -O \
  -framework AppKit \
  -framework Carbon \
  -framework ApplicationServices \
  "$PROJECT_DIR/Sources/Settings.swift" \
  "$PROJECT_DIR/Sources/InputSourceMonitor.swift" \
  "$PROJECT_DIR/Sources/CaretTracker.swift" \
  "$PROJECT_DIR/Sources/OverlayWindow.swift" \
  "$PROJECT_DIR/Sources/SettingsWindow.swift" \
  "$PROJECT_DIR/Sources/AppDelegate.swift" \
  "$PROJECT_DIR/Sources/main.swift" \
  -o "$MACOS_DIR/$APP_NAME"

# Create Info.plist
cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ar</string>
    <key>CFBundleExecutable</key>
    <string>LangCaret</string>
    <key>CFBundleIdentifier</key>
    <string>com.mousa.langcaret</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>LangCaret</string>
    <key>CFBundleDisplayName</key>
    <string>LangCaret</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc code sign so Accessibility permissions persist cleanly
codesign --force --deep --sign - "$APP_BUNDLE"

echo "✅ Built successfully: $APP_BUNDLE"

if [[ "${1:-}" == "--zip" ]]; then
  DIST_DIR="$PROJECT_DIR/dist"
  ZIP_PATH="$DIST_DIR/${APP_NAME}-macOS.zip"
  mkdir -p "$DIST_DIR"
  rm -f "$ZIP_PATH"
  ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"
  echo "📦 Packaged release archive: $ZIP_PATH"
fi
