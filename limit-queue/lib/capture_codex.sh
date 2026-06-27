#!/bin/bash

json_field(){
  local key="$1"
  sed -n "s/.*\"$key\":\"\\([^\"]*\\)\".*/\\1/p"
}

codex_meta_for_file(){
  local file="$1"
  head -n 1 "$file" 2>/dev/null
}

capture_codex_file_for_cwd(){
  local want_cwd="$1" marker="${2:-}" file meta id cwd
  if [ -n "$marker" ]; then
    find "$HOME/.codex/sessions" -type f -name '*.jsonl' -newer "$marker" -exec ls -t {} + 2>/dev/null
  else
    find "$HOME/.codex/sessions" -type f -name '*.jsonl' -exec ls -t {} + 2>/dev/null
  fi | while IFS= read -r file; do
    meta=$(codex_meta_for_file "$file")
    echo "$meta" | grep -q '"session_meta"' || continue
    id=$(printf "%s" "$meta" | json_field id)
    cwd=$(printf "%s" "$meta" | json_field cwd)
    [ "$cwd" = "$want_cwd" ] || continue
    [ -n "$id" ] || continue
    printf "%s\n" "$id"
    break
  done
}

capture_codex_manual(){
  local id="$1"
  is_uuid "$id" || die "invalid Codex session id: $id"
  write_session codex "$id" manual "$PWD" ""
  echo "captured codex $id"
}

capture_codex_cwd(){
  local cwd="${1:-$PWD}" id
  id=$(capture_codex_file_for_cwd "$cwd" | head -n 1)
  [ -n "$id" ] || die "no Codex session found for cwd: $cwd"
  is_uuid "$id" || die "Codex session metadata did not contain a UUID"
  write_session codex "$id" cwd-scan "$cwd" ""
  echo "captured codex $id"
}

capture_codex_latest(){
  local file meta id cwd
  file=$(find "$HOME/.codex/sessions" -type f -name '*.jsonl' -exec ls -t {} + 2>/dev/null | head -n 1)
  [ -n "$file" ] || die "no Codex session files found"
  meta=$(codex_meta_for_file "$file")
  id=$(printf "%s" "$meta" | json_field id)
  cwd=$(printf "%s" "$meta" | json_field cwd)
  is_uuid "$id" || die "latest Codex session metadata did not contain a UUID"
  write_session codex "$id" latest "${cwd:-$PWD}" ""
  echo "captured codex $id"
}

capture_codex_after_start(){
  local cwd="$1" marker="$2" deadline id
  deadline=$(( $(date +%s) + 60 ))
  while [ "$(date +%s)" -lt "$deadline" ]; do
    id=$(capture_codex_file_for_cwd "$cwd" "$marker" | head -n 1)
    if [ -n "$id" ]; then
      write_session codex "$id" cwd-scan "$cwd" ""
      rm -f "$marker"
      exit 0
    fi
    sleep 2
  done
  rm -f "$marker"
  exit 1
}

start_codex(){
  local cwd="$PWD" marker
  marker=$(mktemp "${TMPDIR:-/tmp}/lq-codex-start.XXXXXX") || die "could not create capture marker"
  touch "$marker"
  capture_codex_after_start "$cwd" "$marker" &
  echo "starting codex; session id will be captured from ~/.codex/sessions" >&2
  exec codex "$@"
}
