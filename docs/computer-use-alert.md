# computer-use-alert

**Know when Claude is driving your Mac.** While [Claude Code](https://claude.com/claude-code)
uses computer use, this skill puts a red frame and a banner on every monitor, plays a chime
and says a line out loud. When Claude finishes, the frame disappears with a second chime.

Computer use moves your real pointer and types on your real keyboard. If you grab the mouse
in the middle, both of you click in the wrong place. With the alert you know to wait, even
when you are looking away from the screen.

- **Automatic.** Starts on Claude's first computer-use action, clears when Claude's turn
  ends. No commands to remember.
- **Orca's background control too.** When Claude drives an app through Orca's `orca computer` (in the
  background, without your pointer), the frame turns amber and names the app, with a chime and its own spoken line: Claude is working in it,
  so leave it open. Commands that only read the app stay silent.
- **Doesn't get in the way.** The overlay is click-through and never takes focus, so Claude's
  clicks (and yours) pass straight through. It is also hidden from Claude's screenshots.
- **Every screen.** One frame per monitor, redrawn when you plug a monitor in or out.
- **Can't get stuck.** It removes itself after 3 minutes without a computer-use or Orca action.
- **Your language.** Follows your Mac's language, with a matching voice. Built in: English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Italiano, Bahasa Melayu, Bahasa Indonesia; anything else falls back to English. Every line and the voice can also be set by hand.

macOS only. On other systems it does nothing.

## Install

In Claude Code:

Comes with the `eastgate` plugin (see the [main README](../README.md#install)).

Restart Claude Code, then try it from a terminal:

```bash
~/.claude/plugins/cache/eastgatedev/eastgate/*/skills/macos/computer-use-alert/scripts/cu-alert test
```

You should see a red frame on every screen for 5 seconds and hear two chimes and two lines.

**Requirements:** macOS 13 or later and the Xcode Command Line Tools (`xcode-select --install`)
— the overlay is a small Swift program compiled on first use (about 5 seconds). Without
`swiftc` you still get the sounds plus a regular macOS notification.

## How it works

| When | Hook | What happens |
|---|---|---|
| Before each computer-use tool call (`mcp__computer-use__*`) | `PreToolUse` | first call: frame + chime + start line; later calls: refresh the idle timer, silently |
| Before each Bash call | `PreToolUse` (`cu-alert hook-bash`) | only for an acting `orca computer` command: amber frame naming the app + chime + its own spoken line; anything else returns at once |
| Claude's turn ends | `Stop` | frame removed, end chime + end line (only if it was showing) |
| Session ends | `SessionEnd` | same as above |
| No computer-use or acting `orca computer` call for `CU_ALERT_IDLE` seconds | (overlay itself) | frame removes itself |

The overlay is an `NSPanel` per screen with `ignoresMouseEvents`, a non-activating style and
screen-saver level. Sounds and voice run detached, so a hook never slows Claude down.

## Language

The banner and the spoken lines follow the first language in **System Settings → General →
Language & Region**, and the voice is the Mac's voice for that language (for example Tingting
for 简体中文, Meijia for 繁體中文, Kyoko for 日本語). If your Mac has no voice installed for the
language, the banner stays in your language and the spoken lines switch to English. To pick a
language yourself, set `CU_ALERT_LANG`; to check what will be used:

```bash
skills/macos/computer-use-alert/scripts/cu-alert lang
```

Missing your language? Add three lines to `strings_for`, three to `strings_bg_for` (Orca's background mode) and a voice to `voice_for` in
`scripts/cu-alert`, and send a pull request.

## Settings

Set these in the `env` block of `~/.claude/settings.json` (hooks inherit it), or export them
before starting Claude Code.

| Variable | Default | |
|---|---|---|
| `CU_ALERT_LANG` | your Mac's language | `en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `es`, `fr`, `de`, `pt`, `it`, `ms`, `id` (any tag works: `zh-TW`, `pt-BR`) |
| `CU_ALERT_TEXT` | the language's built-in line | banner text |
| `CU_ALERT_SAY_START` | the language's built-in line | spoken at start (empty = no voice) |
| `CU_ALERT_SAY_END` | the language's built-in line | spoken at the end |
| `CU_ALERT_VOICE` | a voice for the language | any `say -v '?'` voice |
| `CU_ALERT_SOUND_START` | `/System/Library/Sounds/Glass.aiff` | chime at start |
| `CU_ALERT_SOUND_END` | `/System/Library/Sounds/Hero.aiff` | chime at the end |
| `CU_ALERT_COLOR` | `#FF3B30` | frame and banner colour |
| `CU_ALERT_COLOR_BG` | `#FF9500` | frame colour for Orca's background mode |
| `CU_ALERT_IDLE` | `180` | seconds without a computer-use or acting `orca computer` call before the frame clears itself |
| `CU_ALERT_MUTE` | `0` | `1` = no sound and no voice |
| `CU_ALERT_DISABLE` | `0` | `1` = this skill does nothing |

Example: Mandarin even though the Mac is set to English:

```json
{
  "env": {
    "CU_ALERT_LANG": "zh-Hans"
  }
}
```

## Commands

`skills/macos/computer-use-alert/scripts/cu-alert test | start | stop | status | lang | build`

## Troubleshooting computer use

The skill itself carries notes from real sessions. The short version:

- **A click "would land on" an app you can't see:** a window manager (for example Grid) has an
  invisible window on top. Quit it for the job and reopen it afterwards.
- **"CU display unavailable":** a monitor was plugged in after the session started. Restart
  the Claude Code session.
- **Computer use is "held by another session":** only one session per Mac can drive the
  screen. Close the other one.

## Uninstall

Set `CU_ALERT_DISABLE=1` to switch only this skill off, or uninstall the whole plugin
(`/plugin uninstall eastgate@eastgatedev`). Then `rm -rf ~/Library/Caches/claude-computer-use-alert`.

## License

[MIT](../LICENSE)
