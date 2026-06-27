#!/bin/bash

LQ_DIR="${LQ_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
LQ_WORKSPACE="${LQ_WORKSPACE:-$(cd "$LQ_DIR/.." && pwd)}"
WINDOW_KEEPER_DIR="${WINDOW_KEEPER_DIR:-$LQ_WORKSPACE/window-keeper}"
LQ_STATE="${LQ_STATE:-$LQ_DIR/state}"
LQ_SESSIONS="$LQ_STATE/sessions"
LQ_QUEUE="$LQ_STATE/queue"
LQ_PROMPTS="$LQ_STATE/prompts"
LQ_LOGS="$LQ_STATE/logs"
LQ_PENDING="$LQ_STATE/pending"
RESET="${RESET:-18120}"
SEND_BUFFER="${SEND_BUFFER:-60}"

mkdir -p "$LQ_SESSIONS" "$LQ_QUEUE" "$LQ_PROMPTS" "$LQ_LOGS" "$LQ_PENDING"

die(){ echo "lq: $*" >&2; exit 1; }

now(){ date +%s; }

is_provider(){
  case "$1" in
    claude|codex) return 0 ;;
    *) return 1 ;;
  esac
}

require_provider(){
  is_provider "${1:-}" || die "provider must be claude or codex"
}

is_uuid(){
  case "${1:-}" in
    ????????-????-????-????-????????????) return 0 ;;
    *) return 1 ;;
  esac
}

quote(){
  printf "%q" "$1"
}

atomic_write(){
  local target="$1"
  local tmp
  tmp="$target.$$"
  cat > "$tmp"
  mv "$tmp" "$target"
}

session_file(){ echo "$LQ_SESSIONS/$1.env"; }
queue_file(){ echo "$LQ_QUEUE/$1.env"; }
prompt_file(){ echo "$LQ_PROMPTS/$1.txt"; }
pending_file(){ echo "$LQ_PENDING/$1"; }

write_session(){
  local provider="$1" session_id="$2" source="$3" cwd="$4" name="${5:-}"
  local f
  f="$(session_file "$provider")"
  {
    printf "PROVIDER=%s\n" "$(quote "$provider")"
    printf "SESSION_ID=%s\n" "$(quote "$session_id")"
    printf "SOURCE=%s\n" "$(quote "$source")"
    printf "CWD=%s\n" "$(quote "$cwd")"
    printf "NAME=%s\n" "$(quote "$name")"
    printf "CAPTURED_AT=%s\n" "$(quote "$(now)")"
  } | atomic_write "$f"
}

load_session(){
  local provider="$1" f
  f="$(session_file "$provider")"
  [ -f "$f" ] || return 1
  # shellcheck disable=SC1090
  . "$f"
}

write_queue(){
  local provider="$1" session_id="$2" reset_at="$3" status="$4" log_path="$5"
  local f
  f="$(queue_file "$provider")"
  {
    printf "PROVIDER=%s\n" "$(quote "$provider")"
    printf "SESSION_ID=%s\n" "$(quote "$session_id")"
    printf "PROMPT_FILE=%s\n" "$(quote "$(prompt_file "$provider")")"
    printf "CREATED_AT=%s\n" "$(quote "$(now)")"
    printf "RESET_AT=%s\n" "$(quote "$reset_at")"
    printf "STATUS=%s\n" "$(quote "$status")"
    printf "LOG_PATH=%s\n" "$(quote "$log_path")"
  } | atomic_write "$f"
}

load_queue(){
  local provider="$1" f
  f="$(queue_file "$provider")"
  [ -f "$f" ] || return 1
  # shellcheck disable=SC1090
  . "$f"
}

mark_pending(){
  local provider="$1"
  mkdir -p "$LQ_PENDING"
  date +%s > "$(pending_file "$provider")"
}

clear_pending(){
  rm -f "$(pending_file "$1")"
}

keeper_state_file(){
  echo "$WINDOW_KEEPER_DIR/state/$1.last"
}

update_keeper_anchor(){
  local provider="$1"
  mkdir -p "$WINDOW_KEEPER_DIR/state"
  date +%s > "$(keeper_state_file "$provider")"
}
