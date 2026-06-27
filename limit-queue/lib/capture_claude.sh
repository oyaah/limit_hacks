#!/bin/bash

generate_uuid(){
  if command -v uuidgen >/dev/null 2>&1; then
    uuidgen | tr '[:upper:]' '[:lower:]'
  else
    die "uuidgen not found"
  fi
}

capture_claude_manual(){
  local id="$1"
  is_uuid "$id" || die "invalid Claude session id: $id"
  write_session claude "$id" manual "$PWD" ""
  echo "captured claude $id"
}

capture_claude_latest(){
  local latest id
  latest=$(find "$HOME/.claude/projects" -maxdepth 2 -type f -name '*.jsonl' -exec ls -t {} + 2>/dev/null | head -n 1)
  [ -n "$latest" ] || die "no Claude session files found"
  id=$(basename "$latest" .jsonl)
  is_uuid "$id" || die "latest Claude session file did not contain a UUID"
  write_session claude "$id" latest "$PWD" ""
  echo "captured claude $id"
}

start_claude(){
  local id
  id=$(generate_uuid)
  write_session claude "$id" generated "$PWD" ""
  echo "starting claude with session $id" >&2
  exec claude --session-id "$id" "$@"
}
