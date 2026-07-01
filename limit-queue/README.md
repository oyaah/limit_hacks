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

## Try Now, Queue On Limit

```bash
limit-queue/bin/lq try claude "continue the refactor"
limit-queue/bin/lq try codex --stdin < prompt.txt
```

`try` sends through the provider's native resume command immediately. If the CLI output looks like a usage-limit error, `limit-queue` keeps the same prompt pending and fires it when the reset source says the window is back. Ordinary failures are marked failed instead of being queued.

## Type And Press Enter

```bash
limit-queue/bin/lq chat claude
limit-queue/bin/lq chat codex
```

`chat` is a tiny terminal loop around `try`: every line you enter is sent now, and the first limit-blocked line is queued for reset. The loop exits after queueing so the pending prompt is not overwritten.

## Connect An Open TUI Session

If Claude Code or Codex is already open and showing a limit message, leave it open and run one of these in another terminal:

```bash
limit-queue/bin/lq connect claude --latest
limit-queue/bin/lq connect codex --cwd
```

Then type the next prompt in the original Claude/Codex terminal. `connect` watches that session's JSONL transcript and queues the prompt when the transcript shows a limit. It exits after queueing one prompt.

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
