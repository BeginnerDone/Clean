#!/bin/zsh
set -eu
cd "${0:A:h}"
dest="${1:-$PWD/build/空间透镜 3.1.app}"
cache="${LENS_CACHE:-$PWD/build/cache}"
mkdir -p build "$cache" "$dest/Contents/MacOS" "$dest/Contents/Resources"
clang -fblocks -O2 -mmacosx-version-min=14.0 -c src/Walker.c -o build/Walker.o
swiftc -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path "$cache" -import-objc-header src/Walker.h -Osize -whole-module-optimization src/*.swift build/Walker.o -o "$dest/Contents/MacOS/DiskLens"
strip -x "$dest/Contents/MacOS/DiskLens"
cp Info.plist "$dest/Contents/Info.plist"
cp Badge.png "$dest/Contents/Resources/Badge.png"
cp Lens.icns "$dest/Contents/Resources/Lens.icns"
codesign --force --sign - --identifier local.panorama.DiskLens "$dest"
codesign --verify --deep --strict "$dest"
