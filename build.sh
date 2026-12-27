#!/bin/bash
set -e
cd "$(dirname "$0")"

APP_NAME="LaunchGrid"
BUILD_DIR=".build/release"
OUT="build/${APP_NAME}.app"

echo "==> 编译 (release)"
swift build -c release --disable-sandbox 2>&1 | tail -30

echo "==> 生成图标"
mkdir -p build
swiftc -O Tools/makeicon.swift -o build/makeicon 2>&1 | tail -5
./build/makeicon build/icon.png

echo "==> 组装 .app"
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS"
mkdir -p "$OUT/Contents/Resources"
cp "${BUILD_DIR}/${APP_NAME}" "$OUT/Contents/MacOS/${APP_NAME}"
cp Info.plist "$OUT/Contents/Info.plist"

ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 64 128 256 512; do
  sips -z $size $size "build/icon.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1
  sips -z $((size*2)) $((size*2)) "build/icon.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null 2>&1
done
iconutil -c icns "$ICONSET" -o "$OUT/Contents/Resources/AppIcon.icns" 2>/dev/null || true

echo "==> 签名 (ad-hoc)"
codesign --force --deep --sign - "$OUT" >/dev/null 2>&1 || true

echo "==> 完成: $OUT"
