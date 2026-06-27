<!--
  window-keeper AGENTS.md — source of truth for this subtool.
  The parent workspace has its own AGENTS.md.
-->

# window-keeper

> Lightweight macOS automation that sends `hi` to Claude Code + Codex the moment
> each 5-hour usage window resets, so a fresh window is always ticking.

## Architecture (the map)
- `keeper.sh` — the loop body; launchd runs it every 60s. Per provider: if the
  window has elapsed, send `hi` and record the epoch.
- `install.sh` / `uninstall.sh` — generate/load and remove the LaunchAgent.
- `com.window-keeper.plist.template` — plist rendered per-machine at install time.
- `state/`, `ping/`, `codex-home/`, `*.log` — runtime, gitignored.

## Conventions
- Bash, `set -u` in keeper.sh / `set -euo pipefail` in installers.
- Pure bash + coreutils only. No dependencies. grep/cat/date, no jq/python.
- Portable: never hardcode `$HOME` or username; derive paths from `BASH_SOURCE`.

## Build / test / run
- Install: `./install.sh`  (macOS launchd; loads agent, fires once immediately)
- Uninstall: `./uninstall.sh`
- Run once manually (as launchd does): `bash keeper.sh`
- Syntax check: `bash -n keeper.sh`
- Watch: `tail -f keeper.log`

## Invariants (do not break)
- The script sends each window's FIRST message — that is why reset = last_send +
  RESET exactly, with NO log parsing. Don't add reset-time scraping; it's by design.
- State (`state/<provider>.last`) is updated ONLY on a successful send. A failed
  send is logged loudly and retried next tick — never silently swallowed.
- Never commit `state/`, `codex-home/` (holds the auth symlink), `ping/`, `*.log`,
  or the generated `com.window-keeper.plist`. Auth must never reach git.
- If `../limit-queue/state/pending/<provider>` exists, skip dummy `hi` for that
  provider so the user's queued real prompt gets the fresh reset first.
- RESET default 18120 (5h2m): send just AFTER the window expires, never before —
  sending early just wastes a message inside the still-active window.

## Gotchas
- macOS has no `timeout`; keeper.sh uses a bash watchdog (`run_to`). Reap the
  watchdog with `{ kill && wait; } 2>/dev/null` or it prints `Terminated: 15`.
- A bare `codex exec "hi"` drags in `~/.codex/AGENTS.md` + skills + hooks (~20k
  tokens, real file reads). The minimal `CODEX_HOME=./codex-home` (auth symlink
  only) + `-C ./ping` + `--ephemeral` + `-s read-only` strips it to ~9k.  -> topics/codex-light-ping.md
- launchd starts with a bare PATH; install.sh injects the CLIs' real bin dirs.
