#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
DERIVED="$WORK_DIR/DerivedData"
OUT="$PWD/output"

# The app is intentionally built for a real iPhone without an Apple
# provisioning profile. Sign it using your personal Apple account locally
# before attempting to install. It is not installable unsigned.
xcodebuild \
  -project ComprasDeCasa.xcodeproj \
  -scheme ComprasDeCasa \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="$DERIVED/Build/Products/Release-iphoneos/ComprasDeCasa.app"
test -d "$APP"
test -f "$APP/ComprasDeCasa"
test -f "$APP/Info.plist"

/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$APP/Info.plist"
xcrun lipo -archs "$APP/ComprasDeCasa" | grep -qw arm64

mkdir -p "$WORK_DIR/Payload" "$OUT"
ditto "$APP" "$WORK_DIR/Payload/ComprasDeCasa.app"
rm -f "$OUT/ComprasDeCasa.ipa"
ditto -c -k --keepParent "$WORK_DIR/Payload" "$OUT/ComprasDeCasa.ipa"
unzip -t "$OUT/ComprasDeCasa.ipa"
unzip -Z1 "$OUT/ComprasDeCasa.ipa" | grep -Fx 'Payload/ComprasDeCasa.app/Info.plist' >/dev/null
echo "IPA sem assinatura criado em: $OUT/ComprasDeCasa.ipa"
