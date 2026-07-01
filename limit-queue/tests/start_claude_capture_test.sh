#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LQ="$ROOT/bin/lq"
# shellcheck disable=SC1091
. "$ROOT/tests/test_helpers.sh"

make_home
BIN="$TEST_TMP/bin"
ID=66666666-6666-6666-6666-666666666666
mkdir -p "$BIN"

cat > "$BIN/claude" <<FAKE
#!/bin/bash
mkdir -p "\$HOME/.claude/projects/proj"
printf '{"type":"mode","sessionId":"$ID"}\\n' > "\$HOME/.claude/projects/proj/$ID.jsonl"
echo "Resume this session with:"
echo "claude --resume $ID"
FAKE
chmod +x "$BIN/claude"
export PATH="$BIN:$PATH"

"$LQ" start claude >/dev/null 2>/dev/null

for _ in 1 2 3 4 5; do
  [ -f "$LQ_STATE/sessions/claude.env" ] && break
  sleep 0.3
done

assert_file_contains "$LQ_STATE/sessions/claude.env" "$ID"
