---
title: "feat: Add native-session limit queue"
type: "feat"
status: "completed"
date: "2026-06-27"
target_workspace: "limit_hacks"
---

# feat: Add native-session limit queue

## Summary

Create a parent `limit_hacks` workspace with two child projects:

- `window-keeper/`: the existing launchd tool that keeps Claude Code and Codex 5-hour windows warm.
- `limit-queue/`: a new lightweight terminal tool that captures Claude/Codex session IDs, queues one next prompt, and sends that prompt into the same persisted conversation after reset.

Important correction: do not use `tmux` for v1. Claude Code and Codex both have native session resume flows. The right product shape is to capture the provider session ID before the limit ends, then run the provider's non-interactive resume command when the reset arrives.

## Problem Frame

The user workflow is:

1. Work in Claude Code or Codex in a terminal.
2. Capture the current session ID before the limit is gone.
3. Hit a 5-hour usage limit.
4. Type the next message with a simple terminal command.
5. Have that exact message sent automatically after the limit resets.
6. Preserve continuity by resuming the same persisted Claude/Codex conversation.

`window-keeper` already sends dummy `hi` messages after reset to keep rolling windows anchored. The new queue must coordinate with it, because when a real queued prompt exists, that prompt should win over dummy `hi`.

## Requirements

### Functional

- Provide a terminal-first CLI named `lq`.
- Support `claude` and `codex`.
- Let users start sessions with automatic ID capture:
  - `lq start claude`
  - `lq start codex`
- Let users capture existing sessions:
  - `lq capture claude <session-id>`
  - `lq capture claude --latest`
  - `lq capture codex <session-id>`
  - `lq capture codex --latest`
  - `lq capture codex --cwd`
- Let users queue the next prompt:
  - `lq queue claude "continue with the fix"`
  - `lq queue codex --edit`
  - `lq queue codex --stdin`
- Send the queued prompt by native resume after reset:
  - Claude: `claude -p --resume <session-id> "<prompt>"`
  - Codex: `codex exec resume <session-id> - < prompt.txt`
- Show state:
  - `lq sessions`
  - `lq status`
  - `lq status --watch`
- Allow one pending prompt per provider/session in v1. A new queue command replaces the previous pending prompt for that provider/session.
- Store command output/log path so the user can inspect what happened after the scheduled send.
- Coordinate with `window-keeper` so pending queued prompts take priority over dummy `hi` pings.

### Non-Functional

- Bash/coreutils first, matching `window-keeper`.
- No `tmux`.
- No GUI dependency.
- No background database.
- No Node/Python runtime requirement for v1.
- No shell evaluation of queued prompt text.
- State files must be plain, inspectable, and recoverable.
- Install must work after moving the repo under `limit_hacks/window-keeper`.

## UX Contract

### New Claude session

```bash
lq start claude
# internally:
#   id=$(uuidgen | tr '[:upper:]' '[:lower:]')
#   lq stores the id
#   claude --session-id "$id"
```

When the limit hits:

```bash
lq queue claude --edit
lq status
```

After reset, `limit-queue` sends the prompt with:

```bash
claude -p --resume "$session_id" "$prompt"
```

### Existing Claude session

If Claude shows an ID after double Ctrl-C, or the user already knows the UUID:

```bash
lq capture claude f6bb3fe4-6789-42b4-8862-a8200e927b30
lq queue claude --edit
```

Fallback auto-capture:

```bash
lq capture claude --latest
```

This reads the latest `~/.claude/projects/<encoded-cwd>/<session-id>.jsonl` file and stores that UUID.

### New Codex session

```bash
lq start codex
# starts codex normally and runs a small background capture helper
# the helper watches ~/.codex/sessions for the new session_meta id
```

When the limit hits:

```bash
lq queue codex --edit
lq status
```

After reset, `limit-queue` sends the prompt with:

```bash
codex exec resume "$session_id" - < "$prompt_file"
```

### Existing Codex session

Preferred manual capture:

```bash
# inside Codex, run /status and copy the session id
lq capture codex 019f07d9-018d-7b33-8990-f91e081b2cc6
```

Fallback auto-capture:

```bash
lq capture codex --cwd
```

This scans `~/.codex/sessions/` for the newest JSONL whose first `session_meta` record matches the current working directory, then stores `payload.id`.

