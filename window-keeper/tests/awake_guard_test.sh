#!/bin/bash
set -euo pipefail

fail(){ echo "FAIL: $*" >&2; exit 1; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/wk-awake-test.XXXXXX")
WK="$TMP/window-keeper"
LQ="$TMP/limit-queue"
BIN="$TMP/bin"

mkdir -p "$WK/state" "$LQ/state/pending" "$BIN"
cp "$ROOT/keeper.sh" "$WK/keeper.sh"
now=$(date +%s)
echo "$now" > "$WK/state/claude.last"

cat > "$BIN/claude" <<'FAKE'
#!/bin/bash
exit 0
FAKE
cat > "$BIN/codex" <<'FAKE'
#!/bin/bash
exit 0
FAKE
cat > "$BIN/caffeinate" <<'FAKE'
#!/bin/bash
echo "$@" >> "$TMP/caffeinate.args"
sleep 20
FAKE
chmod +x "$BIN/claude" "$BIN/codex" "$BIN/caffeinate"

export PATH="$BIN:$PATH"
export LIMIT_QUEUE_DIR="$LQ"
export RESET=300
export KEEP_AWAKE=1
export AWAKE_BUFFER=10
export TMP

bash "$WK/keeper.sh"
bash "$WK/keeper.sh"

for _ in 1 2 3 4 5; do
  [ -f "$TMP/caffeinate.args" ] && break
  sleep 0.2
done

[ -f "$TMP/caffeinate.args" ] || fail "caffeinate was not started"
[ "$(wc -l < "$TMP/caffeinate.args" | tr -d ' ')" = 1 ] || fail "duplicate caffeinate guard started"
grep -q -- "-im" "$TMP/caffeinate.args" || fail "caffeinate did not get idle-sleep flags"
grep -q -- "-t" "$TMP/caffeinate.args" || fail "caffeinate did not get timeout"

pid=$(cat "$WK/state/caffeinate.pid")
kill "$pid" 2>/dev/null || true
