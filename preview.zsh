#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
clang -fblocks -O2 -mmacosx-version-min=14.0 -c src/Walker.c -o build/InspectWalker.o
# Offscreen NSView capture does not include GPU surfaces. Exercise the Canvas fallback.
sed 's/static let shared:OpticRenderer?=OpticRenderer()/static let shared:OpticRenderer?=nil/' src/OpticGPU.swift > build/Offscreen.swift
swiftc -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path "${LENS_CACHE:-$PWD/build/cache}" -import-objc-header src/Walker.h src/{Model,Analysis,Clean,CleanUI,UI,Results,Motion,Navigation}.swift build/Offscreen.swift Sample.swift Preview.swift build/InspectWalker.o -o build/preview
