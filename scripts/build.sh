#!/usr/bin/env bash
# Signs with a Developer ID Application identity if the keychain holds one, else with the self-signed
# certificate from setup-signing.sh. STARKIT_IDENTITY overrides both.
#
# The identity must not change between builds, or TCC drops the Accessibility grant that Paste
# needs. After a change, re-ticking the box is not enough: `tccutil reset Accessibility` on the
# bundle identifier, then grant it again.
set -euo pipefail

cd "$(dirname "$0")/.."

IDENTITY="${STARKIT_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
	# `find-identity -v` instead of `find-certificate`, because it lists only trusted identities,
	# which a Developer ID is and the self-signed certificate is not.
	found="$(security find-identity -v -p codesigning 2>/dev/null |
		sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p')"
	if [ "$(printf '%s' "$found" | grep -c . || true)" -gt 1 ]; then
		echo "! This keychain holds more than one Developer ID Application identity:" >&2
		echo "$found" | sed 's/^/    /' >&2
		echo "  Set STARKIT_IDENTITY to the one that signs Starkit. Picking for you would risk" >&2
		echo "  changing the app's designated requirement, which drops the Accessibility grant." >&2
		exit 1
	fi
	IDENTITY="${found:-Starkit Self-Signed}"
fi

# Notarization requires a secure timestamp and the hardened runtime. A self-signed certificate can
# reach no timestamp authority.
case "$IDENTITY" in
"Developer ID Application:"*) SIGN_OPTIONS=(--options runtime --timestamp) ;;
*) SIGN_OPTIONS=(--timestamp=none) ;;
esac

APP="build/Starkit.app"
CONFIGURATION="${1:-release}"
# Read from Info.plist: the bundle identifier is part of the designated requirement, so a copy that
# drifted would invalidate the Accessibility grant.
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Resources/Info.plist)"

swift build -c "$CONFIGURATION"
BINARY="$(swift build -c "$CONFIGURATION" --show-bin-path)/Starkit"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/Starkit"
cp Resources/Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' >"$APP/Contents/PkgInfo"

# Before codesign: a file dropped in afterwards invalidates the signature. `build/` is excluded for
# its size, and src/registry.gleam because it is generated per home.
rsync -a --delete --exclude 'build/' --exclude '.DS_Store' --exclude 'src/registry.gleam' \
	seed/ "$APP/Contents/Resources/seed/"

# Drawn by the app itself, then packed by iconutil. Before codesign, like the seed.
ICONSET="build/Starkit.iconset"
rm -rf "$ICONSET"
"$BINARY" icon "$ICONSET" >/dev/null
iconutil --convert icns "$ICONSET" --output "$APP/Contents/Resources/Starkit.icns"
rm -rf "$ICONSET"

if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
	codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "${SIGN_OPTIONS[@]}" "$APP"
	echo "✓ Signed with '$IDENTITY', so the Accessibility grant survives rebuilds."
else
	codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
	echo "! No '$IDENTITY' certificate found, so this build is signed ad-hoc."
	echo "  Every rebuild changes the signature, so the grant stops matching and Paste stops"
	echo "  working, and re-ticking the box does not bring it back."
	echo "  Run scripts/setup-signing.sh once to fix that."
fi

echo "→ $APP"
