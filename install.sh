#!/bin/sh
# Builds FocusStint, installs it in Applications and opens it. Run it again to update.
set -eu
cd "$(dirname "$0")"

name="FocusStint"
shortcut="FocusStint Switch"

step() { printf '\n\033[1m%s\033[0m\n' "$1"; }
fail() { printf '\n%s\n' "$1" >&2; exit 1; }
has_shortcut() { shortcuts list 2>/dev/null | grep -qxF "$shortcut"; }

step "Checking your Mac"
[ "$(uname)" = Darwin ] || fail "FocusStint only runs on macOS."
macos=$(sw_vers -productVersion)
[ "${macos%%.*}" -ge 14 ] || fail "FocusStint needs macOS 14 or later. This Mac has macOS $macos."

# Use Xcode even when the Mac is set to the Command Line Tools, which may not be enough.
if ! xcodebuild -version >/dev/null 2>&1; then
    xcode=/Applications/Xcode.app
    [ -d "$xcode" ] || xcode=$(mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" | head -n 1)
    [ -n "$xcode" ] || fail "Xcode is needed to build FocusStint.
Install it from the App Store, open it once, then run this script again:
https://apps.apple.com/app/xcode/id497799835"
    export DEVELOPER_DIR="$xcode/Contents/Developer"
fi
xcode_version=$(xcodebuild -version 2>/dev/null | awk 'NR == 1 { print $2 }')
[ -n "$xcode_version" ] && xcodebuild -license check >/dev/null 2>&1 ||
    fail "Xcode isn't set up yet. Open it once, accept the license, then run this script again."
[ "${xcode_version%%.*}" -ge 16 ] || fail "Xcode 16 or later is needed. This Mac has Xcode $xcode_version."
echo "macOS $macos and Xcode $xcode_version: OK"

step "Building $name"
./build.sh

step "Installing $name"
folder=/Applications
if [ ! -w "$folder" ]; then
    folder="$HOME/Applications"
    mkdir -p "$folder"
fi
if pkill -x "$name"; then
    echo "Closed the running $name."
    sleep 1
fi
rm -rf "$folder/$name.app"
mv "build/$name.app" "$folder/"
echo "Installed in $folder"

if ! has_shortcut && [ -t 0 ]; then
    step "Do Not Disturb (optional)"
    echo "$name can silence notifications while you focus. macOS allows this only through"
    echo "a shortcut, which you add once."
    printf 'Set it up now? [y/N] '
    read -r answer || answer=
    case "$answer" in
    [Yy]*)
        open "$folder/$name.app/Contents/Resources/$shortcut.shortcut"
        echo "Click \"Add Shortcut\" in the window that opens. Waiting for up to 2 minutes..."
        tries=0
        while ! has_shortcut && [ "$tries" -lt 120 ]; do
            sleep 1
            tries=$((tries + 1))
        done
        if has_shortcut; then
            defaults write com.mischiedorian.focusstint doNotDisturbEnabled -bool true
            echo "Done. You can turn it off in $name with the Do Not Disturb checkbox."
        else
            echo "The shortcut wasn't added. You can do it later: tick the Do Not Disturb checkbox in $name."
        fi
        ;;
    esac
fi

open "$folder/$name.app"
step "$name is ready"
echo "Look for the timer icon in the menu bar."
