# skill-review

**A second reading of your skills after every change.** Skills that you use every day get edited
one rule at a time. The new rule lands in one place; older text about the same thing stays in a
reference file, a template or a project rule file; and sooner or later two instructions pull in
opposite directions. Claude then follows whichever file it opened first.

This skill re-reads a skill end to end with a fresh agent that didn't make the changes, and reports:

- **Conflicts:** two places that tell Claude to do opposite things today.
- **Stale rules not marked as replaced**, which mislead anyone who reads only that file.
- **Broken pointers:** files, sections, scripts or flags that are named but not there.
- **Scripts that check something different** from what the text says.
- **Wasted effort:** the same rule kept in several places, references that are mostly history,
  manual checks a script could do.

Claude then opens every finding itself, fixes only the real ones, and tells you what changed and
what it left alone. It runs by itself after any skill change, so you don't have to remember to ask.

## Works with skill-creator

skill-review reads a skill's text; Anthropic's [`skill-creator`](https://github.com/anthropics/claude-plugins-official)
plugin tests how the skill behaves (runs it on real prompts, compares the new version with the old
one, shows the results in a viewer). They catch different problems, so skill-review uses
skill-creator instead of rebuilding it:

- the fixes are made through skill-creator, with a snapshot of the skill taken first;
- the behaviour test is sized by the change. Text-only fixes skip it. A behaviour change in one
  skill gets skill-creator's old-vs-new comparison on 1–3 prompts that hit the change, plus one
  negative-control prompt (ordinary work the change must not touch). A large prune or rule rewrite
  gets a full ablation: the decision rule written down before any run, 2–3 runs per arm (an arm per bundled cut),
  scripted checks first, then a blind judge from another vendor with the order swapped, and a check
  of which files each run really opened. Claude asks before that one, since it is many runs and the judge sends outputs to another vendor. The
  experiment ideas are adapted from poteto's pstack (MIT).

**Without skill-creator installed** nothing breaks. Claude makes the fixes directly and, for a
behaviour fix, runs the same prompts (control included) against the old and the new version in fresh
agents and compares them itself; a large prune still gets the full ablation. It mentions once that installing skill-creator adds the full test. Recommended:
`/plugin install skill-creator@claude-plugins-official`.

## Install

Comes with the `eastgate` plugin (see the [main README](../README.md#install)). Needs Python 3 for
the map script. Recommended alongside: the `skill-creator` plugin (above).

## Use

It runs after Claude changes a skill. You can also ask: "review the deploy skill",
"check if the skill and the rules disagree", "make this skill more efficient", "检查一下这个 skill
有没有冲突".

## Project settings

Add a `## Skill review` section to your `AGENTS.md` (or `CLAUDE.md`):

```markdown
## Skill review

Use the skill-review skill after every skill change, before reporting it done.

- **Skills live in:** `skills/`.
- **Rule files skills lean on:** `profiles/*.md`, `docs/style-guide.md`.
- **How to change a skill:** only through the skill-creator skill, one invocation per skill.
- **Behaviour test after fixes:** sized by the change (default) / always at least old vs new / never.
- **Report language:** English.
```

## What the map script does

`scripts/skill_map.py <skill-folder> [--root <repo-root>] [--also <repo> ...] [--grep "<phrase>" ...] [--json]` lists the skill's files with sizes, every path the skill
points to (in backticks, links and code blocks) and whether it exists, and a rough share of each reference that is history (struck-
through lines, dated change notes, sections marked as old copies). The reviewer gets this map
so it doesn't spend time finding missing files. The history share is a heuristic: it shows where
history piles up, not an exact figure. It also reports the description's length, files outside the
skill that name it, and with `--grep` every line that holds a phrase from the change.

## Limits

- It reviews the skill, not what the skill produces.
- It doesn't rebuild skill-creator's test loop; it sizes the test and adds the controls (above).
- It never commits, and it asks you before a large reshuffle (moving history out of several files)
  or when two rules both trace back to a decision you made.
