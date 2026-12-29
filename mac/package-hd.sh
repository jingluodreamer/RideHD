#!/bin/sh
# Build on the system volume, keeping Godot import data and ExFAT sidecars
# out of the source tree and the final bundle.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd -P)
exe=$1
data=$2
destination=$3
if [ -e "$destination" ]; then echo "应用已存在，请指定新路径。" >&2; exit 1; fi
godot=${GODOT:-"$HOME/Applications/Godot.app/Contents/MacOS/Godot"}
if [ ! -x "$godot" ]; then godot=/Applications/Godot.app/Contents/MacOS/Godot; fi
if [ ! -x "$godot" ]; then echo "请安装 Godot 4.8 或用 GODOT 指定程序路径。" >&2; exit 1; fi
templates=${GODOT_MAC_TEMPLATE:-"$HOME/Library/Application Support/Godot/export_templates/4.8.stable/macos.zip"}
if [ ! -f "$templates" ]; then echo "请安装 Godot 4.8 的 macOS 导出模板。" >&2; exit 1; fi
work=$(mktemp -d "${TMPDIR:-/tmp}/rr95-hd.XXXXXXXX")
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
sh "$root/mac/package.sh" "$exe" "$data" "$app"
bin="$app/Contents/MacOS"
assets="$app/Contents/Resources"
plist="$app/Contents/Info.plist"
unzip -p "$templates" macos_template.app/Contents/MacOS/godot_macos_release.arm64 > "$bin/RideHD"
chmod 755 "$bin/RideHD"
cp "$work/RideHD.pck" "$assets/"
rsync -rt --exclude='._*' "$root/mac/film/RideFilm.mlpackage" "$assets/"
cp "$root/mac/film/Real-ESRGAN-LICENSE.txt" "$assets/"
# Prepare optional 2x native backgrounds from this installation's own .RRI
# files. The same offline model handles 4x movie frames at run time.
if [ "$data" != "-" ]; then
    xcrun clang -arch arm64 -mmacosx-version-min=13.0 -O2 -fobjc-arc \
        "$root/src/hd/frame_model.m" "$root/mac/film/menu_art.m" \
        -framework Foundation -framework CoreML -framework CoreVideo -framework CoreGraphics \
        -framework ImageIO -framework Accelerate -o "$work/prepare-art"
    if "$work/prepare-art" "$assets/RideFilm.mlpackage" "$assets/IMAGES" "$work/illustrations"; then
        rsync -rt --ignore-existing "$work/illustrations/" "$assets/rr95data/IMAGES/"
    else
        echo '插画增强未完成，保留原始菜单图。' >&2
    fi
fi
cp "$root/mac/GODOT_LICENSE.txt" "$root/mac/GODOT_COPYRIGHT.txt" "$assets/"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.rr95.classic.fork.hd.arm64" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable RideHD" "$plist"
for field in CFBundleName CFBundleDisplayName; do
    /usr/libexec/PlistBuddy -c "Set :$field 暴力摩托高清版" "$plist"
done
# Keep both the auxiliary executable and the outer bundle valid after copying.
codesign --force --sign - "$bin/rr95"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
ditto --norsrc --noextattr --noqtn "$app" "$destination"
codesign --verify --strict --deep "$destination"
printf '已生成 %s\n' "$destination"
