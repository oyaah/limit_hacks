#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
. "$ROOT/tests/test_helpers.sh"

make_home
BIN="$TEST_TMP/bin"
mkdir -p "$BIN"
ln -s "$ROOT/bin/lq" "$BIN/lq"

"$BIN/lq" capture claude 44444444-4444-4444-4444-444444444444 >/dev/null
assert_file_contains "$LQ_STATE/sessions/claude.env" "44444444-4444-4444-4444-444444444444"
