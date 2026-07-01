#!/bin/bash

claude_session_file(){
  local id="$1"
  find "$HOME/.claude/projects" -maxdepth 2 -type f -name "$id.jsonl" -print 2>/dev/null | head -n 1
}

claude_cwd_for_file(){
  local file="$1" cwd project
  cwd=$(sed -n 's/.*"cwd":"\([^"]*\)".*/\1/p' "$file" 2>/dev/null | head -n 1)
  if [ -n "$cwd" ]; then
    printf "%s\n" "$cwd"
    return 0
  fi
  project=$(basename "$(dirname "$file")")
  case "$project" in
    -*) printf "/%s\n" "$(printf "%s" "${project#-}" | tr '-' '/')" ;;
    *) printf "%s\n" "$PWD" ;;
  esac
}

capture_claude_manual(){
  local id="$1" file cwd
  is_uuid "$id" || die "invalid Claude session id: $id"
  file=$(claude_session_file "$id" || true)
  cwd="${PWD}"
  [ -n "$file" ] && cwd=$(claude_cwd_for_file "$file")
  write_session claude "$id" manual "$cwd" ""
  echo "captured claude $id"
}

capture_claude_latest(){
  local latest id cwd
  latest=$(find "$HOME/.claude/projects" -maxdepth 2 -type f -name '*.jsonl' -exec ls -t {} + 2>/dev/null | head -n 1)
  [ -n "$latest" ] || die "no Claude session files found"
  id=$(basename "$latest" .jsonl)
  is_uuid "$id" || die "latest Claude session file did not contain a UUID"
  cwd=$(claude_cwd_for_file "$latest")
  write_session claude "$id" latest "$cwd" ""
  echo "captured claude $id"
}

capture_claude_file_after_start(){
  local marker="$1"
  find "$HOME/.claude/projects" -maxdepth 2 -type f -name '*.jsonl' -newer "$marker" -exec ls -t {} + 2>/dev/null | head -n 1
}

capture_claude_after_start(){
  local marker="$1" deadline latest id
  deadline=$(( $(date +%s) + 60 ))
  while [ "$(date +%s)" -lt "$deadline" ]; do
    latest=$(capture_claude_file_after_start "$marker" || true)
    if [ -n "$latest" ]; then
      id=$(basename "$latest" .jsonl)
      if is_uuid "$id"; then
        write_session claude "$id" latest "$(claude_cwd_for_file "$latest")" ""
        rm -f "$marker"
        return 0
      fi
    fi
    sleep 2
  done
  rm -f "$marker"
  return 1
}

start_claude(){
  local marker capture_pid rc
  marker=$(mktemp "${TMPDIR:-/tmp}/lq-claude-start.XXXXXX") || die "could not create capture marker"
  touch "$marker"
  touch -A -000001 "$marker" 2>/dev/null || true
  capture_claude_after_start "$marker" &
  capture_pid=$!
  echo "starting claude; session id will be captured from ~/.claude/projects" >&2
  claude "$@"
  rc=$?
  wait "$capture_pid" 2>/dev/null || true
  return "$rc"
}
