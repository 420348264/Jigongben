#!/bin/bash
# 构建 SwiftUI 版（Liquid Glass，iOS 26+）未签名 IPA
# 只能在 macOS + Xcode 26/27 上编译：Linux 没有 iOS 的 Swift 工具链。
set -euo pipefail
cd "$(dirname "$0")/.."

MIN_IOS=26.0
APPNAME=JigongbenSwift
OUT=build-swift
APP="$OUT/Payload/Jigongben.app"

if ! command -v xcrun >/dev/null 2>&1; then
  echo "✗ Swift 版需要 macOS + Xcode（提供 iOS SDK 与 Swift 编译器），当前环境不支持。" >&2
  echo "  请在 GitHub Actions 的 macos runner 或本地 Mac 上运行。" >&2
  exit 1
fi

SDK=$(xcrun --sdk iphoneos --show-sdk-path)
echo "→ Xcode $(xcodebuild -version 2>/dev/null | head -1)"
echo "→ SDK: $SDK"

rm -rf "$OUT"
mkdir -p "$APP"

echo "→ 编译 SwiftUI 版 $APPNAME (arm64, iOS $MIN_IOS+)"
xcrun --sdk iphoneos swiftc \
  -target arm64-apple-ios$MIN_IOS \
  -sdk "$SDK" \
  -swift-version 5 \
  -parse-as-library \
  -wmo \
  -O \
  -module-name Jigongben \
  swiftui/Sources/*.swift \
  -o "$APP/$APPNAME"

echo "→ 打包资源"
cp swiftui/Resources/Info.plist "$APP/Info.plist"
cp native/Resources/AppIcon/Icon-*.png "$APP/"

codesign -f -s - --timestamp=none "$APP" >/dev/null 2>&1 || echo "  (ad-hoc 签名跳过)"

echo "→ 压缩 IPA"
rm -f JigongbenSwift-unsigned.ipa
( cd "$OUT" && zip -qry "../JigongbenSwift-unsigned.ipa" Payload )

echo "✓ 产物: $(pwd)/JigongbenSwift-unsigned.ipa  ($(du -h JigongbenSwift-unsigned.ipa | cut -f1))"