## Architecture

```mermaid
flowchart TD
  A["User starts or captures Claude/Codex session"] --> B["limit-queue stores provider + session_id + cwd"]
  B --> C["User hits provider limit"]
  C --> D["User runs lq queue provider --edit"]
  D --> E["Queue state written atomically"]
  E --> F["window-keeper sees pending queue and skips dummy hi"]
  E --> G["limit-queue watch resolves reset timestamp"]
  G --> H{"Reset reached plus buffer?"}
  H -- "no" --> G
  H -- "yes" --> I["Run native resume command with queued prompt"]
  I --> J["Save output log and mark sent or failed"]
  J --> K["Update window-keeper provider anchor on success"]
```

## Technical Decisions

### KTD-1: Native resume beats terminal injection

Use provider session IDs. Claude supports `--session-id` at session start and `--resume` later. Codex supports `resume` and `exec resume`, and its docs say session IDs can be copied from the picker, `/status`, or local files under `~/.codex/sessions/`.

This is lighter and less fragile than terminal control.

### KTD-2: Capture before queue

`lq queue` should refuse to schedule a prompt if no session ID is known. Guessing `--last` is acceptable only when the user explicitly passes `--last`; it is too easy to send work to the wrong conversation.

### KTD-3: Claude gets pre-generated IDs

For `lq start claude`, generate a UUID first and launch:

```bash
claude --session-id "$id"
```

That makes capture deterministic before the session ever hits a limit.

### KTD-4: Codex capture uses persisted metadata

Codex does not expose a `--session-id` start flag in the current CLI. For `lq start codex`, capture by watching the new JSONL under `~/.codex/sessions/` and reading the first `session_meta.payload.id` record for the current working directory.

Manual capture remains supported from `/status` or the resume picker.

### KTD-5: One pending prompt per provider/session in v1

The user asked for the next message. Replacement is safer than a FIFO queue because it avoids accidental duplicate sends after a long reset wait.

### KTD-6: Literal argv/stdin only

Prompt text must never be shell-evaluated. Claude can receive the prompt as one argv element. Codex should receive prompt text through stdin with `codex exec resume <id> -`.

## Implementation Units

Paths below are relative to the future `limit_hacks` workspace.

### U1: Workspace Layout and Migration

Files:

- `README.md`
- `window-keeper/README.md`
- `window-keeper/install.sh`
- `window-keeper/uninstall.sh`
- `window-keeper/tests/install_paths_test.sh`

Work:

- Document the `limit_hacks/window-keeper` and `limit_hacks/limit-queue` layout.
- Confirm `window-keeper` install scripts derive paths from `BASH_SOURCE`.
- Reinstall launchd plist so it points to `limit_hacks/window-keeper/keeper.sh`.
- Add an install-path test to catch hardcoded old locations.

Acceptance:

- `launchctl list` shows `com.window-keeper`.
- The installed plist points to the moved `window-keeper/keeper.sh`.
- No user-specific absolute path is committed.

### U2: `limit-queue` CLI, Session Registry, and Queue State

Files:

- `limit-queue/bin/lq`
- `limit-queue/lib/state.sh`
- `limit-queue/lib/session_registry.sh`
- `limit-queue/.gitignore`
- `limit-queue/tests/session_registry_test.sh`
- `limit-queue/tests/queue_state_test.sh`

Work:

- Implement commands: `start`, `capture`, `sessions`, `queue`, `status`, `clear`, `watch`.
- Store state under `limit-queue/state/`.
- Store session registry records:
  - provider
  - session ID
  - display name
  - cwd
  - captured timestamp
  - capture source: `generated`, `manual`, `latest`, `cwd-scan`
- Store queue records:
  - provider
  - session ID
  - prompt file path
  - created timestamp
  - target reset timestamp
  - status: `pending`, `sent`, `failed`, `cleared`
  - output log path
- Use atomic writes: write temp file, then `mv`.
- Make a second queue command replace the current pending prompt for that provider/session.

Acceptance:

- `lq capture claude <uuid>` stores the session.
- `lq capture codex <uuid>` stores the session.
- `lq queue codex "hello"` creates inspectable state and prompt files.
- Prompt text containing quotes, semicolons, and newlines is preserved literally.
- `lq sessions` clearly marks the active/default session for each provider.

