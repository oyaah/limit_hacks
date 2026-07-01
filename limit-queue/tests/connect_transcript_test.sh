#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LQ="$ROOT/bin/lq"
# shellcheck disable=SC1091
. "$ROOT/tests/test_helpers.sh"

wait_for_file_contains(){
  local file="$1" pattern="$2"
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    [ -f "$file" ] && grep -q -- "$pattern" "$file" && return 0
    sleep 0.3
  done
  fail "expected $file to contain $pattern"
}

make_home
CLAUDE_ID=22222222-2222-2222-2222-222222222222
CLAUDE_FILE="$HOME/.claude/projects/proj/$CLAUDE_ID.jsonl"
mkdir -p "$(dirname "$CLAUDE_FILE")"
echo 100 > "$WINDOW_KEEPER_DIR/state/claude.last"
printf '{"type":"assistant","message":{"content":"Usage limit reached"}}\n' > "$CLAUDE_FILE"

RESET=10 SEND_BUFFER=5 "$LQ" connect claude "$CLAUDE_ID" >"$TEST_TMP/connect-claude.out" 2>"$TEST_TMP/connect-claude.err" &
pid=$!
sleep 0.3
printf '{"type":"last-prompt","lastPrompt":"queued from claude tui"}\n' >> "$CLAUDE_FILE"
wait "$pid"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/queue/claude.env" "RESET_AT=115"
assert_file_contains "$LQ_STATE/prompts/claude.txt" "queued from claude tui"

make_home
CODEX_ID=33333333-3333-3333-3333-333333333333
CODEX_FILE="$HOME/.codex/sessions/2026/06/30/session.jsonl"
mkdir -p "$(dirname "$CODEX_FILE")"
printf '{"timestamp":"2026-06-30T00:00:00Z","type":"session_meta","payload":{"id":"%s","cwd":"%s"}}\n' "$CODEX_ID" "$PWD" > "$CODEX_FILE"

LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":200}}' SEND_BUFFER=5 "$LQ" connect codex "$CODEX_ID" >"$TEST_TMP/connect-codex.out" 2>"$TEST_TMP/connect-codex.err" &
pid=$!
sleep 0.3
printf '{"type":"event_msg","payload":{"type":"user_message","message":"queued from codex tui"}}\n' >> "$CODEX_FILE"
sleep 0.3
printf '{"type":"event_msg","payload":{"type":"agent_message","message":"rate limit reached"}}\n' >> "$CODEX_FILE"
wait "$pid"
assert_file_contains "$LQ_STATE/queue/codex.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/queue/codex.env" "RESET_AT=205"
assert_file_contains "$LQ_STATE/prompts/codex.txt" "queued from codex tui"

make_home
RECOVER_ID=55555555-5555-5555-5555-555555555555
RECOVER_FILE="$HOME/.codex/sessions/2026/06/30/recover.jsonl"
mkdir -p "$(dirname "$RECOVER_FILE")"
printf '{"timestamp":"2026-06-30T00:00:00Z","type":"session_meta","payload":{"id":"%s","cwd":"%s"}}\n' "$RECOVER_ID" "$PWD" > "$RECOVER_FILE"
printf '{"type":"event_msg","payload":{"type":"agent_message","message":"rate limit reached"}}\n' >> "$RECOVER_FILE"
printf '{"type":"event_msg","payload":{"type":"user_message","message":"recover latest prompt"}}\n' >> "$RECOVER_FILE"
LIMIT_QUEUE_CODEX_RESET_JSON='{"primary":{"resetsAt":300}}' SEND_BUFFER=5 "$LQ" recover codex "$RECOVER_ID" >/dev/null
assert_file_contains "$LQ_STATE/queue/codex.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/queue/codex.env" "RESET_AT=305"
assert_file_contains "$LQ_STATE/prompts/codex.txt" "recover latest prompt"
