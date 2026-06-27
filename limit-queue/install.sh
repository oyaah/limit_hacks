#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL="com.limit-hacks.queue"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
USER_BIN="$HOME/.local/bin"
LQ_LINK="$USER_BIN/lq"

[ "$(uname)" = "Darwin" ] || { echo "This installer targets macOS launchd."; exit 1; }

have(){ command -v "$1" >/dev/null 2>&1; }
have claude || echo "warning: claude not found; Claude sends will fail until installed"
have codex || echo "warning: codex not found; Codex sends will fail until installed"

EXTRA=""
have claude && EXTRA="$EXTRA:$(dirname "$(command -v claude)")"
have codex && EXTRA="$EXTRA:$(dirname "$(command -v codex)")"
PATH_VAL="${EXTRA#:}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

chmod +x "$DIR/bin/lq" "$DIR/watch.sh"
mkdir -p "$HOME/Library/LaunchAgents"
mkdir -p "$USER_BIN"
ln -sf "$DIR/bin/lq" "$LQ_LINK"

sed -e "s#__WATCH__#$DIR/watch.sh#g" \
    -e "s#__DIR__#$DIR#g" \
    -e "s#__PATH__#$PATH_VAL#g" \
    "$DIR/com.limit-hacks.queue.plist.template" > "$PLIST"

launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"

echo "Installed $LABEL"
echo "  plist : $PLIST"
echo "  script: $DIR/watch.sh"
echo "  cli   : $DIR/bin/lq"
echo "  link  : $LQ_LINK"
echo "Add ~/.local/bin to PATH if 'lq' is not found in new shells."
