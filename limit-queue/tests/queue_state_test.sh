#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
LQ="$DIR/../bin/lq"
ID="019f07d9-018d-7b33-8990-f91e081b2cc6"

"$LQ" capture codex "$ID" >/dev/null
LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":123}}' "$LQ" queue codex 'hello "quotes"; rm -rf nope' >/dev/null

assert_file_contains "$LQ_STATE/queue/codex.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/queue/codex.env" "$ID"
assert_file_contains "$LQ_STATE/pending/codex" "[0-9]"
assert_equals 'hello "quotes"; rm -rf nope' "$(sed '$ s/$//' "$LQ_STATE/prompts/codex.txt" | tr -d '\n')"

LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":123}}' "$LQ" queue codex replacement >/dev/null
assert_equals "replacement" "$(tr -d '\n' < "$LQ_STATE/prompts/codex.txt")"
