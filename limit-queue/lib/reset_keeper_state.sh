#!/bin/bash

reset_from_keeper_state(){
  local provider="$1" f last
  f="$(keeper_state_file "$provider")"
  [ -f "$f" ] || return 1
  last=$(cat "$f" 2>/dev/null || true)
  case "$last" in
    ''|*[!0-9]*) return 1 ;;
  esac
  echo $(( last + RESET + SEND_BUFFER ))
}
