#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -d /Applications/Xcode_27.2.app ]]; then
    export DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer
fi
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcodegen generate --spec preview-phone.yml
out="$PWD/preview-output"
build="$out/build"
app="$build/Build/Products/Release-iphoneos/SamaePreviewPhone.app"
ipa="$out/Samae-Preview-78ce7ad-Unsigned.ipa"
mkdir -p "$out"
xcodebuild -project SamaePreviewPhone.xcodeproj -scheme SamaePreviewPhone     -configuration Release -sdk iphoneos -destination 'generic/platform=iOS'     -derivedDataPath "$build" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build     | tee "$out/build.log"
staging=$(mktemp -d)
trap 'rm -rf -- "$staging"' EXIT
mkdir -p "$staging/Payload"
ditto "$app" "$staging/Payload/SamaePreviewPhone.app"
(cd "$staging" && zip -q -r "$staging/preview.ipa" Payload)
python3 scripts/verify-preview-ipa.py "$staging/preview.ipa"
mv -f "$staging/preview.ipa" "$ipa"
(cd "$out" && shasum -a 256 "$(basename "$ipa")" > SHA256SUMS.txt)
