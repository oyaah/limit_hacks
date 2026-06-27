#!/bin/bash

send_codex(){
  local session_id="$1" prompt_file="$2" log_path="$3" output_file="$4"
  mkdir -p "$(dirname "$log_path")" "$(dirname "$output_file")"
  codex exec resume --output-last-message "$output_file" "$session_id" - < "$prompt_file" >"$log_path" 2>&1
}
