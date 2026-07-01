#!/bin/bash

send_claude(){
  local session_id="$1" prompt_file="$2" log_path="$3" prompt cwd="${CWD:-$PWD}"
  prompt=$(cat "$prompt_file")
  mkdir -p "$(dirname "$log_path")"
  ( cd "$cwd" && claude -p --resume "$session_id" "$prompt" ) >"$log_path" 2>&1
}
