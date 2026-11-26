#!/bin/sh
# Installs or updates Anki Review from the latest GitHub release.
#   curl -fsSL https://raw.githubusercontent.com/eludif/macos-anki-review/main/scripts/install.sh | sh
# Installs to /Applications when writable, otherwise ~/Applications. Never uses sudo.
set -eu

url="https://github.com/eludif/macos-anki-review/releases/latest/download/AnkiReview.zip"
app="Anki Review.app"

dest=/Applications
[ -w "$dest" ] || dest="$HOME/Applications"
mkdir -p "$dest"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Downloading the latest Anki Review…"
curl -fsSL "$url" -o "$tmp/AnkiReview.zip"
ditto -x -k "$tmp/AnkiReview.zip" "$tmp"
[ -d "$tmp/$app" ] || { echo "The download did not contain $app" >&2; exit 1; }

pkill -f "$app/Contents/MacOS/AnkiReview" 2>/dev/null || true
rm -rf "$dest/$app"
mv "$tmp/$app" "$dest/"
# The app is not notarized yet; clearing the download flag skips the Gatekeeper prompt.
xattr -dr com.apple.quarantine "$dest/$app" 2>/dev/null || true

echo "Installed to $dest/$app"
open "$dest/$app"
