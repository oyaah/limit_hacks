#!/bin/bash
set -euo pipefail
LABEL="com.limit-hacks.queue"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LQ_LINK="$HOME/.local/bin/lq"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
launchctl unload "$PLIST" 2>/dev/null || true
rm -f "$PLIST"
if [ "$(readlink "$LQ_LINK" 2>/dev/null || true)" = "$DIR/bin/lq" ]; then
  rm -f "$LQ_LINK"
fi
echo "Removed $LABEL. (state/ and logs kept.)"
