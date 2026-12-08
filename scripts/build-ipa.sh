#!/usr/bin/env bash
# Baut ein unsigniertes Release-Archiv und packt es als build/FocusFeed.ipa.
# SideStore signiert die .ipa beim Installieren selbst mit deiner Apple-ID.
#
# Voraussetzungen: Xcode, XcodeGen (brew install xcodegen)
# Benutzung:       ./scripts/build-ipa.sh
set -euo pipefail
cd "$(dirname "$0")/.."

command -v xcodegen >/dev/null || { echo "XcodeGen fehlt: brew install xcodegen" >&2; exit 1; }

BUILD_DIR="build"
ARCHIVE="$BUILD_DIR/FocusFeed.xcarchive"
IPA="$BUILD_DIR/FocusFeed.ipa"

xcodegen generate --quiet
rm -rf "$ARCHIVE" "$BUILD_DIR/ipa" "$IPA"
mkdir -p "$BUILD_DIR"

xcodebuild archive \
  -project FocusFeed.xcodeproj \
  -scheme FocusFeed \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  2>&1 | scripts/xcode-annotate.sh

APP="$ARCHIVE/Products/Applications/FocusFeed.app"
[[ -d "$APP" ]] || { echo "FocusFeed.app nicht im Archiv gefunden" >&2; exit 1; }

# .ipa = ZIP mit Payload/FocusFeed.app
mkdir -p "$BUILD_DIR/ipa/Payload"
cp -R "$APP" "$BUILD_DIR/ipa/Payload/"
(cd "$BUILD_DIR/ipa" && zip -qry "../FocusFeed.ipa" Payload)
rm -rf "$BUILD_DIR/ipa"

echo "Fertig: $IPA ($(du -h "$IPA" | cut -f1))"
