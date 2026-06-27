#!/bin/bash

fail(){ echo "FAIL: $*" >&2; exit 1; }

assert_file_contains(){
  local file="$1" pattern="$2"
  grep -q -- "$pattern" "$file" || fail "expected $file to contain $pattern"
}

assert_equals(){
  local want="$1" got="$2"
  [ "$want" = "$got" ] || fail "expected [$want], got [$got]"
}

make_home(){
  TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/lq-test.XXXXXX")
  export HOME="$TEST_TMP/home"
  export LQ_STATE="$TEST_TMP/state"
  export WINDOW_KEEPER_DIR="$TEST_TMP/window-keeper"
  mkdir -p "$HOME" "$LQ_STATE" "$WINDOW_KEEPER_DIR/state"
}
