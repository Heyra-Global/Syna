#!/bin/zsh
# Builds Sýna with a stable signing identity and installs it in /Applications.
# A stable identity keeps the Accessibility permission across rebuilds; the ad-hoc default loses it every time.
# Usage: zsh ./install.sh [signing identity]   (default: the first "Apple Development" identity in the keychain)
set -euo pipefail
cd -- "${0:A:h}"
identity="${1:-$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/{print $2; exit}')}"
if [[ -z "$identity" ]]; then
    echo "No Apple Development signing identity found. Pass one as the first argument." >&2
    exit 1
fi
osascript -e 'quit app id "io.heyra.syna"' 2>/dev/null || true
for _ in {1..10}; do pgrep -f "Contents/MacOS/Syna" >/dev/null || break; sleep 1; done
AIRPOINTER_SIGNING_IDENTITY="$identity" zsh ./build.sh
lsregister=/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister
rm -rf "/Applications/Sýna.app"
ditto "Sýna.app" "/Applications/Sýna.app"
# Only the installed copy should open from Spotlight and Launchpad.
"$lsregister" -u "$PWD/Sýna.app" 2>/dev/null || true
"$lsregister" -f "/Applications/Sýna.app"
codesign --verify --deep --strict "/Applications/Sýna.app"
echo "Installed /Applications/Sýna.app, signed by: $identity"
