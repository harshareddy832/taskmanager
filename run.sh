#!/bin/bash
set -e

swift build

BINARY=".build/arm64-apple-macosx/debug/TaskManager"
APP="TaskManager.app"

mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BINARY" "$APP/Contents/MacOS/TaskManager"
cp "Info.plist" "$APP/Contents/"

open "$APP"
