#!/usr/bin/env bash
# Builds Starkit, installs it into /Applications, seeds $STARKIT_HOME (default ~/.starkit), and
# launches it. Safe to run again: an install never touches a Script you have edited.
set -euo pipefail

cd "$(dirname "$0")/.."

STARKIT_HOME="${STARKIT_HOME:-$HOME/.starkit}"
export STARKIT_HOME # The Starkit commands below read it too.
CONFIGURATION="${1:-release}"
DEST="/Applications/Starkit.app"

# The invoking shell's PATH, which is not how the app resolves the tools: a login-launched app asks
# the login shell (DESIGN.md §4, F9). The two can disagree.
for tool in gleam bun; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		echo "! The Toolchain is incomplete: '$tool' is not on this shell's PATH." >&2
		echo "  Install it, then run this again. If it is installed but your shell hides it," >&2
		echo "  $STARKIT_HOME/starkit.toml holds an override for exactly that case." >&2
		exit 1
	fi
done

./scripts/build.sh "$CONFIGURATION"

# A running bundle cannot be replaced underneath itself.
if pgrep -x Starkit >/dev/null 2>&1; then
	echo "Quitting the running Starkit…"
	pkill -x Starkit || true
	for _ in 1 2 3 4 5 6 7 8 9 10; do
		pgrep -x Starkit >/dev/null 2>&1 || break
		sleep 0.2
	done
fi

# Removed first: `ditto` merges directories, so a file dropped from the bundle would linger.
# `ditto` instead of `cp -R`, because it keeps the metadata the code signature needs.
rm -rf "$DEST"
ditto build/Starkit.app "$DEST"
codesign --verify --strict "$DEST"
echo "→ $DEST (signature verified)"

# Through the installed bundle instead of build/'s copy, because SMAppService registers whichever
# bundle the calling executable sits in.
if ! "$DEST/Contents/MacOS/Starkit" start-at-login on; then
	echo "! Starkit is installed, but it will not come back after a reboot." >&2
	echo "  Turn 'Start at Login' on from the menu bar item, or allow it in" >&2
	echo "  System Settings > General > Login Items." >&2
fi

# From the seed content inside the installed bundle instead of seed/ here, which is the path a Cask
# install takes.
"$DEST/Contents/MacOS/Starkit" seed

# Before the first build: a fresh $STARKIT_HOME has no registry.gleam, and `gleam build` fails on
# the missing module.
"$DEST/Contents/MacOS/Starkit" registry

echo "Building the Scripts…"
build_status=0
(cd "$STARKIT_HOME" && gleam build) || build_status=$?

open "$DEST"

if [ "$build_status" -ne 0 ]; then
	# Installed and launched regardless (DESIGN.md §4, F10), but still a failed install.
	echo "! Starkit is installed and running, but your Scripts do not compile (see above)." >&2
	exit 1
fi

echo "✓ Starkit is installed and running. ⌃⌘K summons the bar. Type a Keyword and press ↩."
