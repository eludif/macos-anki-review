#!/bin/sh
# Builds "Anki Review.app" in ./build.
#   --install  also copy it to ~/Applications
#   --zip      also write build/AnkiReview.zip, the release asset install.sh downloads
set -eu
cd "$(dirname "$0")/.."

# Fall back to the Command Line Tools if Xcode is installed but its licence is not accepted.
if ! swift --version >/dev/null 2>&1 && [ -d /Library/Developer/CommandLineTools ]; then
    export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

swift build -c release
bin="$(swift build -c release --show-bin-path)/AnkiReview"

app="build/Anki Review.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin" "$app/Contents/MacOS/AnkiReview"
cp Resources/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "Built $app"

if [ "${1:-}" = "--zip" ]; then
    rm -f build/AnkiReview.zip
    ditto -c -k --keepParent "$app" build/AnkiReview.zip
    echo "Packed build/AnkiReview.zip"
fi

if [ "${1:-}" = "--install" ]; then
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/Anki Review.app"
    cp -R "$app" "$HOME/Applications/"
    echo "Installed to ~/Applications/Anki Review.app"
fi
