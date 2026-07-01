# window-keeper

Keeps your **Claude Code** and **Codex** 5-hour usage windows always ticking. The
moment a window resets, it sends a single `hi` to start the next one — so a fresh
window is always counting down instead of sitting idle until you happen to use it.

Both tools use a *rolling* 5-hour window that starts on your **first message** and
resets 5h later, whether or not you hit the limit. window-keeper sends that first
message for you, on a loop, the instant the previous window expires.

## Why no log parsing

Tools like [CodexBar](https://github.com/steipete/CodexBar) parse reset timestamps
out of local files because they don't control *when* you message. window-keeper
**does** — it sends the window's first message itself, so the next reset is exactly
`+5h`. It just records the send time and waits. Self-correcting as long as it's
always the first message of the window. ~60 lines of bash, no dependencies.

## Requirements

- macOS (uses `launchd`; on Linux run `keeper.sh` from cron/systemd yourself)
- [`claude`](https://docs.anthropic.com/en/docs/claude-code) and/or
  [`codex`](https://github.com/openai/codex) CLI installed and logged in
- Either one alone works; it sends only to the CLIs it finds.

## Install

```bash
git clone https://github.com/oyaah/limit_hacks.git
cd limit_hacks/window-keeper
./install.sh
```

That generates a LaunchAgent from the template, points it at this folder, and loads
it. It runs every 60s, fires once immediately, and survives reboot/logout. The first
run sends `hi` to both tools to anchor your initial windows.

```bash
tail -f keeper.log          # watch it work
./uninstall.sh              # stop and remove the agent
```

## How it works

`keeper.sh` (run every 60s by launchd) does, per provider:

1. Read `state/<provider>.last` — the epoch of the last `hi`.
2. If `now - last >= RESET` (default 5h2m), send `hi`, then write the new epoch.
3. State is updated **only on success** — a failed send is logged loudly and
   retried on the next tick, never silently swallowed.

The send commands:

| Provider | Command |
|----------|---------|
| Claude   | `claude -p "hi"` |
| Codex    | `env CODEX_HOME=./codex-home codex exec --skip-git-repo-check --ephemeral -s read-only -C ./ping "hi"` |

### The Codex command is deliberately stripped down

A plain `codex exec "hi"` loads your global `~/.codex/AGENTS.md`, all skills, hooks,
and any project `AGENTS.md` it discovers — easily 15–20k tokens of context and
real file reads, just to say hi. window-keeper neutralizes that:

- `CODEX_HOME=./codex-home` — a minimal home containing **only** a symlink to your
  real `~/.codex/auth.json` (re-linked every run, so it self-heals). Keeps your
  login, drops `AGENTS.md` / skills / hooks.
- `-C ./ping` — an empty working dir, so no project `AGENTS.md` is discovered.
- `--ephemeral` — no session files written to disk.
- `-s read-only` — the model can't run file-read commands.

Result: ~9k tokens, a few seconds, no side effects. Still one real message, still
anchors the window.

## Config

Optional `window-keeper.conf` next to `keeper.sh` (or env vars):

```bash
RESET=18120     # window length in seconds + small buffer (default 5h2m)
TIMEOUT=240     # kill a send that hangs longer than this
MESSAGE=hi      # what to send
KEEP_AWAKE=1    # optional: prevent idle sleep with caffeinate until next send
```

`KEEP_AWAKE=1` starts one bounded `caffeinate` guard. It prevents macOS idle sleep; it cannot run sends while the Mac is already asleep.

## Files

| Path | Purpose |
|------|---------|
| `keeper.sh` | the loop body launchd runs |
| `install.sh` / `uninstall.sh` | manage the LaunchAgent |
| `com.window-keeper.plist.template` | plist generated per-machine at install |
| `state/` | last-send epochs (gitignored) |
| `codex-home/`, `ping/`, `*.log` | runtime (gitignored) |

## limit-queue coordination

When this repo is used as the `limit_hacks` workspace, the sibling
`../limit-queue` tool can queue a real user prompt for the next reset. If
`limit-queue` has a pending prompt for `claude` or `codex`, `keeper.sh` skips its
dummy `hi` for that provider so the queued prompt gets the fresh window first.

## License

MIT
