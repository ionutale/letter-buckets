#!/usr/bin/env bash
#
# Archive Letter Buckets and export the App Store IPA.
#
#   ./scripts/archive.sh --dry-run
#   ./scripts/archive.sh
#   ./scripts/archive.sh --build-number 42
#
# Environment overrides:
#   TEAM_ID   Apple Developer team (default V3YLAFRD23)
#   BUNDLE_ID App Store bundle id (default com.aiu-media.letterbuckets.ios)
#   SCHEME    Xcode scheme (default LetterBuckets)
#
# The archive uses Release configuration and automatic signing. If the Apple
# Distribution certificate or profile is missing, the archive still succeeds and
# the script stops at export with the actionable message below. No credentials
# are stored in this repository; see upload.md for the App Store Connect API key.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT="$IOS_DIR/LetterBuckets.xcodeproj"
SCHEME="${SCHEME:-LetterBuckets}"
TEAM_ID="${TEAM_ID:-V3YLAFRD23}"
BUNDLE_ID="${BUNDLE_ID:-com.aiu-media.letterbuckets.ios}"
EXPORT_OPTIONS="$IOS_DIR/ExportOptions.plist"
ARCHIVE_PATH="$IOS_DIR/build/LetterBuckets.xcarchive"
EXPORT_DIR="$IOS_DIR/build/export"
BUILD_NUMBER=""
DRY_RUN=0

usage() {
    sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            ;;
        --build-number)
            [[ $# -ge 2 ]] || die "--build-number needs a value."
            BUILD_NUMBER="$2"
            shift
            ;;
        --build-number=*)
            BUILD_NUMBER="${1#*=}"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "unknown argument: $1 (try --help)"
            ;;
    esac
    shift
done

if [[ -n "$BUILD_NUMBER" ]]; then
    [[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || die "--build-number must be an integer."
fi

[[ -d "$PROJECT" ]] || die "missing Xcode project at $PROJECT (run xcodegen generate)."
[[ -f "$EXPORT_OPTIONS" ]] || die "missing $EXPORT_OPTIONS."
plutil -lint "$EXPORT_OPTIONS" >/dev/null || die "$EXPORT_OPTIONS is not a valid plist."

if ! xcodebuild -project "$PROJECT" -list >/dev/null 2>&1; then
    die "xcodebuild cannot read $PROJECT."
fi
if ! xcodebuild -project "$PROJECT" -list | grep -Eq "^[[:space:]]+$SCHEME$"; then
    die "scheme $SCHEME is not in $PROJECT."
fi

# Resolve version/build and the effective bundle id without building.
BUILD_SETTINGS="$(
    xcodebuild \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -configuration Release \
        -showBuildSettings 2>/dev/null
)"
setting() {
    printf '%s\n' "$BUILD_SETTINGS" \
        | awk -F' = ' -v key="$1" \
            '$1 ~ "^[[:space:]]*" key "$" { print $2; exit }' \
        | tr -d '[:space:]'
}
MARKETING_VERSION="$(setting MARKETING_VERSION)"
EFFECTIVE_BUILD="$(setting CURRENT_PROJECT_VERSION)"
EFFECTIVE_BUNDLE="$(setting PRODUCT_BUNDLE_IDENTIFIER)"
MARKETING_VERSION="${MARKETING_VERSION:-1.0.0}"
EFFECTIVE_BUILD="${EFFECTIVE_BUILD:-1}"
EFFECTIVE_BUNDLE="${EFFECTIVE_BUNDLE:-$BUNDLE_ID}"

printf 'Letter Buckets archive\n'
printf '  team:       %s\n' "$TEAM_ID"
printf '  bundle:     %s (%s)\n' "$BUNDLE_ID" "$EFFECTIVE_BUNDLE"
printf '  scheme:     %s\n' "$SCHEME"
printf '  version:    %s (%s)\n' "$MARKETING_VERSION" "${BUILD_NUMBER:-$EFFECTIVE_BUILD}"
printf '  archive:    %s\n' "$ARCHIVE_PATH"
printf '  export:     %s\n' "$EXPORT_DIR/LetterBuckets.ipa"

if [[ "$DRY_RUN" == "1" ]]; then
    printf '\nDRY RUN PASS: project, scheme, team, bundle and export options resolved.\n'
    exit 0
fi

# A stale archive or export must never be mistaken for this run's output.
rm -rf "$ARCHIVE_PATH" "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"

ARCHIVE_ARGS=(
    archive
    -project "$PROJECT"
    -scheme "$SCHEME"
    -configuration Release
    -destination "generic/platform=iOS"
    -archivePath "$ARCHIVE_PATH"
    -allowProvisioningUpdates
    DEVELOPMENT_TEAM="$TEAM_ID"
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"
    CODE_SIGN_STYLE=Automatic
)
if [[ -n "$BUILD_NUMBER" ]]; then
    ARCHIVE_ARGS+=(CURRENT_PROJECT_VERSION="$BUILD_NUMBER")
fi

printf '\nArchiving Release…\n'
xcodebuild "${ARCHIVE_ARGS[@]}"

[[ -d "$ARCHIVE_PATH" ]] || die "xcodebuild did not create $ARCHIVE_PATH."

# ExportOptions is committed with the default team. Honour a TEAM_ID override
# without rewriting the committed file.
EXPORT_PLIST="$EXPORT_OPTIONS"
CLEANUP_PLIST=""
if [[ "$TEAM_ID" != "V3YLAFRD23" ]]; then
    EXPORT_PLIST="$(mktemp -t LetterBucketsExportOptions).plist"
    CLEANUP_PLIST="$EXPORT_PLIST"
    cp "$EXPORT_OPTIONS" "$EXPORT_PLIST"
    plutil -replace teamID -string "$TEAM_ID" "$EXPORT_PLIST"
fi
cleanup() {
    if [[ -n "$CLEANUP_PLIST" ]]; then
        rm -f "$CLEANUP_PLIST"
    fi
}
trap cleanup EXIT

printf '\nExporting App Store IPA…\n'
if ! xcodebuild \
    -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportOptionsPlist "$EXPORT_PLIST" \
    -exportPath "$EXPORT_DIR" \
    -allowProvisioningUpdates; then
    cat >&2 <<'MESSAGE'

The archive succeeded, but the App Store export failed.
Most often the Apple Distribution certificate or the App Store provisioning
profile for com.aiu-media.letterbuckets.ios is not available to team V3YLAFRD23.

Fix:
  1. Open the archive in Xcode > Organizer > Distribute App > App Store Connect
     and let automatic signing create the distribution certificate/profile, or
  2. Add the certificate/profile in the Apple Developer portal, then rerun:
       ./scripts/archive.sh
The archive is kept at ios/build/LetterBuckets.xcarchive.
MESSAGE
    exit 1
fi

# Xcode names the IPA after the scheme's display name ("Letter Buckets.ipa").
# Normalize the exported file to the stable path the upload guide expects.
EXPORTED_IPA="$(find "$EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print -quit)"
[[ -n "$EXPORTED_IPA" ]] || die "export finished without an .ipa in $EXPORT_DIR."
IPA_PATH="$EXPORT_DIR/LetterBuckets.ipa"
if [[ "$EXPORTED_IPA" != "$IPA_PATH" ]]; then
    mv "$EXPORTED_IPA" "$IPA_PATH"
fi

[[ -f "$IPA_PATH" ]] || die "export finished without $IPA_PATH."

printf '\nPASS: %s\n' "$ARCHIVE_PATH"
printf 'PASS: %s\n' "$IPA_PATH"
printf 'Next: upload with scripts/upload.md.\n'
