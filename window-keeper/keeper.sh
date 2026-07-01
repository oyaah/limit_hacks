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
KEEP_AWAKE="${KEEP_AWAKE:-0}"  # 1/true/yes: use caffeinate to prevent idle sleep
AWAKE_BUFFER="${AWAKE_BUFFER:-300}"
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
awake_enabled(){
  case "$KEEP_AWAKE" in 1|true|yes|on) return 0 ;; *) return 1 ;; esac
}
next_send_delay(){
  local now f last target delay best=
  now=$(date +%s)
  for f in "$STATE"/*.last; do
    [ -f "$f" ] || continue
    last=$(cat "$f" 2>/dev/null || echo 0)
    case "$last" in ''|*[!0-9]*) continue ;; esac
    target=$(( last + RESET ))
    delay=$(( target - now ))
    (( delay < 0 )) && delay=0
    if [ -z "$best" ] || (( delay < best )); then
      best=$delay
    fi
  done
  [ -n "$best" ] || return 1
  echo "$best"
}
keep_awake(){
  awake_enabled || return 0
  have caffeinate || { log "awake: KEEP_AWAKE set but caffeinate not found"; return 0; }

  local pid_file="$STATE/caffeinate.pid" pid delay seconds
  if [ -f "$pid_file" ]; then
    pid=$(cat "$pid_file" 2>/dev/null || true)
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && return 0
    rm -f "$pid_file"
  fi

  delay=$(next_send_delay 2>/dev/null || true)
  [ -n "$delay" ] || return 0
  seconds=$(( delay + AWAKE_BUFFER ))
  (( seconds < 60 )) && seconds=60
  nohup caffeinate -i -t "$seconds" >/dev/null 2>&1 &
  echo $! > "$pid_file"
  log "awake: caffeinate active for ${seconds}s"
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
keep_awake
[ "$sent_any" = 0 ] && log "ERROR: neither 'claude' nor 'codex' CLI found in PATH ($PATH)"
exit 0
