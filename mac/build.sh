#!/bin/sh
# Run from an unpacked source tree on Apple Silicon. Leave any existing app intact.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd -P)
if [ "${1:-}" = "--hd" ]; then
  shift
  if [ "${1:-}" = "-" ]; then shift; fi
  exec sh "$root/mac/package-hd.sh" "$@"
fi
if [ "$#" -ne 2 ]; then
  echo '用法  sh mac/build.sh 游戏数据目录或- 新应用路径.app，或 sh mac/build.sh --hd 新应用路径.app [arm64|x86_64]' >&2
  exit 2
fi
test ! -e "$2" || { echo "输出路径已存在，请换一个应用名称。" >&2; exit 1; }
tmp=${RR95_BUILD_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/rr95.XXXXXXXX")}
mkdir -p "$tmp"
work=$(cd "$tmp" && pwd -P)
jobs=${RR95_JOBS:-6}
echo "编译目录 $work"
fetch_source() {
  archive="$work/$1.tar.gz"
  if [ ! -f "$archive" ]; then
    curl -fsSL --retry 3 --proto '=https' --proto-redir '=https' -o "$archive.part" "$2"
    mv "$archive.part" "$archive"
  fi
  printf '%s  %s\n' "$3" "$archive" | shasum -a 256 -c -
  if [ ! -f "$work/$1/CMakeLists.txt" ]; then
    mkdir -p "$work/$1"
    tar -xzf "$archive" --strip-components=1 -C "$work/$1"
  fi
}
fetch_source SDL3 https://github.com/libsdl-org/SDL/releases/download/release-3.4.18/SDL3-3.4.18.tar.gz 9c75cf16330322c217dedd2e0609f1124f1b54b8633e763467b4684d0f4334a3
fetch_source xz https://codeload.github.com/tukaani-project/xz/tar.gz/refs/tags/v5.6.4 f6820629a1f7304b4c7364b5f5dae04fa8b799e41224e96cae1a8d94cf7d0b55
cmake -S "$work/SDL3" -B "$work/sdl-build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 \
  -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF \
  -DSDL_INSTALL=OFF -DSDL_DISABLE_INSTALL=ON
cmake --build "$work/sdl-build" --parallel "$jobs" --target SDL3-static
cmake -S "$root" -B "$work/game" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 \
  -DSDL3_DIR="$work/sdl-build" -DLIBLZMA_INCLUDE_DIR="$work/xz/src/liblzma/api" \
  -DLIBLZMA_LIBRARY="$(xcrun --show-sdk-path)/usr/lib/liblzma.tbd" \
  -DPython3_EXECUTABLE="$(command -v python3)" -DRR95_FLUIDSYNTH=OFF -DBUILD_TESTING=OFF
cmake --build "$work/game" --target rr95 --parallel "$jobs"
sh "$root/mac/package.sh" "$work/game/bin/rr95" "$1" "$2"
