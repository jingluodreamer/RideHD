#!/bin/sh
# Package a local installation without any Windows launchers.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
exe=$1
data=$2
app=$3
if [ -e "$app" ]; then echo "目标已存在，请选择新的应用路径。" >&2; exit 1; fi
if [ "$data" != "-" ]; then
    for f in DATA/GLOBAL.RSC IMAGES/MAIN.RRI TEXT/ENU.DLL AUDIO/EFFECTS VIDEO; do
        [ -e "$data/$f" ] || { echo "缺少 $f" >&2; exit 1; }
    done
fi
r="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$r"
cp "$exe" "$app/Contents/MacOS/rr95"
cp "$root/mac/Info.plist" "$app/Contents/"
cp "$root/mac/Ride.icns" "$r/"
rsync -rt --exclude='._*' --exclude='windows-fonts.bin' "$root/assets/rr95data" "$r/"
cp "$root/LICENSE" "$r/LICENSE.txt"
cp "$root/src/game/jpeg/README" "$r/JPEG-README.txt"
cp "$root/third_party/dr_mp3/LICENSE.txt" "$r/dr_mp3-LICENSE.txt"
cp "$root/third_party/dr_mp3/NOTICE.txt" "$r/dr_mp3-NOTICE.txt"
cp "$root/mac/SDL-LICENSE.txt" "$r/"
if [ "$data" != "-" ]; then
    for dir in AUDIO DATA IMAGES TEXT VIDEO; do
        rsync -rt --exclude='._*' "$data/$dir" "$r/"
    done
fi
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
