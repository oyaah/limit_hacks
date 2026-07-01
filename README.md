# limit_hacks

Small macOS terminal tools for Claude Code and Codex usage limits.

`limit_hacks` has two parts:

| Tool | What it does |
| --- | --- |
| `window-keeper` | Sends a tiny `hi` just after each 5-hour window resets, so a fresh window is already ticking. |
| `limit-queue` | Queues your real next prompt and sends it after reset into the same saved Claude/Codex session. |

It is intentionally boring: Bash, launchd, local files, no background database, no GUI automation, no `tmux`.

## Requirements

- macOS
- [Claude Code](https://code.claude.com/docs/en/cli-reference) and/or [OpenAI Codex CLI](https://developers.openai.com/codex/cli)
- The CLIs must already be installed and logged in

Either CLI can be missing. The tools skip what they cannot find.

## Install

```bash
git clone https://github.com/oyaah/limit_hacks.git
cd limit_hacks
./install.sh
```

This installs two LaunchAgents:

- `com.window-keeper`
- `com.limit-hacks.queue`

It also links `lq` to `~/.local/bin/lq`.

If `lq` is not found in a new shell:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Add that line to `~/.zshrc` if needed.

## Basic Usage

Check status:

```bash
lq status
```

### Claude Code

Best path: start Claude through `lq` so the session ID is known before limits hit.

```bash
lq start claude
```

Existing Claude session: copy the session ID Claude shows after double Ctrl-C.

```bash
lq capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30
```

Type prompts and press Enter. If Claude is limited, the same prompt is queued for reset:

```bash
lq chat claude
```

Already inside a Claude Code session that hit the limit? Keep that session open, then run this in another terminal:

```bash
lq connect claude --latest
```

Now type the next prompt in the original Claude terminal. `limit-queue` reads that same session transcript and queues the prompt for reset.

Queue a prompt directly:

```bash
lq queue claude --edit
```

Or send now and queue the same prompt only if Claude reports a usage limit:

```bash
lq try claude "continue the refactor"
```

When the reset arrives, `limit-queue` sends it with native resume:

```bash
claude -p --resume <session-id> "<your message>"
```

### Codex

Codex does not currently support starting with a user-supplied session ID, so capture the active session:

```bash
lq capture codex --cwd
```

Or copy the session ID from `/status` inside Codex:

```bash
lq capture codex 019f07d9-018d-7b33-8990-f91e081b2cc6
```

Type prompts and press Enter. If Codex is limited, the same prompt is queued for reset:

```bash
lq chat codex
```

Already inside a Codex session that hit the limit? Keep that session open, then run this in another terminal from the same repo/worktree:

```bash
lq connect codex --cwd
```

Now type the next prompt in the original Codex terminal. `limit-queue` reads that same session transcript and queues the prompt for reset.

Queue a prompt directly:

```bash
lq queue codex --edit
lq queue codex "continue exactly where we stopped"
```

Or send now and queue the same prompt only if Codex reports a usage limit:

```bash
lq try codex --stdin < prompt.txt
```

When the reset arrives, `limit-queue` sends it with native resume:

```bash
codex exec resume <session-id> - < prompt.txt
```

## Commands

```bash
lq start claude
lq start codex
lq capture claude <session-id>
lq capture claude --latest
lq capture codex <session-id>
lq capture codex --cwd
lq queue claude --edit
lq queue codex --stdin < prompt.txt
lq try claude "send now or queue on limit"
lq try codex --edit
lq chat claude
lq chat codex
lq connect claude --latest
lq connect codex --cwd
lq sessions
lq status
lq logs codex
lq clear claude
```

## How the Two Tools Work Together

If no real prompt is queued, `window-keeper` sends `hi` after reset.

If a real prompt is queued, `window-keeper` skips `hi` for that provider so your queued prompt gets the fresh window first. After a successful queued send, `limit-queue` updates `window-keeper`'s state anchor.

## Sleep and Awake Mode

`launchd` does not run these scripts while your Mac is asleep. If you need the next reset to fire while you are away, enable macOS idle-sleep prevention:

```bash
echo 'KEEP_AWAKE=1' > window-keeper/window-keeper.conf
```

This uses `/usr/bin/caffeinate` with a bounded timeout. It prevents idle sleep before the reset; it cannot send anything from a Mac that is already asleep.

## Files and State

Runtime files are local and ignored by git:

| Path | Purpose |
| --- | --- |
| `window-keeper/state/` | Last successful send timestamp per provider |
| `window-keeper/codex-home/` | Minimal Codex home with auth symlink |
| `limit-queue/state/` | Captured sessions, queued prompts, send logs |
| `*.log` | LaunchAgent and tool logs |

No auth files, prompts, logs, or session transcripts are committed.

## Uninstall

```bash
./uninstall.sh
```

This removes the LaunchAgents and `~/.local/bin/lq`. Runtime state and logs stay in the repo folder so you can inspect or delete them yourself.

## Safety Notes

- `limit-queue` resumes saved Claude/Codex conversations. `lq connect` watches the session transcript; it still does not inject text into terminal windows.
- Prompt text is passed as one argv value for Claude and stdin for Codex. It is never shell-evaluated.
- `--last` is deliberately not used by default because it can target the wrong session.
- `window-keeper` sends a real message. Keep the default 5h2m buffer unless you know what you are doing.

## Test

```bash
bash -n install.sh uninstall.sh window-keeper/keeper.sh limit-queue/bin/lq
for t in limit-queue/tests/*_test.sh window-keeper/tests/*_test.sh; do bash "$t"; done
```

## License

MIT
