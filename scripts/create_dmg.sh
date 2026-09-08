#!/usr/bin/env bash
set -e

echo "🔨 1/3: Building MacMixer release bundle..."
./scripts/build_app.sh

APP_NAME="MacMixer"
BUILD_APP="build/${APP_NAME}.app"
DIST_DIR="dist"
DMG_TEMP="${DIST_DIR}/dmg_temp"
DMG_FILE="${DIST_DIR}/${APP_NAME}.dmg"

echo "📦 2/3: Staging DMG contents..."
rm -rf "${DIST_DIR}"
mkdir -p "${DMG_TEMP}"

# Copy app into temp folder
cp -R "${BUILD_APP}" "${DMG_TEMP}/"

# Create symlink to /Applications
ln -s /Applications "${DMG_TEMP}/Applications"

echo "💿 3/3: Creating compressed disk image (.dmg)..."
hdiutil create -volname "${APP_NAME}" \
               -srcfolder "${DMG_TEMP}" \
               -ov -format UDZO \
               "${DMG_FILE}"

rm -rf "${DMG_TEMP}"

echo "✅ DMG created successfully: ${DMG_FILE}"
ls -lh "${DMG_FILE}"
