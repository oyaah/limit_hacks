#!/bin/bash
set -euo pipefail

fail(){ echo "FAIL: $*" >&2; exit 1; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/wk-test.XXXXXX")
WK="$TMP/window-keeper"
LQ="$TMP/limit-queue"
BIN="$TMP/bin"

mkdir -p "$WK" "$LQ/state/pending" "$BIN"
cp "$ROOT/keeper.sh" "$WK/keeper.sh"

cat > "$BIN/claude" <<'FAKE'
#!/bin/bash
echo claude >> "$TMP/calls"
FAKE
cat > "$BIN/codex" <<'FAKE'
#!/bin/bash
echo codex >> "$TMP/calls"
FAKE
chmod +x "$BIN/claude" "$BIN/codex"

touch "$LQ/state/pending/claude"
export PATH="$BIN:$PATH"
export LIMIT_QUEUE_DIR="$LQ"
export RESET=0
export MESSAGE=hi
export TMP

bash "$WK/keeper.sh"

if [ -f "$TMP/calls" ] && grep -q claude "$TMP/calls"; then
  fail "claude should be skipped while queue is pending"
fi
grep -q "skipping 'hi'" "$WK/keeper.log" || fail "skip was not logged"