### U3: Session ID Capture

Files:

- `limit-queue/lib/capture_claude.sh`
- `limit-queue/lib/capture_codex.sh`
- `limit-queue/tests/capture_claude_test.sh`
- `limit-queue/tests/capture_codex_test.sh`

Work:

- Claude:
  - `lq start claude` generates a UUID and launches `claude --session-id "$id"`.
  - `lq capture claude <id>` validates UUID shape and stores it.
  - `lq capture claude --latest` scans newest `~/.claude/projects/*/*.jsonl`; filename is the session ID.
- Codex:
  - `lq start codex` records start time and cwd, launches `codex`, and runs a short-lived capture helper.
  - The helper scans `~/.codex/sessions/` for new JSONL files, reads first-line `session_meta.payload.id`, and matches `payload.cwd`.
  - `lq capture codex --cwd` finds the newest matching cwd session.
  - `lq capture codex <id>` validates UUID shape and stores it.
- Never read auth files.
- Never print transcript content.

Acceptance:

- Claude generated session ID can later be resumed.
- Claude latest capture finds a recent JSONL file and extracts the UUID from its filename.
- Codex cwd capture extracts `payload.id` from `session_meta` without reading prompt text.
- Manual capture works for the user's example ID format.

### U4: Reset-Time Providers

Files:

- `limit-queue/lib/reset_codex.sh`
- `limit-queue/lib/reset_keeper_state.sh`
- `limit-queue/tests/reset_sources_test.sh`

Work:

- Implement Codex reset lookup with:
  - `codex -s read-only -a untrusted app-server`
  - JSON-RPC `initialize`
  - `initialized`
  - `account/rateLimits/read`
- Parse `primary.resetsAt`.
- Fall back to `window-keeper/state/codex.last + 18120` when RPC is unavailable.
- Implement Claude v1 reset lookup as `window-keeper/state/claude.last + 18120`.
- Add a short post-reset buffer.

Acceptance:

- Codex returns a Unix reset timestamp when the app-server probe succeeds.
- Codex fallback works from `window-keeper/state/codex.last`.
- Claude returns a timestamp from `window-keeper/state/claude.last`.
- Missing state produces a clear status message, not a bogus immediate send.

### U5: Native Resume Senders

Files:

- `limit-queue/lib/send_claude.sh`
- `limit-queue/lib/send_codex.sh`
- `limit-queue/tests/send_claude_test.sh`
- `limit-queue/tests/send_codex_test.sh`

Work:

- Claude sender:
  - read prompt file into one argv-safe value
  - run `claude -p --resume "$session_id" "$prompt"`
  - write stdout/stderr to a queue log
- Codex sender:
  - run `codex exec resume "$session_id" - < "$prompt_file"`
  - optionally use `--output-last-message "$output_file"` for clean final output
  - write stdout/stderr to a queue log
- Mark queue status based on exit code.
- Store enough output path information for `lq status` and `lq logs`.

Acceptance:

- Sender commands are built with arrays, not string eval.
- Prompt text is not interpreted by a shell.
- Successful sends mark the queue item `sent`.
- Failed sends remain inspectable and can be retried.

### U6: Watcher and `window-keeper` Coordination

Files:

- `limit-queue/watch.sh`
- `limit-queue/install.sh`
- `limit-queue/uninstall.sh`
- `limit-queue/com.limit-hacks.queue.plist.template`
- `window-keeper/keeper.sh`
- `window-keeper/tests/pending_queue_skip_test.sh`
- `limit-queue/tests/watch_integration_test.sh`

Work:

- Install a launchd agent, for example `com.limit-hacks.queue`.
- Poll pending queue items.
- Resolve reset timestamp.
- Wait until reset plus buffer.
- Send through native resume.
- Mark item `sent` or `failed`.
- Add a shared pending marker that `window-keeper` can read.
- Update `window-keeper/keeper.sh` so a provider with pending queued prompt skips dummy `hi`.
- After successful queued send, update `window-keeper/state/<provider>.last`.

Acceptance:

- Pending `codex` queue prevents `window-keeper` from sending Codex `hi`.
- Pending `claude` queue prevents `window-keeper` from sending Claude `hi`.
- After successful send, the provider state anchor is updated.
- If send fails, `window-keeper` does not permanently stop warming that provider.

