#!/usr/bin/env bash
#
# 在 macOS 上生成一个未签名 .ipa，交给签名工具重签后安装。
#
# 用法：bash tools/build_ipa.sh
# 可选环境变量：
#   CONFIG=Release|Debug   默认 Release
#   OUTPUT=/path/xxx.ipa   自定义输出路径
#
# 说明：iOS / watchOS 的二进制只能由 macOS 上的 Xcode 编译，
# Windows 上无法生成 ipa。签名与编译是两件事，本脚本只做前一步之外的事。

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT="DeepSeekWatch.xcodeproj"
SCHEME="DeepSeekWatch"
CONFIG="${CONFIG:-Release}"
DERIVED="$ROOT/build/DerivedData"
STAGE="$ROOT/build/ipa"
OUTPUT="${OUTPUT:-$ROOT/build/DeepSeekWatch-unsigned.ipa}"
APP="DeepSeekWatch.app"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "找不到 xcodebuild：这一步必须在装了 Xcode 的 macOS 上执行。" >&2
  exit 1
fi

echo "==> 清理旧产物"
rm -rf "$ROOT/build"

echo "==> 编译（$CONFIG，关闭签名）"
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="$DERIVED/Build/Products/${CONFIG}-iphoneos/$APP"
if [ ! -d "$APP_PATH" ]; then
  echo "编译产物不存在：$APP_PATH" >&2
  echo "若改过 target 或 scheme 名，请同步修改本脚本里的 SCHEME。" >&2
  exit 1
fi

echo "==> 检查内嵌的 Watch App"
if [ -d "$APP_PATH/Watch" ]; then
  echo "    已内嵌：$(ls "$APP_PATH/Watch")"
else
  echo "    警告：主 App 内没有 Watch 目录，手表端不会随包安装。" >&2
fi

echo "==> 打包 Payload"
rm -rf "$STAGE"
mkdir -p "$STAGE/Payload"
cp -R "$APP_PATH" "$STAGE/Payload/"
( cd "$STAGE" && zip -qry "$OUTPUT" Payload )

SIZE="$(du -h "$OUTPUT" | awk '{print $1}')"
echo "==> 完成：$OUTPUT（$SIZE）"
echo ""
echo "下一步：用 Sideloadly / AltStore / 自己的证书重签这份 ipa 后安装。"
echo "提示：手表 App 内嵌在主 App 的 Watch 目录里，签名工具需要一并重签，否则手表端无法启动。"
