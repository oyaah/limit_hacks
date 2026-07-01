---
title: "fix: Harden reset and awake queue behavior"
type: "fix"
status: "completed"
date: "2026-06-29"
---

# fix: Harden reset and awake queue behavior

## Summary

Make `limit_hacks` match the real workflow better: Codex queue timing must use the real primary reset, `window-keeper` can optionally keep macOS awake until the next send, and users can type one native terminal command that sends now or queues on a provider limit.

## Problem Frame

The current tools work while macOS is awake, but sleeping Macs do not run `launchd` shell scripts. `limit-queue` can resume real Claude and Codex sessions, but the user still has to choose queue mode manually. Codex reset detection already uses the right app-server endpoint, but its parser accepts the first `resetsAt` anywhere in the payload instead of the primary 5-hour window.

## Requirements

**Reset accuracy**

- R1. Codex queue reset detection uses the primary 5-hour `resetsAt` value from `account/rateLimits/read`.
- R2. Codex reset parsing does not accidentally select credits, weekly, or later duplicate reset fields.

**Awake behavior**

- R3. `window-keeper` can opt into `caffeinate` to prevent idle sleep until the next expected provider send.
- R4. Awake mode must not spawn duplicate `caffeinate` processes on every launchd tick.
- R5. Documentation states the hard limit: messages cannot be sent while the Mac is already asleep; awake mode prevents that condition.

**Queue-on-limit UX**

- R6. `lq try <provider> ...` sends the prompt immediately through the saved session.
- R7. If the immediate send fails with a rate-limit-shaped error, `lq try` stores the same prompt as a pending queue.
- R8. Non-limit send failures are not queued silently.

## Key Technical Decisions

- **Keep Bash/coreutils:** This repo is intentionally small shell tooling; no `jq`, Python daemon, GUI automation, or terminal injection is needed.
- **Use `caffeinate` as an opt-in guard:** macOS cannot run the script while asleep, so the correct local fix is preventing idle sleep before the reset.
- **Add `try` instead of hijacking `claude` or `codex`:** Wrapping provider binaries globally is fragile. A single explicit command gives the native terminal workflow without pretending to intercept every prompt.
- **Queue only limit-shaped failures:** A bad session ID, auth failure, or CLI bug should remain visible; queueing those would turn one error into a delayed surprise.

## High-Level Technical Design

```mermaid
flowchart TB
  User["User runs lq try provider prompt"] --> Send["Run native resume send"]
  Send --> OK{"Send OK?"}
  OK -->|yes| Sent["Mark sent and update keeper anchor"]
  OK -->|no| Limit{"Output looks rate-limited?"}
  Limit -->|yes| Queue["Write pending queue with real reset when available"]
  Limit -->|no| Fail["Mark failed and return error"]
  Keeper["window-keeper tick"] --> Pending{"Pending prompt?"}
  Pending -->|yes| Skip["Skip dummy hi"]
  Pending -->|no| Hi["Send hi after elapsed reset"]
  Keeper --> Awake["Optional caffeinate guard until next expected send"]
```

## Implementation Units

### U1. Precise Codex Reset Parsing

**Goal:** Make Codex queue timing use the primary 5-hour reset from the app-server payload.

**Requirements:** R1, R2

**Dependencies:** None

**Files:** `limit-queue/lib/reset_codex.sh`, `limit-queue/tests/reset_sources_test.sh`

**Approach:** Replace the broad `resetsAt` parser with a primary-window parser that handles compact JSON from `codex app-server`.

**Patterns to follow:** Existing `LIMIT_QUEUE_CODEX_RESET_JSON` test hook in `limit-queue/tests/reset_sources_test.sh`.

**Test scenarios:**

- Given a payload with `credits.resetsAt`, `primary.resetsAt`, and `secondary.resetsAt`, queueing Codex records `primary + SEND_BUFFER`.
- Given a payload with no primary reset, reset detection fails instead of picking an unrelated reset.

**Verification:** Existing reset source tests cover the primary parser and still pass.

### U2. Optional Awake Guard

**Goal:** Let users opt into preventing idle sleep before the next keeper action.

**Requirements:** R3, R4, R5

**Dependencies:** None

**Files:** `window-keeper/keeper.sh`, `window-keeper/tests/awake_guard_test.sh`, `README.md`, `window-keeper/README.md`

**Approach:** Add `KEEP_AWAKE=1` support that starts one background `caffeinate` process with a bounded timeout and pid file.

**Patterns to follow:** Existing provider state files under `window-keeper/state/` and simple shell tests under `window-keeper/tests/`.

**Test scenarios:**

- Given `KEEP_AWAKE=1`, a provider state timestamp, and fake `caffeinate`, the keeper starts one awake guard with a timeout.
- Given an existing live guard pid, the keeper does not start a duplicate.
- Given no `caffeinate` binary, the keeper logs the missing tool and continues normal send behavior.

**Verification:** Window keeper tests pass and docs explain the sleep limitation.

### U3. Send-Now-Or-Queue Command

**Goal:** Add a terminal command for the natural workflow: try the prompt now, queue it only if a real provider limit blocks it.

**Requirements:** R6, R7, R8

**Dependencies:** U1

**Files:** `limit-queue/bin/lq`, `limit-queue/tests/try_limit_test.sh`, `limit-queue/README.md`, `README.md`

**Approach:** Add `lq try <provider> [--edit|--stdin|message...]`, reuse existing prompt capture and send helpers, inspect the provider log for limit-shaped errors, and write a pending queue only on those errors.

**Patterns to follow:** Existing `cmd_queue`, `send_provider`, and send tests in `limit-queue/tests/`.

**Test scenarios:**

- Given a fake Claude send that succeeds, `lq try claude "msg"` marks the queue record sent and does not leave a pending marker.
- Given a fake Claude send that emits a rate-limit message, `lq try claude "msg"` writes a pending queue and keeps the prompt.
- Given a fake Claude send that fails for a non-limit reason, `lq try` exits failed and does not mark pending.

**Verification:** `lq` help lists `try`, tests prove success, limit queue, and non-limit failure paths.

## Scope Boundaries

- This plan does not add a full Claude web/OAuth usage fetcher in Bash. That belongs in a separate pass if Claude exposes no small CLI reset endpoint.
- This plan does not intercept raw `claude` or `codex` commands typed outside `lq`.
- This plan does not promise sends while the Mac is already asleep.

## Risks & Dependencies

- `caffeinate` is macOS-specific, but the project already targets macOS launchd.
- Claude limit wording may change, so the limit detector should use several broad phrases and fail visible when unsure.
- Codex app-server payload shape can evolve; tests should keep parser assumptions obvious.

## Sources & Research

- `window-keeper/keeper.sh` already records send anchors and skips dummy sends when queue pending.
- `limit-queue/lib/reset_codex.sh` already calls `codex app-server account/rateLimits/read`.
- `limit-queue/lib/send_claude.sh` and `limit-queue/lib/send_codex.sh` already use native session resume.
- Codex Bar uses the same Codex app-server method and maps `primary.resetsAt` as the 5-hour window.
