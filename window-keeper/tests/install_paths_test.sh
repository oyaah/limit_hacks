#!/bin/bash
set -euo pipefail

fail(){ echo "FAIL: $*" >&2; exit 1; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/wk-install-test.XXXXXX")
BIN="$TMP/bin"
mkdir -p "$BIN" "$TMP/home"

cat > "$BIN/claude" <<'FAKE'
#!/bin/bash
exit 0
FAKE
cat > "$BIN/launchctl" <<'FAKE'
#!/bin/bash
exit 0
FAKE
chmod +x "$BIN/claude" "$BIN/launchctl"

PATH="$BIN:$PATH" HOME="$TMP/home" "$ROOT/install.sh" >/dev/null
PLIST="$TMP/home/Library/LaunchAgents/com.window-keeper.plist"

[ -f "$PLIST" ] || fail "plist not generated"
grep -q "$ROOT/keeper.sh" "$PLIST" || fail "plist did not point to moved keeper"
