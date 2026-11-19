---
name: english-coach
description: Opt-in English coaching for people who write to Claude in English as a second language. Turn it on or off, set where the mistake log lives, read words aloud, and write the short "English note" when the coach's hook reminds you. Use for /english-coach on|off|status|path|lang|voice|say, or when the user asks to check, correct or pronounce their English.
---

# English coach

People who write to Claude in English every day are already practising for free. A small fix
on a real message they just wrote teaches more than a generic lesson, as long as it stays small
and doesn't get in the way of the work.

The coach is **off until the user turns it on**. Most people install this plugin for other
skills; nobody should get notes they didn't ask for.

## How it runs

- **A hook decides when.** When the coach is on, a `UserPromptSubmit` hook checks each message.
  If it is mostly English (code, URLs, paths and slash commands don't count), it adds one line
  to your context starting with `[english-coach]`. That line is your cue; without it, you write
  no note. When the coach is off, the hook prints nothing, so it costs no tokens.
- **A script does the settings and the speech.** Everything below goes through
  `ec` in this skill's `scripts/` folder:
  `EC="${CLAUDE_PLUGIN_ROOT}/skills/learning/english-coach/scripts/ec"`.

## Commands (`/english-coach <args>`)

Run the matching `ec` command and pass on its output in one or two lines.

| The user says | Run |
|---|---|
| `on` / `off` | `$EC on` / `$EC off`. The first `on` creates the settings and the log |
| `status`, or nothing | `$EC status`, then ask in one line whether they want to change anything |
| `path <file>` | `$EC path <file>`: where the mistake log lives |
| `lang <code>` / `lang auto` | `$EC lang …`: the language for the short explanations. `auto` (default) = the language they otherwise write to you in; English if they only ever write English |
| `voice on` / `voice off` | `$EC voice on` or `$EC voice off`: read each corrected sentence aloud after your reply |
| `say <word or sentence>` | `$EC say '<text>'`, single-quoted (write `'` inside as `'\''`), or `printf '%s' "…" \| $EC say -` for text with quotes. Reads it aloud now. For two words that are easy to mix up, say them together: `$EC say 'practise, practice'` |
| `voice-name <name>`, `rate <wpm>` | `$EC voice-name …`, `$EC rate …` (macOS: `say -v '?'` lists voices) |

When `on` prints a note that the log sits inside a git repository, pass it on: if that repository
is public, the logged sentences will be public too. It's their call.

## The English note

When the `[english-coach]` line is there, end your reply with a short note. Do the task first,
in whatever language you would have answered in anyway; the note never replaces or delays the
answer.

```
**English note:** "the funds may permanently loss" → "the funds may be permanently **lost**".
loss = noun, lose / lost = verb.
```

- **One or two fixes at most**, the most useful first. If more are wrong, pick the ones that
  change meaning or that the log shows repeating. A list of ten teaches nothing.
- **Wrong → right, then a rule of five to ten words.** Bold the part that changed. Write the rule
  in the language from `lang` (with `auto`, the language the user uses with you when not
  writing English).
- **Skip the note** when the English is fine, when the text is pasted or quoted (an email, a log,
  someone else's words), when it is code, or when the message is urgent or upset. Say nothing
  about skipping. A message that mixes pasted text with the user's own lines: correct only
  their own lines.
- **One sentence = one fix.** If a sentence has a main mistake and a small one (a missing
  article next to a missing verb), fix both in the same wrong → right, count it as one fix,
  and log only the main pattern.
- **Fix the user's English, not their style.** Casual is fine; "ok do it" is fine. Fix what a
  native reader would notice as wrong: tense, verb forms, articles, singular and plural, word
  order in questions, a noun used as a verb.
- **With voice on**, put each corrected sentence on its own line starting with `🔊`, after the
  note: `🔊 The funds may be permanently lost.` Read the whole corrected sentence as a native
  speaker would say it, not only the changed words. A `Stop` hook reads those lines aloud on the
  user's computer when your reply ends (at most four lines). Only the corrected sentence, not the rule.

## The mistake log

The log path is in the hook line (and in `$EC status`). It is a Markdown table, one row per
pattern:

`| Wrong | Right | Rule | Count | Last seen |`

- Keep cells short: quote only the wrong part of the sentence, at most three examples per row
  (drop the oldest), and bold the changed part in Right. Last seen is `YYYY-MM-DD`.
- Write the Rule in the same language each time, so a repeat can be matched to its row; when a
  row's rule already says it, reuse that row rather than adding a near-duplicate.
- **Same pattern again:** add the new example to that row (`"…" / "…"`), raise Count, update
  Last seen. Same pattern means same rule (a missing verb, a missing article), not the same words.
- **New pattern:** add a row with Count 1.
- **When a row's Count reaches 5** (and again at 10), offer a short drill on that pattern in one
  line: five sentences to fix, or three to say aloud with `$EC say` to compare. Run it only if they
  say yes. Between those counts, don't offer again.
- If the file is missing, create it with that table header. Never log pasted text or code.

## Don't

- Don't write a note without the `[english-coach]` line, unless the user asks you to check their
  English. Then check it once, and mention in one line that `/english-coach on` makes it automatic.
- Don't correct messages in other languages, or the user's published copy (it's their text,
  not practice), unless they ask.
- Don't turn the coach on for the user, and don't nag about it.
