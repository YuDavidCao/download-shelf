#!/bin/sh
# Builds build/DownloadShelf.app. Run: ./build.sh && open build/DownloadShelf.app
set -e
cd "$(dirname "$0")"

swift build -c release
.build/release/DownloadShelf --self-test
APP=build/DownloadShelf.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/DownloadShelf "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"

# A real identity keeps the Downloads-folder grant across rebuilds; ad-hoc (-) re-prompts each build.
ID=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
codesign --force --sign "${ID:--}" "$APP"
echo "Built $APP (signed: ${ID:-ad-hoc})"
