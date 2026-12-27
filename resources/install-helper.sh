#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
HELPER="$APP_DIR/Contents/MacOS/DecafHelper"
TEMPLATE="$APP_DIR/Contents/Resources/com.greatyingzi.decaf.helper.plist"
LABEL="com.greatyingzi.decaf.helper"
DEST="/Library/LaunchDaemons/$LABEL.plist"

if [ ! -x "$HELPER" ]; then
  echo "DECAF_HELPER_ERROR: helper executable missing: $HELPER" >&2
  exit 1
fi
if [ ! -f "$TEMPLATE" ]; then
  echo "DECAF_HELPER_ERROR: helper plist template missing: $TEMPLATE" >&2
  exit 1
fi

mkdir -p "/Library/Application Support/Decaf"
/usr/bin/sed "s|__DECAF_HELPER_PATH__|$HELPER|g" "$TEMPLATE" > "$DEST"
/usr/sbin/chown root:wheel "$DEST"
/bin/chmod 644 "$DEST"

launchctl bootout "system/$LABEL" 2>/dev/null || true
launchctl bootstrap system "$DEST"
launchctl kickstart -k "system/$LABEL"

# An old manual keep-awake setup may have left the global sleep flag on.
# From now on Decaf's lid helper owns it while a session with lid protection is active.
/usr/bin/pmset -a disablesleep 0 || true

echo "DECAF_HELPER_INSTALLED"
