#!/usr/bin/env bash
# Builds an unsigned arm64 iOS/iPadOS sideload .ipa for Sideloadly, AltStore, SideStore, and TrollStore.
# - Uses Release optimizations (-O, no debug dylibs) targeting generic/platform=iOS (iOS/iPadOS 15.0+).
# - Strips embedded Watch/PangmiClockWatch.app so the IPA uses 2 App IDs (within the free 3-App-ID limit).
# - Ad-hoc signs app + widget extension with their entitlements so sideloaders preserve/remap App Groups.
# - Passes GRANT_PASS by default so live weather works outside App Store IAP (use --strict-release to omit).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_DIR="$ROOT_DIR/app"
OUT_DIR="$APP_DIR/build-release"
DERIVED_DIR="$OUT_DIR/DerivedData"
STAGE_DIR="$OUT_DIR/stage"

VERSION=""
GRANT_PASS_FLAG="GRANT_PASS"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --version)
            VERSION="$2"
            shift 2
            ;;
        --strict-release)
            GRANT_PASS_FLAG=""
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--version v1.0.0] [--strict-release]"
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

if [[ -z "$VERSION" ]]; then
    MARKETING="$(awk -F'"' '/MARKETING_VERSION:/{print $2; exit}' "$APP_DIR/project.yml")"
    VERSION="v${MARKETING:-1.0.0}"
fi

IPA_NAME="PangmiClock-${VERSION}.ipa"
IPA_PATH="$OUT_DIR/$IPA_NAME"
SHA_PATH="${IPA_PATH}.sha256"

rm -rf "$STAGE_DIR" "$IPA_PATH" "$SHA_PATH"
mkdir -p "$OUT_DIR" "$STAGE_DIR/Payload"

echo "==> Building PangmiClock (Release, generic/platform=iOS, arm64)..."
BUILD_ARGS=(
    -project "$APP_DIR/PangmiClock.xcodeproj"
    -scheme PangmiClock
    -configuration Release
    -destination "generic/platform=iOS"
    -derivedDataPath "$DERIVED_DIR"
    CODE_SIGNING_ALLOWED=NO
    CODE_SIGNING_REQUIRED=NO
    CODE_SIGN_IDENTITY=""
    DEVELOPMENT_TEAM=""
)
if [[ -n "$GRANT_PASS_FLAG" ]]; then
    BUILD_ARGS+=(SWIFT_ACTIVE_COMPILATION_CONDITIONS="$GRANT_PASS_FLAG")
fi

xcodebuild "${BUILD_ARGS[@]}" build

BUILT_APP="$DERIVED_DIR/Build/Products/Release-iphoneos/PangmiClock.app"
if [[ ! -d "$BUILT_APP" ]]; then
    echo "Error: built app not found at $BUILT_APP" >&2
    exit 1
fi

echo "==> Staging Payload/PangmiClock.app..."
cp -R "$BUILT_APP" "$STAGE_DIR/Payload/PangmiClock.app"
STAGED_APP="$STAGE_DIR/Payload/PangmiClock.app"

# Strip Watch companion app so free Apple Accounts stay within the 3-App-ID cap (App + Widgets = 2).
rm -rf "$STAGED_APP/Watch"
find "$STAGED_APP" -name "embedded.mobileprovision" -delete
find "$STAGED_APP" -name "_CodeSignature" -type d -exec rm -rf {} +

# Ad-hoc sign with entitlements so Sideloadly / AltStore / SideStore / TrollStore can read and remap App Groups.
WIDGET_APPEX="$STAGED_APP/PlugIns/PangmiClockWidgets.appex"
if [[ -d "$WIDGET_APPEX" ]]; then
    codesign --force --sign - \
        --entitlements "$APP_DIR/Resources/PangmiClockWidgets.entitlements" \
        --timestamp=none \
        "$WIDGET_APPEX"
fi
codesign --force --sign - \
    --entitlements "$APP_DIR/Resources/PangmiClock.entitlements" \
    --timestamp=none \
    "$STAGED_APP"

echo "==> Packaging $IPA_PATH..."
(cd "$STAGE_DIR" && zip -qry "$IPA_PATH" Payload)
(cd "$OUT_DIR" && shasum -a 256 "$IPA_NAME" > "$SHA_PATH")

echo "==> Verification:"
echo "  IPA: $IPA_PATH ($(du -h "$IPA_PATH" | awk '{print $1}'))"
echo "  SHA-256: $(cat "$SHA_PATH")"
echo "  App arch: $(lipo -info "$STAGED_APP/PangmiClock")"
echo "  App MinimumOSVersion: $(plutil -extract MinimumOSVersion raw "$STAGED_APP/Info.plist")"
if [[ -d "$WIDGET_APPEX" ]]; then
    echo "  Widget arch: $(lipo -info "$WIDGET_APPEX/PangmiClockWidgets")"
    echo "  Widget MinimumOSVersion: $(plutil -extract MinimumOSVersion raw "$WIDGET_APPEX/Info.plist")"
fi
echo "  Watch stripped: $([[ ! -d "$STAGED_APP/Watch" ]] && echo yes || echo NO)"
echo "  Debug dylib absent: $([[ ! -f "$STAGED_APP/PangmiClock.debug.dylib" ]] && echo yes || echo NO)"
echo "  App entitlements:"
codesign -d --entitlements :- "$STAGED_APP" 2>/dev/null | grep -E "application-groups|group\.com\.pangmiclock" || true
