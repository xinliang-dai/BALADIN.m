#!/bin/sh
# Build only serial KaFFPa for this checkout on macOS or Linux.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Pin the version used for the MATLAB examples. No system-wide installation.
git clone --quiet --depth 1 --branch v3.33 https://github.com/KaHIP/KaHIP.git "$work/src"
test "$(git -C "$work/src" rev-parse HEAD)" = b3f52bdff2c40fa496db6f388fb76c7cbd1b6ec6
cmake -S "$work/src" -B "$work/build" -DCMAKE_BUILD_TYPE=Release \
    -DNOMPI=ON -DPARHIP=OFF -DCMAKE_DISABLE_FIND_PACKAGE_OpenMP=ON \
    -DNONATIVEOPTIMIZATIONS=ON
cmake --build "$work/build" --target kaffpa --parallel 4
"$work/build/kaffpa" --version
cp "$work/build/kaffpa" "$here/kaffpa"
