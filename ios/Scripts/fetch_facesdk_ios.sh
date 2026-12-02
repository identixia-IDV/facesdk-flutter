#!/usr/bin/env bash
set -euo pipefail
VERSION="${FACESDK_IOS_VERSION:-1.3.0}"
IOS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
FW_DIR="${IOS_DIR}/Frameworks"
ENGINE_DIR="${IOS_DIR}/Vendor/IdentixiaFaceEngine"
BASE="https://github.com/identixia-IDV/facesdk-ios/releases/download/v${VERSION}"
mkdir -p "$FW_DIR" "$ENGINE_DIR"
for name in facefullsdk IxCoreFaceSDK IxPadPlugin FaceDetect; do
  dest="${FW_DIR}/${name}.xcframework"
  [[ -d "$dest" ]] && continue
  zip="/tmp/${name}-${VERSION}.xcframework.zip"
  curl -fsSL -o "$zip" "${BASE}/${name}-${VERSION}.xcframework.zip"
  unzip -qo "$zip" -d "$FW_DIR"
done
if [[ ! -f "${ENGINE_DIR}/IdentixiaFaceSdk.swift" ]]; then
  tmp="/tmp/facesdk-ios-${VERSION}.tgz"
  curl -fsSL -o "$tmp" "https://codeload.github.com/identixia-IDV/facesdk-ios/tar.gz/refs/tags/v${VERSION}"
  rm -rf /tmp/facesdk-ios-src && mkdir -p /tmp/facesdk-ios-src
  tar -xzf "$tmp" -C /tmp/facesdk-ios-src
  src_root="$(find /tmp/facesdk-ios-src -maxdepth 2 -type d -name 'facesdk-ios-*' | head -1)"
  mkdir -p "$ENGINE_DIR"
  cp -R "${src_root}/Sources/IdentixiaFaceEngine/." "$ENGINE_DIR/"
fi
echo "facesdk-ios ${VERSION} ready under ${IOS_DIR}"
