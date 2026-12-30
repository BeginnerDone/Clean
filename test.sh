#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
clang -fblocks -O2 -mmacosx-version-min=14.0 -c src/Walker.c -o build/testwalker.o
swiftc -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path "${LENS_CACHE:-$PWD/build/cache}" -import-objc-header src/Walker.h src/Analysis.swift src/Clean.swift CleanTests.swift build/testwalker.o -o build/tests
build/tests
