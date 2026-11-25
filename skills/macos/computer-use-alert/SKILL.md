---
name: computer-use-alert
description: macOS only. Shows the person at the Mac that Claude is driving the screen with computer use — a click-through red frame and banner on every monitor, a chime and a spoken line at start and end — and, with an amber frame naming the app, a chime and a spoken line, when Claude drives an app in the background through Orca's `orca computer`. The plugin's hooks do this automatically; use this skill when you are about to use computer use for a longer or multi-step job (announce it first), when the user asks to test, mute, change the voice/text/colour, or turn off the alert, when the frame is stuck on screen, or when computer use fails with "CU display unavailable", clicks that "would land on" an app you can't see, or a lock held by another session.
---

# Computer-use alert (macOS)

Computer use moves the user's real pointer and types on their real keyboard. If they touch
the mouse while you work, your clicks land in the wrong place and theirs do too. The alert
makes it obvious, even when they aren't looking at the screen: a red frame and banner on
every monitor, a chime, and a spoken line.

## What happens by itself

The plugin's hooks call `scripts/cu-alert` (in this skill's folder):
- **Before every computer-use tool call** (`mcp__computer-use__*`): `beat`. The first one
  starts the alert (frame + chime + "Claude is using the computer"); later ones only refresh
  the idle timer, silently.
- **When your turn ends** (`Stop`) and when the session ends: `stop` — frame gone, end chime,
  "Claude is done with the computer". It does nothing if no alert was showing.
- **Orca's background computer use** (`orca computer click|type-text|launch-app|…`, run through
  Bash): an amber frame, a chime and its own spoken lines, and a different banner, 「Claude is working in <app> in the background — please
  leave it open」, naming the app. Orca doesn't take the pointer, but the person can still close or
  change that app mid-job, which is what the alert prevents. Read-only commands (`get-app-state`,
  `list-apps`, `wait`) stay silent. Still say in chat what you are about to open before you start.
- **Safety net:** the frame removes itself after `CU_ALERT_IDLE` seconds (default 180) with
  no computer-use or acting `orca computer` call, so a crashed session never leaves it on screen.

The frame ignores the mouse and never takes focus, so your clicks and the user's pass
through it. It is hidden from computer-use screenshots, so it never confuses what you see.

So in normal use you don't run anything. Two habits still help the user:
- **Say it in chat before a long job** ("I'll use your screen for about two minutes").
  The sound tells them it started; the chat tells them how long.
- **Don't end your turn in the middle of a job** if you can avoid it: ending the turn clears
  the frame, which tells the user they may use the computer again.

## Commands

`CU=${CLAUDE_PLUGIN_ROOT}/skills/macos/computer-use-alert/scripts/cu-alert` (the same path the hooks use).

| Command | Does |
|---|---|
| `$CU test` | shows it for 5 s with both sounds: the quickest way to check sound and screens |
| `$CU start` / `$CU stop` | manual control, e.g. to cover a non-computer-use step that also takes the screen |
| `$CU status` | `on` / `off` |
| `$CU lang` | the language, voice and lines that will be used |
| `$CU build` | recompiles the overlay (done automatically on first use; needs `swiftc`) |

The banner and the spoken lines follow the Mac's language (12 built in, English otherwise),
with a voice for that language; `$CU lang` shows what will be used. `CU_ALERT_LANG` picks a
language by hand.

Settings are environment variables (`CU_ALERT_LANG`, `CU_ALERT_TEXT`, `CU_ALERT_SAY_START`, `CU_ALERT_SAY_END`,
`CU_ALERT_VOICE`, `CU_ALERT_COLOR`, `CU_ALERT_IDLE`, `CU_ALERT_MUTE`, `CU_ALERT_DISABLE`); the
full list is at the top of `scripts/cu-alert` and in the README. To change them for good, put
them in the `env` block of `~/.claude/settings.json`; hooks inherit it. Example: `CU_ALERT_LANG=zh-Hans` for Mandarin on a Mac set to English.

## When computer use itself misbehaves

These come from real sessions; check them before retrying the same action.

- **"Click … would land on <app>" for an app you can't see.** A window manager or utility
  (Grid, Rectangle-style tools, screen dimmers) has an invisible window over the target.
  Quit that app properly (`osascript -e 'tell application "<App>" to quit'`), do the job,
  and reopen it afterwards (`open -a "<App>"`) — tell the user you did both.
- **"CU display unavailable" on every screenshot.** Usually a monitor was connected or
  removed after the session started; that session doesn't recover. Stop and ask the user to
  restart the Claude Code session. A session that started with all monitors connected works
  with several screens (`switch_display` lists them by name).
- **Another session can't get computer use** ("held by another session"). Only one session
  per Mac can drive the screen. Close the session that last used it (including a stuck one).
- **Quitting an app returns "User cancelled (-128)"** but the app still quits: check the
  process (`pgrep -x <App>`), not the exit code. Some apps take minutes to quit (cloud sync);
  wait for the process to exit, never kill it.
- **The frame is stuck** after a crash: `$CU stop`, or it clears itself after the idle time.

## Not covered

Windows and Linux: the script exits silently there. Claude Desktop's background computer
use (macOS 15+) doesn't take over the pointer, so the alert matters less there, but it still
shows and does no harm.
