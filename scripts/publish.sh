#!/usr/bin/env bash
# Turns a notarized build into a release people can install: the tag, the GitHub Release, and the
# cask that `brew install --cask jcalixte/tap/starkit` reads.
#
#   ./scripts/publish.sh 0.4.0            build, notarize, tag, release, cask
#   ./scripts/publish.sh 0.4.0 notes.md   the same, with prose you wrote instead of the generated notes
#   ./scripts/publish.sh --ship-only 0.4.0 [notes.md]   everything after the zip
#
# Generated notes come from the commit subjects since the last tag. `gh --generate-notes` builds
# from merged pull requests, and a repo pushed straight to main has none.
#
# Resources/Info.plist is checked, not edited: bump the version first.
#
# --ship-only takes the zip already in build/ and never rebuilds: a rebuild re-signs with a new
# timestamp, which is a different app from the one the notary ticket was issued against.
#
# The tap is a checkout at $STARKIT_TAP, defaulting to the sibling ../homebrew-tap.
set -euo pipefail

cd "$(dirname "$0")/.."

SHIP_ONLY=no
if [ "${1:-}" = "--ship-only" ]; then
	SHIP_ONLY=yes
	shift
fi

VERSION="${1:?usage: ./scripts/publish.sh [--ship-only] <version> <notes-file>}"
VERSION="${VERSION#v}"
NOTES="${2:-}"

TAG="v$VERSION"
REPO="jcalixte/starkit"
APP="build/Starkit.app"
ZIP="build/Starkit-$VERSION.zip"
TAP="${STARKIT_TAP:-$(cd .. && pwd)/homebrew-tap}"
CASK="$TAP/Casks/starkit.rb"
GH="${GH:-gh}"

die() {
	echo "! $*" >&2
	exit 1
}

WORK="$(mktemp -d -t starkit-publish)"
trap 'rm -rf "$WORK"' EXIT

# Only the commit types that describe what changed for someone deciding whether to upgrade. Run
# after the tag exists: the range is measured from it.
generate_notes() {
	local previous range changed
	previous="$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null || true)"
	range="${previous:+$previous..}$TAG"

	changed="$(git log --reverse --format='%s' "$range" |
		sed -n -E 's/^(feat|fix|perf|refactor)(\([^)]+\))?: /- /p')"
	[ -n "$changed" ] || changed="- Documentation and packaging."

	printf '## What changed\n\n%s\n\n' "$changed"
	printf 'Signed with a Developer ID, notarized and stapled.\n'
	if [ -n "$previous" ]; then
		printf '\n**Full Changelog**: https://github.com/%s/compare/%s...%s\n' \
			"$REPO" "$previous" "$TAG"
	fi
}

# Everything that can be refused before anything is built, tagged or uploaded: a release that fails
# halfway leaves a tag with no download behind it.
command -v "$GH" >/dev/null || die "gh is not on PATH. Set GH=/path/to/gh, or brew install gh."
[ -z "$NOTES" ] || [ -s "$NOTES" ] || die "$NOTES is empty or not there."
[ -f "$CASK" ] || die "No cask at $CASK. Set STARKIT_TAP to your homebrew-tap checkout."

[ "$(git symbolic-ref --short HEAD)" = "main" ] || die "Not on main."
[ -z "$(git status --porcelain)" ] || die "The working tree is not clean."
git fetch --tags --quiet origin
git rev-parse --verify --quiet "refs/tags/$TAG" >/dev/null && die "$TAG already exists."
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] ||
	die "HEAD is not origin/main. Push the version bump first."

IN_PLIST="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
[ "$IN_PLIST" = "$VERSION" ] ||
	die "Info.plist says $IN_PLIST, not $VERSION. Bump it, commit it, push it, then publish."

[ -z "$(git -C "$TAP" status --porcelain)" ] || die "The tap at $TAP is not clean."
git -C "$TAP" pull --ff-only --quiet

if [ "$SHIP_ONLY" = no ]; then
	./scripts/release.sh
fi

# Stands between a resumed release and one that ships an older build under a newer tag.
[ -f "$ZIP" ] || die "$ZIP is not there. Run without --ship-only, or ./scripts/release.sh."
xcrun stapler validate "$APP" >/dev/null 2>&1 ||
	die "$APP has no notary ticket stapled. ./scripts/release.sh --staple-only finishes that."

# The tag is pushed before the release that refers to it. One push reaches both remotes: origin
# carries a pushurl for each.
git tag "$TAG"
git push origin "$TAG"

if [ -z "$NOTES" ]; then
	NOTES="$WORK/notes.md"
	generate_notes >"$NOTES"
	echo "→ notes, from the commits since the last tag:"
	sed 's/^/  /' "$NOTES"
fi

"$GH" release create "$TAG" "$ZIP" --repo "$REPO" \
	--title "Starkit $VERSION" --notes-file "$NOTES"

# Hashed from what GitHub serves instead of from the file on this disk, because a wrong sha256
# fails at `brew install` on someone else's machine.
SERVED="$WORK/served.zip"
curl -fsSL -o "$SERVED" "https://github.com/$REPO/releases/download/$TAG/Starkit-$VERSION.zip"
SHA="$(shasum -a 256 "$SERVED" | cut -d' ' -f1)"
[ "$SHA" = "$(shasum -a 256 "$ZIP" | cut -d' ' -f1)" ] ||
	die "What GitHub is serving is not what was uploaded. The release is up; the cask is not bumped."

# Only these two lines of the cask change: its url interpolates #{version}.
sed -i.bak -E \
	-e "s#(version \")[0-9]+\.[0-9]+\.[0-9]+(\")#\1$VERSION\2#" \
	-e "s#(sha256 \")[0-9a-f]{64}(\")#\1$SHA\2#" \
	"$CASK"
rm -f "$CASK.bak"
grep -q "\"$VERSION\"" "$CASK" && grep -q "$SHA" "$CASK" ||
	die "The cask did not take the bump: $CASK is edited but not committed."

git -C "$TAP" add Casks/starkit.rb
git -C "$TAP" commit -m "starkit $VERSION"
git -C "$TAP" push

echo "✓ Starkit $VERSION: https://github.com/$REPO/releases/tag/$TAG"
echo "  brew upgrade --cask starkit reads $SHA"
