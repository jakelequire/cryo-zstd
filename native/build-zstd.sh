#!/bin/sh
# Build Zstandard's library into the static archives this library links.
#
#   native/build-zstd.sh <zstd source> <windows|linux>
#
# The source is the unpacked `zstd-X.Y.Z.tar.gz` from
# https://github.com/facebook/zstd/releases. Run it on Linux (WSL works):
# `linux` builds with the host gcc, and `windows` cross-builds with the
# mingw-w64 gcc (`x86_64-w64-mingw32-gcc`, Debian and Ubuntu package
# `gcc-mingw-w64-x86-64`). It writes native/<windows|linux>/libzstd.a and
# copies the public headers (zstd.h, zdict.h, zstd_errors.h) to
# native/include/. The source is only read.
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <zstd source> <windows|linux>" >&2
    exit 2
fi
source_dir=$(cd "$1" && pwd)
platform=$2
case "$platform" in
    linux)
        cc=gcc
        ar=ar
        ;;
    windows)
        cc=x86_64-w64-mingw32-gcc
        ar=x86_64-w64-mingw32-ar
        ;;
    *) echo "platform must be windows or linux, not $platform" >&2; exit 2 ;;
esac

native_dir=$(cd "$(dirname "$0")" && pwd)
output_dir="$native_dir/$platform"
mkdir -p "$output_dir" "$native_dir/include"
work=$(mktemp -d)
trap 'status=$?; rm -rf "$work"; exit $status' EXIT

# The options every platform's build shares, the same ones zstd's own
# Makefile uses for its static library, plus multithreading:
#   XXH_NAMESPACE=ZSTD_    the bundled xxHash's symbols are prefixed, so they
#                          cannot collide with another copy in the program
#   DEBUGLEVEL=0           no assertions or debug traces
#   ZSTD_LEGACY_SUPPORT=0  frames of the pre-1.0 formats are not decoded
#   ZSTD_MULTITHREAD       `nbWorkers` compresses on worker threads
set -- -O3 -DNDEBUG \
    -DXXH_NAMESPACE=ZSTD_ \
    -DDEBUGLEVEL=0 \
    -DZSTD_LEGACY_SUPPORT=0 \
    -DZSTD_MULTITHREAD

if [ "$platform" = linux ]; then
    set -- "$@" -fPIC -pthread
fi

lib="$source_dir/lib"
for file in "$lib"/common/*.c "$lib"/compress/*.c "$lib"/decompress/*.c \
            "$lib"/dictBuilder/*.c "$lib"/decompress/*.S; do
    directory=$(basename "$(dirname "$file")")
    name=$(basename "$file")
    "$cc" "$@" -I"$lib" -I"$lib/common" -c "$file" -o "$work/$directory-${name%.*}.o"
done

rm -f "$output_dir/libzstd.a"
"$ar" rcs "$output_dir/libzstd.a" "$work"/*.o
cp "$lib/zstd.h" "$lib/zdict.h" "$lib/zstd_errors.h" "$native_dir/include/"
echo "wrote $output_dir/libzstd.a"
