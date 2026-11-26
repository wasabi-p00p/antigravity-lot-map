#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="LotMap"
BUILD_DIR="$ROOT/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

echo "Building $APP_NAME (release)..."
cd "$ROOT"
mkdir -p /tmp/lotmap-modcache /tmp/lotmap-tmp
CLANG_MODULE_CACHE_PATH=/tmp/lotmap-modcache TMPDIR=/tmp/lotmap-tmp swift build -c release --disable-sandbox

BIN_PATH="$(CLANG_MODULE_CACHE_PATH=/tmp/lotmap-modcache TMPDIR=/tmp/lotmap-tmp swift build -c release --disable-sandbox --show-bin-path)/$APP_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR/antigravity-plugin"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
cp -R "$ROOT/antigravity-plugin/lot-map" "$RES_DIR/antigravity-plugin/lot-map"
chmod +x "$RES_DIR/antigravity-plugin/lot-map/hooks/emit.py"

# Generate native macOS .icns icon using the compiled binary's CoreGraphics renderer
ICONSET="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET"
"$MACOS_DIR/$APP_NAME" --render-iconset "$ICONSET"
python3 - "$ICONSET" "$RES_DIR/AppIcon.icns" <<'PY'
import os, struct, sys

iconset, out_icns = sys.argv[1], sys.argv[2]
# Standard Apple ICNS PNG-backed OSType chunks
CHUNKS = [
    ("icp4", "icon_16x16.png"),
    ("icp5", "icon_32x32.png"),
    ("ic11", "icon_16x16@2x.png"),
    ("ic12", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic13", "icon_128x128@2x.png"),
    ("ic08", "icon_256x256.png"),
    ("ic14", "icon_256x256@2x.png"),
    ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png"),
]
body = bytearray()
for ostype, fname in CHUNKS:
    p = os.path.join(iconset, fname)
    if os.path.exists(p):
        data = open(p, "rb").read()
        body += ostype.encode("ascii") + struct.pack(">I", 8 + len(data)) + data
with open(out_icns, "wb") as f:
    f.write(b"icns" + struct.pack(">I", 8 + len(body)) + body)
PY
rm -rf "$ICONSET"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>LotMap</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.antigravity.lotmap</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Lot Map</string>
  <key>CFBundleDisplayName</key>
  <string>Lot Map</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built native macOS app: $APP_BUNDLE"