### U7: Docs, Safety, and Fake End-to-End Tests

Files:

- `README.md`
- `limit-queue/README.md`
- `limit-queue/tests/e2e_fake_provider_test.sh`

Work:

- Document exact workflows:
  - start Claude with generated session ID
  - capture Claude ID from double Ctrl-C/manual UUID
  - capture Codex ID from `/status`
  - capture Codex ID from `~/.codex/sessions`
  - queue prompt
  - check status
  - inspect logs
  - retry failed send
- Add fake `claude` and fake `codex` tests.
- Document that v1 resumes the same persisted conversation, not the same live terminal process.

Acceptance:

- A new user can follow the README without knowing where session files live.
- Tests cover session capture, queue replacement, reset fallback, pending-skip coordination, and literal sending.
- `lq status` gives enough information to debug without opening state files.

## Scope Boundaries

In scope:

- macOS.
- Bash/coreutils.
- Claude Code and Codex terminal CLIs.
- Native provider session IDs.
- One pending prompt per provider/session.
- Coordination with `window-keeper`.

Out of scope for v1:

- `tmux`.
- Injecting into arbitrary terminal tabs.
- Codex desktop app control.
- Claude/Codex browser UI control.
- Full multi-message FIFO scheduling.
- OAuth/Web API scraping for Claude exact reset windows.
- Guaranteed send while the Mac is asleep.

## Research Notes

- Claude Code CLI supports `claude -r "<session>" "query"` and `--session-id <uuid>`.
- Claude Code print mode supports `claude -p "query"` and `claude -c -p "query"`, so scheduled sends should use print mode instead of trying to open an interactive terminal from launchd.
- Local Claude sessions are persisted as JSONL files under `~/.claude/projects/<encoded-cwd>/<session-id>.jsonl`.
- Codex docs say `codex resume <SESSION_ID>` can target a specific run and the ID can be copied from the picker, `/status`, or files under `~/.codex/sessions/`.
- Codex docs say `codex exec resume [SESSION_ID]` accepts a follow-up prompt and can read `-` from stdin.
- Local Codex session JSONL files begin with a `session_meta` record containing `payload.id` and `payload.cwd`.
- `window-keeper` remains useful for reset anchoring and as a fallback reset timestamp source.

Useful references:

- `https://code.claude.com/docs/en/cli-reference`
- `https://developers.openai.com/codex/cli/features`
- `https://developers.openai.com/codex/cli/reference`
- `https://github.com/oyaah/window-keeper`
- `https://github.com/steipete/CodexBar`

## Risks

- Claude scheduled sends through `-p --resume` may behave differently from interactive resume for permission prompts. Use logs and mark failures clearly.
- Codex session ID capture from local JSONL files depends on current storage shape. The docs explicitly allow copying IDs from files under `~/.codex/sessions/`, so this is acceptable but needs tests.
- `--last` is tempting but unsafe. Do not use it by default because it may target the wrong session.
- Sending exactly at reset may race provider enforcement. Add a short buffer and retry support.
- Coordination bugs could cause both `hi` and the queued prompt to send. The pending-marker handshake needs focused tests.

## Open Questions

- What default post-reset buffer should be used: 30 seconds, 60 seconds, or 120 seconds?
- Should `lq start codex` launch Codex with `--no-alt-screen` to make `/status` and ID copy easier, or preserve the normal TUI?
- Should `lq queue` default to the latest captured session for a provider, or require `--session` when more than one exists?
- Does Claude's double Ctrl-C session ID display always show the same UUID as the JSONL filename across versions?

## Validation Checklist

- `shellcheck` passes if available; otherwise tests still run with plain Bash.
- `window-keeper` install/uninstall works after moving under `limit_hacks/window-keeper`.
- `lq start claude` stores a generated UUID before launching Claude.
- `lq capture claude <uuid>` works with the user's example UUID.
- `lq capture codex --cwd` extracts `payload.id` from `session_meta`.
- `lq queue` preserves literal prompt text.
- `lq watch` sends only after reset plus buffer.
- Pending queue suppresses dummy `hi`.
- Sent queue updates `window-keeper/state/<provider>.last`.
- Failures are visible through `lq status` and `lq logs`.
- No committed state files, logs, generated plists, auth files, transcripts, or user-specific absolute paths.
