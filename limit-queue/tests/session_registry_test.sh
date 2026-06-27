#!/bin/bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/test_helpers.sh"

make_home
LQ="$DIR/../bin/lq"

"$LQ" capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30 >/dev/null
"$LQ" sessions > "$TEST_TMP/sessions.out"

assert_file_contains "$TEST_TMP/sessions.out" "claude"
assert_file_contains "$TEST_TMP/sessions.out" "f6bb3fe4-6789-42b4-8862-a8200e927b30"
