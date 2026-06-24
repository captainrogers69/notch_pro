#!/usr/bin/env bash
set -euo pipefail

echo "=== Notch Pro: Build smoke gate ==="

echo "--- Regenerating Xcode project ---"
xcodegen generate

echo "--- Building ---"
xcodebuild -scheme NotchPro -configuration Debug build \
    CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
    | xcpretty --color || xcodebuild -scheme NotchPro -configuration Debug build \
    CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -20

echo "--- Running tests ---"
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
    CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
    | xcpretty --color --report junit --output build/test-results.xml \
    || xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
    CODE_SIGNING_REQUIRED=NO 2>&1 | tail -30

echo "=== Build smoke gate PASSED ==="
