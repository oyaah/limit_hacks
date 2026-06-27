#!/bin/bash

list_sessions(){
  local f
  for f in "$LQ_SESSIONS"/*.env; do
    [ -f "$f" ] || continue
    # shellcheck disable=SC1090
    . "$f"
    printf "%s\t%s\t%s\t%s\n" "$PROVIDER" "$SESSION_ID" "$SOURCE" "$CWD"
  done
}

default_session_id(){
  local provider="$1"
  load_session "$provider" || return 1
  printf "%s\n" "$SESSION_ID"
}
