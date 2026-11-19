# english-coach

**Free English practice on the messages you already write.** If English is your second language
and you write to Claude in English every day, each message is practice. With the coach on, Claude
answers as usual, then adds a short note: one or two fixes from what you just wrote, wrong →
right, with a rule you can remember. Repeated mistakes go into a log, and when one pattern
comes back about five times, Claude offers a short drill.

It can also read English aloud with your computer's own voice: the corrected sentence after each
note, or any word or sentence you ask for.

**It is off until you turn it on.** Installing the plugin changes nothing.

Needs Python 3 (`python3` on the PATH): macOS and Linux have it; on Windows, install Python
from python.org, or the hooks fail on every message.

## Use

```
/english-coach on            start (creates the settings and the log)
/english-coach off           stop
/english-coach status        what is set now
/english-coach voice on      read each corrected sentence aloud
/english-coach say practise, practice     read words aloud now
/english-coach path ~/notes/english-log.md    keep the log somewhere else
/english-coach lang zh       explain the rules in Chinese (default: the language you otherwise write to Claude in)
```

The command may show up as `/eastgate:english-coach`; type the first letters and pick it.

A note looks like this:

> **English note:** "Why needs to set native language?" → "Why **do we** need to set **the**
> native language?" After why/what, put do + a subject first.
> 🔊 Why do we need to set the native language?

## How it works, and what it costs

- A `UserPromptSubmit` hook looks at each message. Only when the coach is on and the message is
  mostly English (at least four words, some of them common English words; code, URLs, paths and
  slash commands don't count) does it add one line to Claude's context. **Off, or a message in
  another language: nothing is added, so no tokens.**
  The check is a local script and takes about 40 ms.
- With voice on, a `Stop` hook reads the 🔊 lines of the reply aloud when Claude finishes. It runs
  on the computer where Claude Code runs; you won't hear it from a phone or a remote session.
- The skill's one-line description is loaded with the other skills at the start of a session,
  like every installed skill. To remove even that, disable the plugin.

## Files

Everything lives in `~/.claude/english-coach/`:

- `config.json`: on/off, log path, language, voice settings.
- `mistake-log.md`: one row per mistake pattern, with a count.

The log contains sentences you wrote. If you point it into a git repository, `on` and `path`
remind you that a public repository would make them public.

## Voice

| System | Engine | Notes |
|---|---|---|
| macOS | `say` | Best quality. Download a Premium or Siri English voice in System Settings → Accessibility → Spoken Content, then `/english-coach voice-name "<name>"`; `say -v '?'` lists voices |
| Linux | `spd-say`, `espeak-ng` or `espeak` | Install one of them; sounds more robotic |
| Windows | System.Speech via PowerShell | Built in |

No engine found: no sound, and the notes still work. `rate <words per minute>` sets the speed
(default 175; 140 is good for listening practice); on Linux `spd-say` and on Windows it is mapped
to the engine's own scale, so it is approximate. A new reply stops the previous reply's speech
instead of talking over it. If the computer-use alert is also on, its end line can overlap.

## Limits

- It corrects grammar a native reader would notice (tense, verb forms, articles, plurals,
  question word order). It doesn't rewrite your style.
- It skips pasted text, code, quotes and urgent messages.
- System voices are a pronunciation guide, not a course; brand names and jargon can come out wrong.
