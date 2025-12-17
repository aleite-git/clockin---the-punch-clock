#!/bin/bash
# Fix code signing issues caused by resource fork/extended attributes
# Run this script before building if you encounter code signing failures

echo "Clearing extended attributes from Flutter cache..."
xattr -cr /opt/homebrew/share/flutter/bin/cache/artifacts 2>/dev/null || true

echo "Clearing extended attributes from project build folder..."
xattr -cr "$(dirname "$0")/../build" 2>/dev/null || true

echo "Clearing extended attributes from project macos folder..."
xattr -cr "$(dirname "$0")/../macos" 2>/dev/null || true

echo "Clearing Xcode DerivedData for this project..."
rm -rf ~/Library/Developer/Xcode/DerivedData/Runner-* 2>/dev/null || true

echo "Done! Now run: flutter run -d macos"
