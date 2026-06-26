#!/bin/bash
# Remove the window-keeper LaunchAgent. Leaves state/ and logs in place.
set -euo pipefail
LABEL="com.window-keeper"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
launchctl unload "$PLIST" 2>/dev/null || true
rm -f "$PLIST"
echo "Removed $LABEL. (state/ and logs kept; delete the repo dir to fully clean up.)"
