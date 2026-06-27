#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
LQ="$DIR/../bin/lq"
ID="019f07d9-018d-7b33-8990-f91e081b2cc6"

mkdir -p "$HOME/.codex/sessions/2026/06/27"
printf '{"type":"session_meta","payload":{"id":"%s","cwd":"%s"}}\n' "$ID" "$PWD" > "$HOME/.codex/sessions/2026/06/27/session.jsonl"

"$LQ" capture codex --cwd >/dev/null
assert_file_contains "$LQ_STATE/sessions/codex.env" "$ID"
