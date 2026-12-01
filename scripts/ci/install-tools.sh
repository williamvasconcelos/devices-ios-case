#!/bin/bash
# Installs pinned versions of the command-line tools used by CI, from their GitHub releases, and checks each
# download against its SHA-256. Pinned so a new tool release can't change lint results or the generated project
# without a commit. Keep these versions in sync with the README.
#
# Usage: scripts/ci/install-tools.sh swiftlint swiftformat xcodegen
set -euo pipefail

SWIFTLINT_VERSION=0.65.0
SWIFTLINT_SHA256=d6cb0aa7a2f5f1ef306fc9e37bcb54dc9a26facc8f7784ac0c3dd3eccf5c6ba6
SWIFTFORMAT_VERSION=0.64.7
SWIFTFORMAT_SHA256=e82e224325cbd3403fc7b68caf6c917926dc106de3af875fca4b87e3c4634038
XCODEGEN_VERSION=2.46.0
XCODEGEN_SHA256=4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806

install() {
    local name=$1 url=$2 sha256=$3
    local dir="${RUNNER_TEMP:-/tmp}/tools/$name"
    mkdir -p "$dir"
    # Retries any failure, HTTP errors included: the release CDN sometimes answers with a non-standard error.
    curl -fsSL --retry 3 --retry-all-errors --retry-delay 5 -o "$dir.zip" "$url"
    if ! echo "$sha256  $dir.zip" | shasum -a 256 --check --status; then
        echo "::error::$name: the download doesn't match the pinned SHA-256"
        exit 1
    fi
    unzip -q -o "$dir.zip" -d "$dir"
    local binary
    binary=$(find "$dir" -type f -name "$name" -perm -u+x | head -1)
    if [ -z "$binary" ]; then
        echo "::error::$name: no executable named $name in the archive"
        exit 1
    fi
    dirname "$binary" >> "$GITHUB_PATH"
    echo "$name $("$binary" --version)"
}

for tool in "$@"; do
    case "$tool" in
    swiftlint)
        install swiftlint \
            "https://github.com/realm/SwiftLint/releases/download/$SWIFTLINT_VERSION/portable_swiftlint.zip" \
            "$SWIFTLINT_SHA256"
        ;;
    swiftformat)
        install swiftformat \
            "https://github.com/nicklockwood/SwiftFormat/releases/download/$SWIFTFORMAT_VERSION/swiftformat.zip" \
            "$SWIFTFORMAT_SHA256"
        ;;
    xcodegen)
        install xcodegen \
            "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN_VERSION/xcodegen.zip" \
            "$XCODEGEN_SHA256"
        ;;
    *)
        echo "::error::unknown tool: $tool"
        exit 1
        ;;
    esac
done
