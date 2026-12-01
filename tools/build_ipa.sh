#!/usr/bin/env bash
#
# Build an unsigned .ipa on macOS (Codemagic, or any Mac with Xcode).
#
# Usage:  bash tools/build_ipa.sh
# Env:    CONFIG=Release|Debug     default Release
#         OUTPUT=/path/xxx.ipa      default build/DeepSeekWatch-unsigned.ipa
#
# Note: iOS / watchOS binaries can only be produced by Xcode on macOS.
#       This script stops at an unsigned .ipa; signing is a separate step.
# Note: keep every message ASCII-only -- old bash versions on macOS mis-scan
#       variable references that touch multi-byte characters.

set -eo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT_NAME="DeepSeekWatch.xcodeproj"
SCHEME_NAME="DeepSeekWatch"
BUILD_CONFIG="${CONFIG:-Release}"
DERIVED="${ROOT}/build/DerivedData"
STAGE="${ROOT}/build/ipa"
OUTPUT="${OUTPUT:-${ROOT}/build/DeepSeekWatch-unsigned.ipa}"
APP_NAME="DeepSeekWatch.app"

echo "==> xcodebuild check"
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: xcodebuild not found. This step requires macOS with Xcode installed." >&2
  exit 1
fi
xcodebuild -version

echo "==> cleanup"
rm -rf "${ROOT}/build"

echo "==> build, configuration ${BUILD_CONFIG}, signing disabled"
xcodebuild \
  -project "${PROJECT_NAME}" \
  -scheme "${SCHEME_NAME}" \
  -configuration "${BUILD_CONFIG}" \
  -destination "generic/platform=iOS" \
  -derivedDataPath "${DERIVED}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="${DERIVED}/Build/Products/${BUILD_CONFIG}-iphoneos/${APP_NAME}"
if [ ! -d "${APP_PATH}" ]; then
  echo "ERROR: product not found: ${APP_PATH}" >&2
  echo "Hint: check the scheme name, or the destination used above." >&2
  exit 1
fi

echo "==> embedded watch app check"
if [ -d "${APP_PATH}/Watch" ]; then
  ls -1 "${APP_PATH}/Watch"
else
  echo "WARNING: no Watch directory inside the app bundle." >&2
fi

echo "==> package Payload"
rm -rf "${STAGE}"
mkdir -p "${STAGE}/Payload"
cp -R "${APP_PATH}" "${STAGE}/Payload/"
( cd "${STAGE}" && zip -qry "${OUTPUT}" Payload )

SIZE="$(du -h "${OUTPUT}" | awk '{print $1}')"
echo "==> done: ${OUTPUT} (${SIZE})"
echo "Next: re-sign this ipa with Sideloadly / AltStore / your own certificate."
echo "Note: the watch app sits under Payload/DeepSeekWatch.app/Watch and must be signed too."
