# PR-only view Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans.

**Goal:** Reduce wt to worktree + activity + PR status, and hand agents to herdr/T3.

**Architecture:** `wt-status` caches one finished card and no longer looks at
agents. `wt` opens Chrome app windows and gains `open`. The plasmoid is header-only.

**Tech Stack:** bash, jq, python3, QML

**Spec:** docs/superpowers/specs/2026-12-22-simplify-pr-view-design.md

## Global Constraints

- `wt-status` never exits non-zero for a missing PR, worktree or network.
- Subcommands stay in sync in the dispatch, `usage()`, `help()`, `completions/_wt`.
- Bump the cache suffix to `.v4`.

## Review Focus

- herdr not running: `wt add` still finishes, `wt open herdr` says so and fails.
- Current activity is not a worktree: `wt open` refuses.
- Branch without a PR: the card shows the branch and links to "create PR".
- Main Chrome window inside the activity: `wt remove` leaves it open.
- Existing cloud card on the desktop: `wt dashboard` removes it.

### Task 1: PR-only card
**Files:** `wt-status`, `wt-cloud`, `plasmoid/.../main.qml`, `wt-tests.sh`
**Produces:** card `{title, subtitle, url, badge: {text, level}}`
- [x] Tests: open PR, merged PR, no PR; a live cloud session never changes the verdict. See them fail.
- [x] Drop agent, cloud and local detection from `wt-status`; `cmd_json` from `wt-cloud`; both bodies from the QML.
- [x] Run `./wt-tests.sh`, commit.

### Task 2: `wt open`, app windows, safe remove
**Files:** `wt`, `wt-activity-watch`, `kwin/.../main.js`, `completions/_wt`, `wt-tests.sh`
**Produces:** `open_herdr <name> <path>`, `open_t3 <path>`
- [x] Tests with stubs on PATH: space created, space selected, herdr down, wrong activity, T3 path, `wt add` opens exactly two `--app` windows. See them fail.
- [x] Implement; `wt dashboard` removes the cloud card.
- [x] Run `./wt-tests.sh`, commit.

### Task 3: docs and config
- [x] README, CLAUDE.md, `config.example`; `WT_CHROME_PROFILE="Profile 1"` in `~/.config/wt/config`.
