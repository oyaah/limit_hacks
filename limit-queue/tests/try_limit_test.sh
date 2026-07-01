#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LQ="$ROOT/bin/lq"
# shellcheck disable=SC1091
. "$ROOT/tests/test_helpers.sh"

make_home
BIN="$TEST_TMP/bin"
mkdir -p "$BIN"

cat > "$BIN/claude" <<'FAKE'
#!/bin/bash
case "${CLAUDE_FAKE_MODE:-success}" in
  limit)
    echo "Rate limit reached. Try again later." >&2
    exit 1
    ;;
  fail)
    echo "auth failed" >&2
    exit 2
    ;;
  *)
    printf "%s\n" "$@" >> "$TEST_TMP/claude.args"
    exit 0
    ;;
esac
FAKE
chmod +x "$BIN/claude"
export PATH="$BIN:$PATH"
export TEST_TMP

"$LQ" capture claude 11111111-1111-1111-1111-111111111111 >/dev/null

CLAUDE_FAKE_MODE=success "$LQ" try claude sent now >/dev/null
assert_file_contains "$TEST_TMP/claude.args" "sent now"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=sent"
[ ! -f "$LQ_STATE/pending/claude" ] || fail "successful send should not leave pending marker"

echo 100 > "$WINDOW_KEEPER_DIR/state/claude.last"
RESET=10 SEND_BUFFER=5 CLAUDE_FAKE_MODE=limit "$LQ" try claude queue me >/dev/null
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/queue/claude.env" "RESET_AT=115"
[ -f "$LQ_STATE/pending/claude" ] || fail "limit send should mark provider pending"

rm -f "$WINDOW_KEEPER_DIR/state/claude.last"
CLAUDE_FAKE_MODE=limit "$LQ" try claude no reset >"$TEST_TMP/lq-try-no-reset.out" 2>"$TEST_TMP/lq-try-no-reset.err" && fail "limit without reset should return non-zero"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=failed"
[ ! -f "$LQ_STATE/pending/claude" ] || fail "limit without reset should clear stale pending marker"

CLAUDE_FAKE_MODE=fail "$LQ" try claude do not queue >"$TEST_TMP/lq-try-fail.out" 2>"$TEST_TMP/lq-try-fail.err" && fail "non-limit failure should return non-zero"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=failed"
[ ! -f "$LQ_STATE/pending/claude" ] || fail "non-limit failure should clear pending marker"

printf 'chat works\n/exit\n' | CLAUDE_FAKE_MODE=success "$LQ" chat claude >"$TEST_TMP/lq-chat-success.out" 2>"$TEST_TMP/lq-chat-success.err"
assert_file_contains "$TEST_TMP/claude.args" "chat works"

echo 200 > "$WINDOW_KEEPER_DIR/state/claude.last"
printf 'queue first\nshould not replace\n' | RESET=10 SEND_BUFFER=5 CLAUDE_FAKE_MODE=limit "$LQ" chat claude >"$TEST_TMP/lq-chat-limit.out" 2>"$TEST_TMP/lq-chat-limit.err"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=pending"
assert_file_contains "$LQ_STATE/prompts/claude.txt" "queue first"
if grep -q "should not replace" "$LQ_STATE/prompts/claude.txt"; then
  fail "chat should stop after queueing the first limited prompt"
fi
