#!/bin/bash
# Build and run the macOS app without code signing issues
# Use this script instead of `flutter run -d macos` if you encounter code signing errors

set -e

PROJECT_DIR="$(dirname "$0")/.."
cd "$PROJECT_DIR"

echo "Getting dependencies..."
flutter pub get

echo "Building macOS app (without code signing)..."
cd macos
xcodebuild -workspace Runner.xcworkspace \
    -scheme Runner \
    -configuration Debug \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    -derivedDataPath ../build/derived \
    -quiet

echo "Launching app..."
open ../build/derived/Build/Products/Debug/clockin.app

echo "Done! App launched."
