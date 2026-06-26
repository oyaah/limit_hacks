#!/bin/bash
# Install window-keeper as a macOS LaunchAgent (runs every 60s, survives reboot).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL="com.window-keeper"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

[ "$(uname)" = "Darwin" ] || { echo "This installer targets macOS (launchd). On Linux, run keeper.sh from cron/systemd instead."; exit 1; }

have(){ command -v "$1" >/dev/null 2>&1; }
have claude || echo "warning: 'claude' CLI not found — it will be skipped until installed"
have codex  || echo "warning: 'codex' CLI not found — it will be skipped until installed"
have claude || have codex || { echo "error: neither claude nor codex CLI is installed; nothing to keep alive"; exit 1; }

# Build a PATH that includes the CLIs' real locations (launchd starts with a bare PATH).
EXTRA=""
have claude && EXTRA="$EXTRA:$(dirname "$(command -v claude)")"
have codex  && EXTRA="$EXTRA:$(dirname "$(command -v codex)")"
PATH_VAL="${EXTRA#:}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

chmod +x "$DIR/keeper.sh"
mkdir -p "$HOME/Library/LaunchAgents"

sed -e "s#__KEEPER__#$DIR/keeper.sh#g" \
    -e "s#__DIR__#$DIR#g" \
    -e "s#__HOME__#$HOME#g" \
    -e "s#__PATH__#$PATH_VAL#g" \
    "$DIR/com.window-keeper.plist.template" > "$PLIST"

launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"

echo "Installed $LABEL"
echo "  plist : $PLIST"
echo "  script: $DIR/keeper.sh"
echo "  log   : $DIR/keeper.log"
echo "First run fires immediately (RunAtLoad). Tail with: tail -f $DIR/keeper.log"
