#!/usr/bin/env bash
set -euo pipefail

echo "=== Notch Pro: Build smoke gate ==="

echo "--- Regenerating Xcode project ---"
xcodegen generate

echo "--- Building ---"
if command -v xcpretty >/dev/null 2>&1; then
    xcodebuild -scheme NotchPro -configuration Debug build \
        CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
        | xcpretty --color 2>/dev/null
    BUILD_EXIT=${PIPESTATUS[0]}
else
    xcodebuild -scheme NotchPro -configuration Debug build \
        CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -20
    BUILD_EXIT=$?
fi
if [ $BUILD_EXIT -ne 0 ]; then
    echo "Build FAILED"
    exit 1
fi

echo "--- Running tests ---"
if command -v xcpretty >/dev/null 2>&1; then
    xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
        CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
        | xcpretty --color --report junit --output build/test-results.xml
    TEST_EXIT=${PIPESTATUS[0]}
else
    xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
        CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -30
    TEST_EXIT=$?
fi
if [ $TEST_EXIT -ne 0 ]; then
    echo "Tests FAILED"
    exit 1
fi

echo "=== Build smoke gate PASSED ==="
