#!/bin/bash
# window-keeper: send "hi" to Claude Code + Codex the moment each 5h usage
# window resets, keeping a fresh window always ticking.
#
# Run by launchd every 60s (see install.sh). Per provider: if the window has
# elapsed, send "hi" and record the epoch. The "hi" we send is the FIRST message
# of the new window, so the next reset is exactly RESET seconds later — no log
# parsing needed, the script controls the anchor.
set -u

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # repo dir, wherever cloned
STATE="$DIR/state"
LOG="$DIR/keeper.log"
LIMIT_QUEUE_DIR="${LIMIT_QUEUE_DIR:-$(cd "$DIR/.." && pwd)/limit-queue}"

# --- config (override via window-keeper.conf or env) -----------------------
RESET="${RESET:-18120}"        # 5h2m — send just after the window expires
TIMEOUT="${TIMEOUT:-240}"      # kill a send that hangs longer than this (sec)
MESSAGE="${MESSAGE:-hi}"       # message to send
[ -f "$DIR/window-keeper.conf" ] && . "$DIR/window-keeper.conf"

CH="$DIR/codex-home"           # minimal CODEX_HOME: auth only, no AGENTS.md/skills/hooks
PING="$DIR/ping"               # empty workdir so no project AGENTS.md is discovered
mkdir -p "$STATE" "$PING" "$CH"
[ -f "$HOME/.codex/auth.json" ] && ln -sf "$HOME/.codex/auth.json" "$CH/auth.json"  # self-healing

log(){ echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
have(){ command -v "$1" >/dev/null 2>&1; }
queued(){
  local name="$1"
  [ -f "$LIMIT_QUEUE_DIR/state/pending/$name" ]
}

# bash watchdog (macOS has no `timeout`): run "$@", kill after $TIMEOUT secs.
run_to(){
  "$@" >>"$LOG" 2>&1 &
  local pid=$!
  ( sleep "$TIMEOUT"; kill -0 "$pid" 2>/dev/null && kill "$pid" 2>/dev/null ) &
  local watch=$!
  wait "$pid" 2>/dev/null; local rc=$?
  { kill "$watch" && wait "$watch"; } 2>/dev/null   # reap quietly, no "Terminated" noise
  return $rc
}

# send <name> <cmd...> — fire only if this provider's window has elapsed.
send(){
  local name="$1"; shift
  local f="$STATE/$name.last"
  local now last=0
  now=$(date +%s)
  [ -f "$f" ] && last=$(cat "$f" 2>/dev/null || echo 0)
  (( now - last < RESET )) && return 0    # window still active, nothing to do

  if queued "$name"; then
    log "$name: window elapsed, but limit-queue has pending prompt — skipping '$MESSAGE'"
    return 0
  fi

  log "$name: window elapsed ($(( now - last ))s) — sending '$MESSAGE'"
  if run_to "$@" </dev/null; then
    date +%s > "$f"
    log "$name: sent OK — next reset ~$(date -r $(( $(date +%s) + RESET )) '+%a %H:%M')"
  else
    local rc=$?
    log "$name: SEND FAILED rc=$rc — state not updated, retry next tick"
  fi
}

sent_any=0
if have claude; then
  send claude claude -p "$MESSAGE"; sent_any=1
fi
if have codex; then
  send codex env CODEX_HOME="$CH" codex exec --skip-git-repo-check --ephemeral -s read-only -C "$PING" "$MESSAGE"; sent_any=1
fi
[ "$sent_any" = 0 ] && log "ERROR: neither 'claude' nor 'codex' CLI found in PATH ($PATH)"
exit 0
