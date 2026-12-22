# wt: PR-only view, herdr/T3 hand-off, safe Chrome windows

Approved 2026-12-22.

## Why

Agents are watched in herdr and T3 Code. An activity is only used to switch
branches and to see which PR is there and its status. GitHub needs the
company-managed Chrome profile, which also holds the main window with many tabs.

## Behaviour

- **Chrome:** `wt add` opens two app windows (`--app`): the PR (else the branch,
  else the repo) and claude.ai (the branch's session, else `claude.ai/code`).
  `WT_URLS` is gone. Only those windows are pinned to the activity.
- **herdr:** `wt open herdr` selects the space named `<repo>: <branch>`, or
  creates it in the worktree. `wt add` runs it instead of opening wezterm.
  Switching activity selects the space if it exists.
- **T3 Code:** `wt open t3` opens the worktree as a project. Only on request, so
  T3 does not collect a project per branch.
- Both commands use the current activity. herdr and T3 windows are never tied to
  one activity.
- **Card:** PR title, `#number · repo`, status badge. Clicking opens the PR.
  Agent tracking and the cloud card go. `wt cloud` and the `wt list` cloud block stay.
- **`wt remove`:** leaves the herdr space, because closing it kills its agents. It
  never closes a normal Chrome window: that can be the main one.

## Approaches

| Option | Trade-off |
|---|---|
| Normal Chrome window, both tabs | Main tabs are lost when that window closes last (reproduced) |
| **App windows (picked)** | One page per window, but Chrome does not count them for restore |
| No browser, links only | No pinned PR window |

## Limits

- The "Remember Window Positions" KWin script moves new windows to the activity it
  last saw their class on. `wt` re-applies its pin for 3 seconds to win.
- If Chrome only has app windows open, opening the main window from there was not
  tested. The tabs did survive a later full restart.
- `wt-agent-state` stays until its hooks are removed from `~/.claude/settings.json`:
  deleting it first would make every hook fail.
