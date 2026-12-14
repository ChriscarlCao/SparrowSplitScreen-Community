#!/bin/zsh
# Build the app and run the logic tests.
#
# Xcode 27.3's `xcodebuild test` fails to load an unhosted .xctest bundle in
# this environment ("cannot find its executable") even though the bundle is
# valid, so the bundle is invoked directly with `xcrun xctest` instead.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate
xcodebuild -project Sparrow.xcodeproj -scheme Sparrow -configuration Debug \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build-for-testing

xcrun xctest build/Build/Products/Debug/SparrowTests.xctest