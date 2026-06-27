#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
LQ="$DIR/../bin/lq"
ID="019f07d9-018d-7b33-8990-f91e081b2cc6"

"$LQ" capture codex "$ID" >/dev/null
LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":123}}' SEND_BUFFER=7 "$LQ" queue codex hello >/dev/null
assert_file_contains "$LQ_STATE/queue/codex.env" "RESET_AT=130"

echo 100 > "$WINDOW_KEEPER_DIR/state/claude.last"
"$LQ" capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30 >/dev/null
RESET=10 SEND_BUFFER=5 "$LQ" queue claude hello >/dev/null
assert_file_contains "$LQ_STATE/queue/claude.env" "RESET_AT=115"
