#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
HELPER="$APP_DIR/Contents/MacOS/StaminaHelper"
TEMPLATE="$APP_DIR/Contents/Resources/com.greatyingzi.stamina.helper.plist"
LABEL="com.greatyingzi.stamina.helper"
DEST="/Library/LaunchDaemons/$LABEL.plist"
LEGACY_LABEL="com.greatyingzi.decaf.helper"
LEGACY_DEST="/Library/LaunchDaemons/$LEGACY_LABEL.plist"
LEGACY_APP="/Applications/Decaf.app"

if [ ! -x "$HELPER" ]; then
  echo "STAMINA_HELPER_ERROR: helper executable missing: $HELPER" >&2
  exit 1
fi
if [ ! -f "$TEMPLATE" ]; then
  echo "STAMINA_HELPER_ERROR: helper plist template missing: $TEMPLATE" >&2
  exit 1
fi

# Remove the old Decaf helper/daemon and its journal (pre-rename install).
launchctl bootout "system/$LEGACY_LABEL" 2>/dev/null || true
rm -f "$LEGACY_DEST"
rm -rf "/Library/Application Support/Decaf"
rm -rf "$LEGACY_APP"

mkdir -p "/Library/Application Support/Stamina"
/usr/bin/sed "s|__STAMINA_HELPER_PATH__|$HELPER|g" "$TEMPLATE" > "$DEST"
/usr/sbin/chown root:wheel "$DEST"
/bin/chmod 644 "$DEST"

launchctl bootout "system/$LABEL" 2>/dev/null || true
launchctl bootstrap system "$DEST"
launchctl kickstart -k "system/$LABEL"

# An old manual keep-awake setup may have left the global sleep flag on.
# From now on Stamina's lid helper owns it while a session with lid protection is active.
/usr/bin/pmset -a disablesleep 0 || true

echo "STAMINA_HELPER_INSTALLED"
