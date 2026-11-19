# Reviewer brief

Fill in the five `<…>` parts and give the whole text to a fresh general-purpose agent.

---

Review a Claude Code skill for internal conflicts and wasted effort. Read-only: do not edit,
create or delete any file.

**Skill:** `<skill folder>`: its `SKILL.md`, every file under `references/` (a changelog only to
understand history, not as a source of rules), and its scripts (only to see what they actually
check).

**Outside sections the skill relies on:** `<file § section, one per line>`

**What changed recently:** `<one or two lines>`

**Map of the skill** (sizes, pointers and whether they exist, history share per file):

```
<output of skill_map.py>
```

The skill may say which file wins when two disagree (often "this file wins over a reference").
Old text often survives with strike-through or a dated note; that is fine and not a finding.

Find:

1. **Conflicts:** two places that, read today, tell the reader to do opposite things (one bans
   what another requires; numbers that disagree: budgets, lengths, counts, thresholds, order of
   steps, required wording).
2. **Stale and unmarked:** old instructions in a reference or rule file, not marked as replaced,
   that would mislead someone who reads only that file. The skill usually tells the reader to
   open the reference for the step they're on, so this matters.
3. **Broken pointers:** a file, section, script, flag or other skill named but not there. The map
   lists missing paths it could parse; still check sections, flags, other skills and bare file names.
   Read the map's **incoming references** too: a file elsewhere that still describes this skill the
   old way (another skill's route list, a script's error message, a repo index) misleads just as
   much as a stale line inside it. If the map shows **grep hits** for the changed rule, check every
   one of them against the current rule.
   If the map says the **description** is over 1024 characters, that is a finding: say which trigger
   phrases sit late in it.
4. **Script mismatch:** a script that enforces something different from what the text says
   (thresholds, what is checked, what is skipped), or text that promises a check no script runs.
5. **Efficiency:** where the skill costs more time or tokens than it needs to: the same rule kept
   in several files; references that are mostly history (give a rough share and line count);
   steps that make the reader re-read large files every time when a short table or a script
   would do; manual checks a script could do; scripts that exist but the skill never tells the
   reader to run; history inside `SKILL.md` that belongs in a changelog.

For findings 1–4 give: kind, both exact locations (`file:line`) with a short quote, and a one-line
fix. For 5 give: location, rough cost (lines, tokens or minutes) and a one-line fix, biggest saving
first.

Skip style nits. Don't report anything already clearly marked as replaced. Most severe first; at
most about 25 findings for 1–4 and 10 for 5. Report in `<language>`, as a compact list. Put a one-
paragraph summary at the top and a short list of what you checked and found fine at the end.
