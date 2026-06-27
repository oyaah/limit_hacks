# limit_hacks

Small terminal tools for keeping Claude Code and Codex usage windows useful.

## Folders

| Path | Purpose |
| --- | --- |
| `window-keeper/` | Keeps 5-hour windows warm by sending `hi` after reset. |
| `limit-queue/` | Queues one real prompt and sends it into a captured native session after reset. |

## Quick Start

```bash
cd limit_hacks
./window-keeper/install.sh
./limit-queue/install.sh
```

Start or capture a session:

```bash
limit-queue/bin/lq start claude
limit-queue/bin/lq capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30
limit-queue/bin/lq capture codex --cwd
```

Queue the next message:

```bash
limit-queue/bin/lq queue claude --edit
limit-queue/bin/lq queue codex "continue exactly where we stopped"
limit-queue/bin/lq status
```

`limit-queue` resumes the same persisted conversation after reset. It does not try to inject text into a live terminal tab.
