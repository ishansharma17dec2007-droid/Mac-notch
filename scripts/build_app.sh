#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="MacNotch"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
SDK_RAW_PATH="$(xcrun --show-sdk-path)"
SDK_PATH="$(cd "$SDK_RAW_PATH" && pwd -P)"

mkdir -p "$BUILD_DIR"

SWIFT_OVERLAY_FLAGS=()
SWIFT_INTERP_FLAGS=()
if [[ ! -f "$SDK_PATH/System/Library/Frameworks/AppKit.framework/Headers/NSColor.h" ]]; then
  VFS_OVERLAY="$BUILD_DIR/vfs.yaml"
  cat > "$VFS_OVERLAY" <<EOF
{
  "version": 0,
  "case-sensitive": "false",
  "fallthrough": true,
  "roots": [
    {
      "type": "directory",
      "name": "$SDK_PATH/System/Library/Frameworks/AppKit.framework/Headers",
      "contents": [
        {
          "type": "file",
          "name": "NSColor.h",
          "external-contents": "$ROOT_DIR/.build_support/NSColor.h"
        }
      ]
    },
    {
      "type": "directory",
      "name": "$SDK_PATH/System/Library/Frameworks/AppKit.framework/Versions/C/Headers",
      "contents": [
        {
          "type": "file",
          "name": "NSColor.h",
          "external-contents": "$ROOT_DIR/.build_support/NSColor.h"
        }
      ]
    },
    {
      "type": "directory",
      "name": "$SDK_PATH/System/Library/Frameworks/CoreImage.framework/Headers",
      "contents": [
        {
          "type": "file",
          "name": "CIFilterBuiltins.h",
          "external-contents": "$ROOT_DIR/.build_support/CIFilterBuiltins.h"
        }
      ]
    },
    {
      "type": "directory",
      "name": "$SDK_PATH/System/Library/Frameworks/CoreImage.framework/Versions/A/Headers",
      "contents": [
        {
          "type": "file",
          "name": "CIFilterBuiltins.h",
          "external-contents": "$ROOT_DIR/.build_support/CIFilterBuiltins.h"
        }
      ]
    }
  ]
}
EOF
  SWIFT_OVERLAY_FLAGS=(-Xswiftc -vfsoverlay -Xswiftc "$VFS_OVERLAY" -Xcc -ivfsoverlay -Xcc "$VFS_OVERLAY")
  SWIFT_INTERP_FLAGS=(-vfsoverlay "$VFS_OVERLAY" -Xcc -ivfsoverlay -Xcc "$VFS_OVERLAY")
fi

echo "Building $APP_NAME (release)..."
swift build --disable-sandbox -c release --package-path "$ROOT_DIR" ${SWIFT_OVERLAY_FLAGS[@]+"${SWIFT_OVERLAY_FLAGS[@]}"}

BIN_PATH="$(swift build --disable-sandbox -c release --package-path "$ROOT_DIR" --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  BIN_PATH="$(find "$ROOT_DIR/.build" -type f -name "$APP_NAME" \( -path "*/Release/*" -o -path "*/release/*" \) | head -n 1)"
fi

echo "Binary: $BIN_PATH"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

echo "Building MediaRemoteBridge dylib..."
clang -arch arm64 -mmacosx-version-min=14.0 -O2 -fobjc-arc -shared \
  -isysroot "$SDK_PATH" \
  -framework Foundation \
  "$ROOT_DIR/Sources/MediaRemoteBridge/MediaRemoteBridge.m" \
  -o "$APP_BUNDLE/Contents/Resources/libMediaRemoteBridge.dylib"
codesign --force --sign - "$APP_BUNDLE/Contents/Resources/libMediaRemoteBridge.dylib"

ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

echo "Generating AppIcon..."
swift -sdk "$SDK_PATH" ${SWIFT_INTERP_FLAGS[@]+"${SWIFT_INTERP_FLAGS[@]}"} \
  "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"

if ! iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns" 2>/dev/null; then
  python3 - "$ICONSET_DIR" "$APP_BUNDLE/Contents/Resources/AppIcon.icns" <<'PY'
import os, struct, sys
iconset_dir, out_icns = sys.argv[1], sys.argv[2]
mapping = [
    (b"icp4", "icon_16x16.png"),
    (b"ic11", "icon_16x16@2x.png"),
    (b"icp5", "icon_32x32.png"),
    (b"ic12", "icon_32x32@2x.png"),
    (b"ic07", "icon_128x128.png"),
    (b"ic13", "icon_128x128@2x.png"),
    (b"ic08", "icon_256x256.png"),
    (b"ic14", "icon_256x256@2x.png"),
    (b"ic09", "icon_512x512.png"),
    (b"ic10", "icon_512x512@2x.png"),
]
chunks = bytearray()
for ostype, fname in mapping:
    p = os.path.join(iconset_dir, fname)
    if os.path.exists(p):
        data = open(p, "rb").read()
        chunks += ostype + struct.pack(">I", len(data) + 8) + data
with open(out_icns, "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(chunks) + 8) + chunks)
PY
fi
rm -rf "$ICONSET_DIR"

echo "Codesigning $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Done! App bundle created at: $APP_BUNDLE"
