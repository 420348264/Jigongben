#!/bin/bash
# 构建 WKWebView 壳版未签名 IPA
#   macOS:  bash hybrid/build.sh
#   Linux:  SDK=/path/to/iPhoneOS16.5.sdk bash hybrid/build.sh
set -euo pipefail
cd "$(dirname "$0")/.."

MIN_IOS=15.0
APPNAME=Gongji
OUT=build-hybrid
APP="$OUT/Payload/$APPNAME.app"

rm -rf "$OUT"
mkdir -p "$APP/www"

if command -v xcrun >/dev/null 2>&1; then
  SDK=$(xcrun --sdk iphoneos --show-sdk-path)
  echo "→ 编译壳版 $APPNAME (arm64, iOS $MIN_IOS+)  [Xcode SDK]"
  xcrun --sdk iphoneos clang -arch arm64 \
    -isysroot "$SDK" \
    -miphoneos-version-min=$MIN_IOS \
    -fobjc-arc -O2 \
    -framework UIKit -framework Foundation -framework WebKit \
    -framework UniformTypeIdentifiers -framework CoreGraphics -framework QuartzCore \
    hybrid/src/*.m \
    -o "$APP/$APPNAME"
else
  SDK=${SDK:-}
  if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
    echo "✗ Linux 下需指定 iPhoneOS SDK：SDK=/path/to/iPhoneOS16.5.sdk bash hybrid/build.sh" >&2
    exit 1
  fi
  LD=$(command -v ld64.lld 2>/dev/null \
    || command -v ld64.lld-18 2>/dev/null \
    || ls /usr/lib/llvm-*/bin/ld64.lld 2>/dev/null | head -1 \
    || true)
  if [ -z "$LD" ]; then
    echo "✗ 缺少 ld64.lld，请安装 LLVM 18" >&2
    exit 1
  fi
  echo "→ 编译壳版 $APPNAME (arm64, iOS $MIN_IOS+)  [Linux 交叉编译]"
  clang -target arm64-apple-ios$MIN_IOS \
    -isysroot "$SDK" --ld-path="$LD" -fuse-ld=lld \
    -fobjc-arc -O2 \
    -framework UIKit -framework Foundation -framework WebKit \
    -framework UniformTypeIdentifiers -framework CoreGraphics -framework QuartzCore \
    -Wl,-platform_version -Wl,ios,$MIN_IOS,16.5 \
    hybrid/src/*.m \
    -o "$APP/$APPNAME"
fi

echo "→ 打包资源"
cp hybrid/Resources/Info.plist "$APP/Info.plist"
cp hybrid/www/index.html "$APP/www/index.html"
cp native/Resources/AppIcon/Icon-*.png "$APP/"

if command -v codesign >/dev/null 2>&1; then
  codesign -f -s - --timestamp=none "$APP" >/dev/null 2>&1 || echo "  (ad-hoc 签名跳过)"
fi

echo "→ 压缩 IPA"
rm -f Gongji-unsigned.ipa
( cd "$OUT" && zip -qry "../Gongji-unsigned.ipa" Payload )

echo "✓ 产物: $(pwd)/Gongji-unsigned.ipa  ($(du -h Gongji-unsigned.ipa | cut -f1))"
