#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
BIN="$TEST_TMP/bin"
mkdir -p "$BIN"
cat > "$BIN/codex" <<'FAKE'
#!/bin/bash
printf '%s\n' "$@" > "$TEST_TMP/codex.args"
cat > "$TEST_TMP/codex.stdin"
FAKE
chmod +x "$BIN/codex"
export PATH="$BIN:$PATH"
export TEST_TMP

LQ="$DIR/../bin/lq"
ID="019f07d9-018d-7b33-8990-f91e081b2cc6"
"$LQ" capture codex "$ID" >/dev/null
LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":1}}' RESET=0 SEND_BUFFER=0 "$LQ" queue codex "queued message" >/dev/null
LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":1}}' RESET=0 SEND_BUFFER=0 "$LQ" watch

assert_file_contains "$TEST_TMP/codex.args" "exec"
assert_file_contains "$TEST_TMP/codex.args" "resume"
assert_file_contains "$TEST_TMP/codex.args" "$ID"
assert_equals "queued message" "$(tr -d '\n' < "$TEST_TMP/codex.stdin")"
assert_file_contains "$LQ_STATE/queue/codex.env" "STATUS=sent"
