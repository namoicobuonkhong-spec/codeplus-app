#!/bin/bash
# Tải ONNX Runtime dựng sẵn (static) cho iOS + macOS rồi ghép thành một xcframework cho SPM.
set -euo pipefail
V=${ORT_VERSION:-1.29.1}
D=$(cd "$(dirname "$0")/.." && pwd)
OUT="$D/Core/Vendor/onnxruntime.xcframework"
[ -d "$OUT" ] && { echo "Đã có $OUT"; exit 0; }
T=$(mktemp -d)
cd "$T"
for k in ios macos; do
  curl -sSL --retry 4 -o $k.zip "https://github.com/csukuangfj/onnxruntime-libs/releases/download/v$V/onnxruntime-$k-static-xcframework-$V.xcframework.zip"
  mkdir $k && (cd $k && unzip -q ../$k.zip)
done
find . -maxdepth 4 -name "*.framework" -o -maxdepth 4 -name "Info.plist" | head -20
ARGS=()
while IFS= read -r f; do ARGS+=(-framework "$f"); done < <(find "$T/ios" "$T/macos" -type d -name "onnxruntime.framework" | grep -v "/Versions/")
echo "Ghép: ${ARGS[*]}"
mkdir -p "$D/Core/Vendor"
xcodebuild -create-xcframework "${ARGS[@]}" -output "$OUT"
H=$(dirname "$(find "$T/macos" -name onnxruntime_c_api.h | head -1)")
ls "$H"
for f in "$H"/*.h; do cp "$f" "$D/Core/Sources/COrt/include/"; done
ls "$OUT"
