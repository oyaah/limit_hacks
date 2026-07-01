#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
LQ="$DIR/../bin/lq"
ID="f6bb3fe4-6789-42b4-8862-a8200e927b30"

mkdir -p "$HOME/.claude/projects/proj"
printf '{"type":"attachment","sessionId":"%s","cwd":"/tmp/real-claude-cwd"}\n' "$ID" > "$HOME/.claude/projects/proj/$ID.jsonl"

"$LQ" capture claude --latest >/dev/null
assert_file_contains "$LQ_STATE/sessions/claude.env" "$ID"
assert_file_contains "$LQ_STATE/sessions/claude.env" "/tmp/real-claude-cwd"

"$LQ" capture claude "$ID" >/dev/null
assert_file_contains "$LQ_STATE/sessions/claude.env" "/tmp/real-claude-cwd"
