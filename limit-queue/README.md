# limit-queue

Queue one Claude Code or Codex prompt and send it after the next reset using the provider's native session resume command.

No `tmux`, no terminal injection, no GUI control. It resumes the same persisted conversation ID.

## Install

```bash
cd limit_hacks
./limit-queue/install.sh
```

This installs a macOS LaunchAgent that runs `limit-queue/watch.sh` every 60 seconds.

## Capture Sessions

Claude can start with a known session ID:

```bash
limit-queue/bin/lq start claude
```

For an existing Claude session, copy the ID Claude shows after double Ctrl-C:

```bash
limit-queue/bin/lq capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30
```

Codex does not expose a start-with-this-ID flag, so capture it from `/status` or from local session metadata:

```bash
limit-queue/bin/lq capture codex 019f07d9-018d-7b33-8990-f91e081b2cc6
limit-queue/bin/lq capture codex --cwd
```

## Queue a Prompt

```bash
limit-queue/bin/lq queue claude --edit
limit-queue/bin/lq queue codex "continue exactly where we stopped"
limit-queue/bin/lq queue codex --stdin < prompt.txt
```

Only one prompt per provider is pending in v1. A new `queue` command replaces the previous pending prompt.

## Inspect and Recover

```bash
limit-queue/bin/lq sessions
limit-queue/bin/lq status
limit-queue/bin/lq logs codex
limit-queue/bin/lq clear claude
```

On success, `limit-queue` updates `window-keeper/state/<provider>.last` so future warm-window timing stays aligned. On failure, the queue is marked failed and the log path is shown in `lq status`.

## Send Commands

Claude:

```bash
claude -p --resume "$session_id" "$prompt"
```

Codex:

```bash
codex exec resume --output-last-message "$output_file" "$session_id" - < "$prompt_file"
```

Prompt text is passed as one argv value for Claude and stdin for Codex. It is never shell-evaluated.
