#!/usr/bin/env bash
#
# Builds SeaPort.app and packages it as a DMG. Runs locally and in CI.
#
# Signing is ad-hoc by default. Set CODE_SIGN_IDENTITY to a
# "Developer ID Application: ..." identity (and DEVELOPMENT_TEAM) to sign
# for distribution, and provide notary credentials to notarize.
#
# Environment (all optional):
#   VERSION              marketing version   (default: MARKETING_VERSION in project.yml)
#   BUILD_NUMBER         build number        (default: CURRENT_PROJECT_VERSION in project.yml)
#   CODE_SIGN_IDENTITY   signing identity    (default: "-", ad-hoc)
#   DEVELOPMENT_TEAM     10-char team ID     (required with a Developer ID identity)
#   NOTARY_PROFILE       notarytool keychain profile, or
#   NOTARY_KEY_PATH + NOTARY_KEY_ID + NOTARY_ISSUER_ID   App Store Connect API key
#   DMGBUILD             path to dmgbuild    (default: dmgbuild on PATH)
#
# Output: build/SeaPort-<version>.dmg and build/SeaPort-<version>.dmg.sha256

set -euo pipefail
cd "$(dirname "$0")/.."

project_setting() {
    awk -v key="$1" '$1 == key":" {gsub(/"/, "", $2); print $2; exit}' project.yml
}

VERSION="${VERSION:-$(project_setting MARKETING_VERSION)}"
BUILD_NUMBER="${BUILD_NUMBER:-$(project_setting CURRENT_PROJECT_VERSION)}"
IDENTITY="${CODE_SIGN_IDENTITY:--}"
DMGBUILD="${DMGBUILD:-dmgbuild}"

BUILD_DIR="$(pwd)/build"
ARCHIVE="$BUILD_DIR/SeaPort.xcarchive"
APP="$BUILD_DIR/SeaPort.app"
DMG="$BUILD_DIR/SeaPort-${VERSION}.dmg"

if [[ "$IDENTITY" == "-" ]]; then
    echo "==> Signing: ad-hoc (not notarized; Gatekeeper will ask users to approve it)"
else
    : "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM when signing with a Developer ID identity}"
    echo "==> Signing: $IDENTITY"
fi

notarize() {
    if [[ -n "${NOTARY_PROFILE:-}" ]]; then
        xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait
    else
        xcrun notarytool submit "$1" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" \
            --issuer "$NOTARY_ISSUER_ID" --wait
    fi
}

xcbeautify_or_cat() {
    if command -v xcbeautify >/dev/null; then xcbeautify --quiet; else cat; fi
}

should_notarize() {
    [[ "$IDENTITY" != "-" ]] && { [[ -n "${NOTARY_PROFILE:-}" ]] || [[ -n "${NOTARY_KEY_PATH:-}" ]]; }
}

echo "==> SeaPort $VERSION ($BUILD_NUMBER)"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "==> Generating Xcode project"
xcodegen generate --quiet

echo "==> Archiving"
xcodebuild archive \
    -project SeaPort.xcodeproj \
    -scheme SeaPort \
    -configuration Release \
    -destination "generic/platform=macOS" \
    -archivePath "$ARCHIVE" \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="$IDENTITY" \
    DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}" \
    OTHER_CODE_SIGN_FLAGS="$([[ "$IDENTITY" == "-" ]] || echo --timestamp)" \
    | xcbeautify_or_cat

cp -R "$ARCHIVE/Products/Applications/SeaPort.app" "$APP"
codesign --verify --deep --strict "$APP"
echo "==> Built $(defaults read "$APP/Contents/Info" CFBundleShortVersionString) ($(defaults read "$APP/Contents/Info" CFBundleVersion))"

if should_notarize; then
    echo "==> Notarizing app"
    ZIP="$BUILD_DIR/SeaPort.zip"
    /usr/bin/ditto -c -k --keepParent "$APP" "$ZIP"
    notarize "$ZIP"
    xcrun stapler staple "$APP"
    rm -f "$ZIP"
fi

echo "==> Building DMG"
"$DMGBUILD" -s Scripts/dmg-settings.py -D app="$APP" -D background=Scripts/dmg-background.png \
    "SeaPort" "$DMG"

# Packaging must not touch the signed bundle (e.g. Finder metadata breaks the seal).
MOUNT=$(hdiutil attach -nobrowse -readonly -noautoopen "$DMG" | awk -F'\t' '/\/Volumes\// {print $3; exit}')
VERIFIED=0
codesign --verify --deep --strict "$MOUNT/SeaPort.app" && VERIFIED=1
hdiutil detach "$MOUNT" -quiet
[[ "$VERIFIED" == 1 ]] || { echo "error: SeaPort.app inside the DMG fails signature verification" >&2; exit 1; }

if [[ "$IDENTITY" != "-" ]]; then
    codesign --force --sign "$IDENTITY" --timestamp "$DMG"
fi

if should_notarize; then
    echo "==> Notarizing DMG"
    notarize "$DMG"
    xcrun stapler staple "$DMG"
fi

(cd "$BUILD_DIR" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
echo "==> Done: $DMG"
cat "$DMG.sha256"
