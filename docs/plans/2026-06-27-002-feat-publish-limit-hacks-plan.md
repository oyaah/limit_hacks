---
title: "feat: Publish limit_hacks"
type: "feat"
status: "completed"
date: "2026-06-27"
---

# feat: Publish limit_hacks

## Summary

Publish this project as `limit_hacks`, a portable public GitHub repo containing both tools:

- `window-keeper`: keeps Claude Code and Codex rolling windows warm.
- `limit-queue`: queues one real next prompt and sends it after reset via native session resume.

The old `oyaah/window-keeper` remote should stop being the active target. Destructive deletion of that GitHub repo is confirmation-gated.

## Requirements

- Repository name and documentation must use `limit_hacks`, not `window-keeper`, as the top-level product.
- Setup must work for other users without hardcoded local paths.
- README must explain what the project does, prerequisites, install, queue flow, uninstall, safety, and troubleshooting.
- A simple root installer should install both tools.
- The `lq` command should be easy to run after install.
- Push a public GitHub repo at `oyaah/limit_hacks`.
- Do not delete `oyaah/window-keeper` without explicit confirmation.

## Key Decisions

- Keep macOS `launchd` as the supported automation target because the existing tools are macOS-first.
- Use path-derived installers and user-home locations only; no username-specific paths in committed files.
- Publish `limit_hacks` as the new active remote and leave old-repo deletion as a separate confirmation step.

## Implementation Units

### U1. Public Docs and Install UX

**Goal:** Make the project understandable and usable by a fresh user.

**Files:** `README.md`, `window-keeper/README.md`, `limit-queue/README.md`, `install.sh`, `uninstall.sh`, `limit-queue/install.sh`, `limit-queue/uninstall.sh`

**Approach:** Add root install/uninstall scripts, create a user-level `lq` symlink when possible, and rewrite docs around the new repo name.

**Test scenarios:** Run syntax checks, install-path tests, and verify generated plists are path-derived.

### U2. Portability Audit

**Goal:** Remove local-only assumptions before publishing.

**Files:** `.gitignore`, shell scripts, README files

**Approach:** Scan for local absolute paths, stale repo names, runtime/auth leaks, and destructive old-repo operations.

**Test scenarios:** `git diff --check`, shell syntax, shell tests, `rg` scans for local paths and old clone URLs.

### U3. GitHub Publish

**Goal:** Push the repo as `oyaah/limit_hacks`.

**Files:** Git remote configuration

**Approach:** Create the GitHub repo if missing, point `origin` at it, push the feature branch and main branch as appropriate.

**Test scenarios:** Verify `gh repo view oyaah/limit_hacks`, `git remote -v`, and pushed branch state.

## Scope Boundaries

- Do not delete `oyaah/window-keeper` without explicit confirmation.
- Do not add Linux/systemd support in this pass.
- Do not change provider rate-limit behavior beyond docs/install portability.
