#!/bin/sh
# Builds build/FocusStint.app
set -eu
cd "$(dirname "$0")"

swift build -c release --product FocusStint

app=build/FocusStint.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp "$(swift build -c release --show-bin-path)/FocusStint" "$app/Contents/MacOS/FocusStint"
cp Resources/*.shortcut Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"

echo "Built $PWD/$app"
