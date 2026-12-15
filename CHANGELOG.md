# Changelog

All notable changes to this collection. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[semantic versioning](https://semver.org) (see the README).

## [Unreleased]

## [0.3.0] - 2026-12-15

### Changed

- `skill-review`: step 5 sizes the behaviour test by the change. Text-only fixes get none (as
  before). A behaviour change in one skill gets old vs new on the same prompts plus one
  negative-control prompt (ordinary work the change must not touch). A large prune or rule rewrite
  gets a full ablation: the decision rule written down before any run, 2–3 replicates per arm,
  scripted checks first, then a blind judge from another vendor with the A/B order swapped, and a
  transcript check of which files each run really opened. Details in the new
  `references/behaviour-test.md`; the path without skill-creator still works, and the runs read
  neutral copies of each version. Ideas adapted from the eval playbook and the `no-prose` skill in
  poteto's pstack (MIT).

### Fixed

- `skill-review`: `skill_map.py` no longer counts a heading that merely contains "old" (such as
  "old vs new") as an old copy; "old" counts as a heading's first word or before rules, version,
  copy, text or wording.

## [0.2.0] - 2026-11-25

### Added

- `computer-use-alert`: also alerts for Orca's background computer use (`orca computer …`, run
  through Bash). A new `cu-alert hook-bash` (a `PreToolUse` hook on Bash) shows an amber frame naming
  the app (「Claude is working in CapCut in the background — please leave it open」) for acting
  `orca computer` commands, and stays silent for read-only ones and every other command. Orca doesn't
  take the pointer, so the old hook never fired. Red means hands off the Mac; amber means the Mac is
  yours, only leave that app open. Banner and spoken start and end lines in all 12 languages (the mode
  is kept in the state folder, so `stop` uses the right end line); a bundle ID is shown as the app's
  name; `CU_ALERT_COLOR_BG` sets the amber. Only the command is parsed (never the description or a
  quoted mention), any spacing or line continuation works, and a real computer-use call replaces an
  amber frame with the red one.
- `verified-research`: `codex_pass.py version` checks that the installed Codex CLI is the newest
  release (npm registry, else GitHub releases; looked up at most once a day and cached) and gives
  the upgrade command for the installer it came from (npm, Homebrew cask or formula). The skill runs
  it before every Codex pass, since an old CLI can't run newer models and silently stays a
  generation behind.
- `verified-research`: `--model` takes a family word (`--model astra`) and runs the newest model of
  that family the installed Codex lists, never an older name remembered from notes. New
  `codex_pass.py models` lists them (no model call). With no `model` pinned in the Codex config,
  `model` and `codex.model.json` now name Codex's own default instead of nothing.
- `verified-research`: "run astra too" / 「也」 means in addition to the default pass; the user's
  request wins over the pass defaults; with two Codex models the compare covers all three passes and
  the Passes line names each model and its reasoning effort (`--model` runs now record the config's
  effort). `--at` accepts the `3:05PM` form `status` reports and rolls a past time to tomorrow; a
  bad `--model` now fails before any wait.
  The skill runs `version` before announcing a Codex pass, says the user's explicit request for
  Codex wins over the plain-file-secrets advice (with a warning), and gives a named model its own
  folder with a copy of `prompt.md`.
- `skill-review`: `skill_map.py` now also reports the description's length (the spec caps it at
  1024 characters, and a listing can cut a long one, hiding late trigger phrases), **incoming
  references** (files in the repo and any `--also` sibling repo that name the skill: where a stale
  copy of a moved rule usually survives), and `--grep` hits for a changed rule's key phrase across
  all of them. Prose like `80/20` is no longer reported as a missing path.
- `english-coach`: opt-in English coaching, off by default. A `UserPromptSubmit` hook adds one
  reminder line only for mostly-English messages while the coach is on (nothing, and no tokens,
  when off or for other languages); needs Python 3; Claude ends its reply with one or two fixes and keeps a mistake log, offering a drill
  when a pattern reaches about five. Optional voice: a `Stop` hook reads the corrected sentences
  aloud with the system voice (`say`, `spd-say`/`espeak`, Windows System.Speech), and
  `/english-coach say <words>` reads anything on request. Settings in `~/.claude/english-coach/`.
- `skill-review`: a second reading of a skill after every change. A fresh read-only agent reviews
  the skill and the rule files it leans on for conflicts, stale rules not marked as replaced,
  broken pointers, scripts that disagree with the text, and wasted effort; Claude checks each
  finding and fixes only the real ones. `skill_map.py` maps the skill's files, the paths it points
  to and whether they exist, and how much of each reference is history. Project settings in a
  `## Skill review` section of `AGENTS.md`. Works with Anthropic's `skill-creator` plugin: fixes
  go through it, and a fix that changes behaviour gets its old-vs-new test on 2–3 prompts; without
  it installed, Claude makes the fixes directly and compares one prompt on both versions itself.

### Security

- `computer-use-alert`: the app name read from an `orca computer` command is reduced to letters,
  digits, spaces and `.+-_` (40 characters at most), and the notification fallback (no `swiftc`)
  passes its text to `osascript` as an argument instead of building AppleScript from it, so a
  crafted app name or `CU_ALERT_TEXT` can't run AppleScript.

### Fixed

- `computer-use-alert`: the preferred voice (Tingting for Simplified Chinese, Meijia, Samantha, …) is found again on newer macOS, which names voices like "Tingting (Chinese (China mainland))". The exact-name match missed it and the alert fell back to the first voice of the locale (Eddy, a male voice).

## [0.1.0] - 2026-11-13

### Added

- `computer-use-alert` (macOS): click-through red frame and banner on every monitor, chime and
  spoken line while Claude uses computer use; started by a `PreToolUse` hook on
  `mcp__computer-use__*`, cleared by the `Stop` and `SessionEnd` hooks, and by itself after
  `CU_ALERT_IDLE` seconds without a computer-use call. Redraws when monitors change. Settings
  for text, voice, sounds, colour, mute and disable. Troubleshooting notes for computer use.
- Languages for `computer-use-alert`: follows the Mac's language with a matching `say` voice;
  built in en, zh-Hans, zh-Hant, ja, ko, es, fr, de, pt, it, ms, id; other languages fall back
  to English, and speech falls back to English when no voice for the language is installed.
  `CU_ALERT_LANG` overrides; `cu-alert lang` shows what will be used.
- `verified-research`: research with every load-bearing source opened and each claim followed to
  the page that owns it; Claude's reading runs in a background agent; an optional independent Codex
  pass (read-only sandbox, started from a scratch folder, web sources only, non-research tools
  switched off; on the model your Codex config sets, or one you name) compared against it;
  disagreements kept; a dated note where the project's `## Research` section (or the repo's
  convention) says. `codex_pass.py` checks Codex, reads the free quota, runs and reports on the
  pass. The read-only sandbox blocks writes, not reads: see the skill's Privacy notes.

[Unreleased]: https://github.com/eastgatedev/eastgate-skills/compare/eastgate--v0.3.0...HEAD
[0.3.0]: https://github.com/eastgatedev/eastgate-skills/compare/eastgate--v0.2.0...eastgate--v0.3.0
[0.2.0]: https://github.com/eastgatedev/eastgate-skills/releases/tag/eastgate--v0.2.0
