#!/bin/bash

parse_codex_reset_json(){
  tr -d '\n' |
    sed -n 's/.*"primary"[[:space:]]*:[[:space:]]*{[^}]*"resetsAt"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' |
    head -n 1
}

codex_app_server_reset(){
  [ -n "${LIMIT_QUEUE_CODEX_RESET_JSON:-}" ] && {
    local reset
    reset=$(printf "%s\n" "$LIMIT_QUEUE_CODEX_RESET_JSON" | parse_codex_reset_json)
    [ -n "$reset" ] || return 1
    echo $(( reset + SEND_BUFFER ))
    return 0
  }

  command -v codex >/dev/null 2>&1 || return 1

  local tmp pid reset
  tmp=$(mktemp "${TMPDIR:-/tmp}/lq-codex-reset.XXXXXX") || return 1
  {
    printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"limit-queue","version":"0.1.0"}}}\n'
    printf '{"jsonrpc":"2.0","method":"initialized","params":{}}\n'
    printf '{"jsonrpc":"2.0","id":2,"method":"account/rateLimits/read","params":{}}\n'
    sleep 2
  } | codex -s read-only -a untrusted app-server >"$tmp" 2>/dev/null &
  pid=$!
  sleep 5
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  reset=$(parse_codex_reset_json < "$tmp")
  rm -f "$tmp"
  [ -n "$reset" ] || return 1
  echo $(( reset + SEND_BUFFER ))
}

reset_for_provider(){
  local provider="$1"
  if [ "$provider" = codex ]; then
    codex_app_server_reset && return 0
  fi
  reset_from_keeper_state "$provider"
}
