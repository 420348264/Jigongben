#!/bin/bash
# 构建原生版未签名 IPA
#   macOS:  bash native/build.sh
#   Linux:  SDK=/path/to/iPhoneOS16.5.sdk bash native/build.sh
set -euo pipefail
cd "$(dirname "$0")/.."

MIN_IOS=15.0
APPNAME=Jigongben
OUT=build
APP="$OUT/Payload/$APPNAME.app"

rm -rf "$OUT"
mkdir -p "$APP"

if command -v xcrun >/dev/null 2>&1; then
  # ---- macOS / Xcode ----
  SDK=$(xcrun --sdk iphoneos --show-sdk-path)
  echo "→ 编译 $APPNAME (arm64, iOS $MIN_IOS+)  [Xcode SDK]"
  xcrun --sdk iphoneos clang -arch arm64 \
    -isysroot "$SDK" \
    -miphoneos-version-min=$MIN_IOS \
    -fobjc-arc -O2 \
    -framework UIKit -framework Foundation \
    -framework UniformTypeIdentifiers -framework CoreGraphics -framework QuartzCore \
    native/src/*.m \
    -o "$APP/$APPNAME"
else
  # ---- Linux 交叉编译（clang + ld64.lld + theos SDK）----
  SDK=${SDK:-}
  if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
    echo "✗ Linux 下需指定 iPhoneOS SDK：SDK=/path/to/iPhoneOS16.5.sdk bash native/build.sh" >&2
    echo "  可用: git clone --filter=blob:none --sparse https://gitee.com/mirrors_theos/sdks.git" >&2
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
  echo "→ 编译 $APPNAME (arm64, iOS $MIN_IOS+)  [Linux 交叉编译]"
  clang -target arm64-apple-ios$MIN_IOS \
    -isysroot "$SDK" --ld-path="$LD" -fuse-ld=lld \
    -fobjc-arc -O2 \
    -framework UIKit -framework Foundation \
    -framework UniformTypeIdentifiers -framework CoreGraphics -framework QuartzCore \
    -Wl,-platform_version -Wl,ios,$MIN_IOS,16.5 \
    native/src/*.m \
    -o "$APP/$APPNAME"
fi

echo "→ 打包资源"
cp native/Resources/Info.plist "$APP/Info.plist"
cp native/Resources/AppIcon/Icon-*.png "$APP/"

if command -v codesign >/dev/null 2>&1; then
  codesign -f -s - --timestamp=none "$APP" >/dev/null 2>&1 || echo "  (ad-hoc 签名跳过)"
fi

echo "→ 压缩 IPA"
rm -f Jigongben-unsigned.ipa
( cd "$OUT" && zip -qry "../Jigongben-unsigned.ipa" Payload )

echo "✓ 产物: $(pwd)/Jigongben-unsigned.ipa  ($(du -h Jigongben-unsigned.ipa | cut -f1))"
