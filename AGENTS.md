# limit_hacks

> Terminal-first helpers for Claude Code and Codex usage-window workflows.

## Architecture

- `window-keeper/` keeps 5-hour windows warm by sending a tiny first message after reset.
- `limit-queue/` captures native Claude/Codex session IDs and schedules one real follow-up prompt for after reset.
- `docs/plans/` holds durable implementation plans.

## Conventions

- Bash/coreutils first. Keep the tool lightweight.
- Do not commit runtime state, logs, auth files, prompt queues, generated plists, or transcripts.
- Never shell-evaluate user prompt text. Pass prompts as argv/stdin only.
- Derive paths from `BASH_SOURCE`; do not hardcode usernames or clone locations.
- Prefer native provider session IDs over terminal control.

## Build / Test

- Window keeper syntax: `bash -n window-keeper/keeper.sh`
- Limit queue syntax: `bash -n limit-queue/bin/lq limit-queue/watch.sh`
- Tests: `for t in limit-queue/tests/*_test.sh window-keeper/tests/*_test.sh; do bash "$t"; done`
