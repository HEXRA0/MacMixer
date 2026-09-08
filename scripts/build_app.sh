#!/usr/bin/env bash
set -e

echo "🔨 Building MacMixer (Release)..."
mkdir -p .build/ModuleCache

swift build -c release -Xswiftc -module-cache-path -Xswiftc .build/ModuleCache

APP_NAME="MacMixer"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "📦 Creating macOS App Bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"

# Copy binary
cp ".build/release/${APP_NAME}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Copy Info.plist
cp "Resources/Info.plist" "${CONTENTS_DIR}/Info.plist"

# Ad-hoc code signing for local macOS execution
echo "🔏 Code signing app bundle..."
codesign --force --deep -s - "${APP_BUNDLE}"

echo "✅ Build complete! App created at: ${APP_BUNDLE}"
echo "👉 To run: open ${APP_BUNDLE}"
