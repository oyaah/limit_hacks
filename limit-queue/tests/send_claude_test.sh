#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
BIN="$TEST_TMP/bin"
mkdir -p "$BIN"
cat > "$BIN/claude" <<'FAKE'
#!/bin/bash
printf '%s\n' "$@" > "$TEST_TMP/claude.args"
pwd > "$TEST_TMP/claude.cwd"
FAKE
chmod +x "$BIN/claude"
export PATH="$BIN:$PATH"
export TEST_TMP

LQ="$DIR/../bin/lq"
ID="f6bb3fe4-6789-42b4-8862-a8200e927b30"
mkdir -p "$HOME/.claude/projects/proj" "$TEST_TMP/resume-cwd"
RESUME_CWD="$(cd "$TEST_TMP/resume-cwd" && pwd -P)"
printf '{"type":"attachment","sessionId":"%s","cwd":"%s"}\n' "$ID" "$RESUME_CWD" > "$HOME/.claude/projects/proj/$ID.jsonl"
"$LQ" capture claude "$ID" >/dev/null
echo 1 > "$WINDOW_KEEPER_DIR/state/claude.last"
RESET=0 SEND_BUFFER=0 "$LQ" queue claude "queued message" >/dev/null
RESET=0 SEND_BUFFER=0 "$LQ" watch

assert_file_contains "$TEST_TMP/claude.args" "--resume"
assert_file_contains "$TEST_TMP/claude.args" "$ID"
assert_file_contains "$TEST_TMP/claude.args" "queued message"
assert_file_contains "$TEST_TMP/claude.cwd" "$RESUME_CWD"
assert_file_contains "$LQ_STATE/queue/claude.env" "STATUS=sent"
