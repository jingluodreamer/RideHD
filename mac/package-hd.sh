#!/bin/sh
# Build on the system volume, keeping Godot import data and ExFAT sidecars
# out of the source tree and the final bundle.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd -P)
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    echo '用法  sh mac/package-hd.sh 新应用路径.app [arm64|x86_64]' >&2
    exit 2
fi
destination=$1
arch=arm64
if [ "$#" -eq 2 ]; then arch=$2; fi
case "$arch" in
    arm64|x86_64) ;;
    *) echo '请选择 arm64 或 x86_64。' >&2; exit 2 ;;
esac
if [ -e "$destination" ]; then echo "应用已存在，请指定新路径。" >&2; exit 1; fi
godot=${GODOT:-"$HOME/Applications/Godot.app/Contents/MacOS/Godot"}
if [ ! -x "$godot" ]; then godot=/Applications/Godot.app/Contents/MacOS/Godot; fi
if [ ! -x "$godot" ]; then echo "请安装 Godot 4.8 或用 GODOT 指定程序路径。" >&2; exit 1; fi
templates=${GODOT_MAC_TEMPLATE:-"$HOME/Library/Application Support/Godot/export_templates/4.8.stable/macos.zip"}
if [ ! -f "$templates" ]; then echo "请安装 Godot 4.8 的 macOS 导出模板。" >&2; exit 1; fi
work=$(mktemp -d "${TMPDIR:-/tmp}/ridehd.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export COPYFILE_DISABLE=1
app="$work/RideHD.app"
project="$work/game"
mkdir -p "$project"
rsync -rt --exclude='._*' --exclude='.godot/' "$root/godot/" "$project/"
checked_godot() {
    status=0
    "$godot" --headless --path "$project" "$@" > "$work/godot.log" 2>&1 || status=$?
    if [ "$status" -ne 0 ] || grep -Eq 'SCRIPT ERROR:|^ERROR:' "$work/godot.log"; then
        cat "$work/godot.log" >&2
        exit 1
    fi
}
checked_godot --import
checked_godot --check-only --script res://main.gd
checked_godot --export-pack macOS "$work/RideHD.pck"
test -s "$work/RideHD.pck"
bin="$app/Contents/MacOS"
assets="$app/Contents/Resources"
plist="$app/Contents/Info.plist"
mkdir -p "$bin" "$assets"
unzip -p "$templates" "macos_template.app/Contents/MacOS/godot_macos_release.$arch" > "$bin/RideHD"
unzip -p "$templates" "macos_template.app/Contents/Resources/PrivacyInfo.xcprivacy" > "$assets/PrivacyInfo.xcprivacy"
chmod 755 "$bin/RideHD"
cp "$work/RideHD.pck" "$root/mac/Ride.icns" "$root/mac/GODOT_LICENSE.txt" "$root/mac/GODOT_COPYRIGHT.txt" "$assets/"
cp "$root/LICENSE" "$assets/AGPL-3.0.txt"
cp "$root/godot/fonts/OFL.txt" "$assets/RideSans-OFL.txt"
cp "$root/mac/Info.plist" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier io.github.jingluodreamer.ridehd" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable RideHD" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion 2" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString 2.0.0" "$plist"
/usr/libexec/PlistBuddy -c "Set :NSHumanReadableCopyright RideHD · AGPL-3.0 · https://github.com/jingluodreamer/RideHD/tree/v2.0.0" "$plist"
for field in CFBundleName CFBundleDisplayName; do
    /usr/libexec/PlistBuddy -c "Set :$field 疾风公路 · RideHD" "$plist"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
ditto --norsrc --noextattr "$app" "$destination"
