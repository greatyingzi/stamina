#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.2.17}"
APP_NAME="Stamina"
DIST="dist"
APP="$DIST/$APP_NAME.app"

swift build -c release

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp .build/release/Stamina "$APP/Contents/MacOS/Stamina"
cp .build/release/StaminaHelper "$APP/Contents/MacOS/StaminaHelper"
cp resources/com.greatyingzi.stamina.helper.plist "$APP/Contents/Resources/"
cp resources/install-helper.sh "$APP/Contents/Resources/install-helper.sh"
strip -x "$APP/Contents/MacOS/Stamina" "$APP/Contents/MacOS/StaminaHelper" 2>/dev/null || true
chmod +x "$APP/Contents/MacOS/Stamina" "$APP/Contents/MacOS/StaminaHelper" "$APP/Contents/Resources/install-helper.sh"

if [ -f assets/AppIcon.icns ]; then
  cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>Stamina</string>
	<key>CFBundleExecutable</key>
	<string>Stamina</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>com.greatyingzi.stamina</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Stamina</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$VERSION</string>
	<key>CFBundleVersion</key>
	<string>$VERSION</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.utilities</string>
	<key>NSHumanReadableCopyright</key>
	<string>© 2026 greatyingzi. MIT License.</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLName</key>
			<string>Stamina</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>stamina</string>
			</array>
		</dict>
	</array>
</dict>
</plist>
EOF

printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --sign - "$APP/Contents/MacOS/StaminaHelper" >/dev/null
codesign --force --sign - "$APP/Contents/MacOS/Stamina" >/dev/null
codesign --force --sign - "$APP" >/dev/null
codesign --verify --deep --strict --verbose=2 "$APP" 2>&1 | tail -2

echo "Built $APP ($VERSION)"
