---
name: skill-review
description: Review a Claude Code skill after any change: a fresh read-only agent checks it, the rule files it leans on and the files elsewhere that mention it, for conflicting instructions, stale rules not marked as replaced, broken pointers, scripts that disagree with the text, an over-long description, and wasted effort (one rule kept in many places, references that are mostly history). You then check every finding, fix only the real ones, and size any behaviour test by the change, run through skill-creator when installed. Use it after ANY change to a skill, before reporting the change as done, without being asked; and whenever the user says "review the skill", "check for conflicts", "do the skill and the rules disagree", "is this skill still consistent", "make the skill more efficient", 检查 skill, 有没有冲突, 打架, or names a skill and asks whether it still holds together. Also use it when two instructions seem to pull against each other mid-task.
---

# Skill review

Skills that are used every day get changed one rule at a time. Each change lands in one place,
while older text about the same thing survives in a reference file, a template, a project rule
file, or a script. Nobody re-reads all of it after every edit, so two instructions end up pulling
opposite ways, and whoever runs the skill follows whichever file it opened first.

This skill is the re-read: a fresh agent that did not make the changes reads everything, reports
what disagrees or is wasted, and you fix what is real. It is meant to run after every skill
change, so the user never has to ask for it.

It works alongside the **skill-creator** skill (Anthropic's official `skill-creator` plugin), not
instead of it. The two catch different failures:
- **skill-review reads the text.** Two files that disagree, a stale rule, a missing file: a test
  run only finds these if one of its prompts happens to step on them.
- **skill-creator tests the behaviour.** It runs the skill on real prompts, compares the new
  version with the old one, and grades the outputs. Reading can't tell you whether a changed step
  still produces good work.

So when skill-creator is installed, the fixes below go through it and its old-vs-new comparison
runs the behaviour test; don't rebuild that loop here. Step 5 sizes the test by the change and has
a lighter path for when skill-creator isn't installed.

## 0. Read the project's settings

Look for a `## Skill review` section in the project's `AGENTS.md` (or `CLAUDE.md`). It can set:
- where the project's skills live;
- rule files skills lean on that a reviewer should also read (style guides, product or domain profiles, team conventions);
- how a skill may be changed (for example "edit skills only through the skill-creator skill");
- the behaviour test after fixes (default: sized by the change, see step 5; or always at least
  an old-vs-new run, or never);
- whether to run automatically after every skill change (default: yes);
- the report language.

With no such section: skills are the folders that hold a `SKILL.md`, rule files are whatever the
skill points to, changes follow the project's usual process, the review runs after every skill
change, and the report is in the language the user writes in. Mention once that a
`## Skill review` section would let them set these.

## 1. Map what to read

```bash
python3 <this skill>/scripts/skill_map.py <skill-folder> [--root <repo-root>] \
    [--also <sibling-repo> ...] [--grep "<key phrase of the change>" ...]
```

It lists:
- **the skill's own files** with their sizes, and a rough share of each reference that is history
  (struck-through text, dated "changed" notes, sections headed as old copies);
- **outgoing pointers:** every file or path the skill points to (backticks, links, code blocks)
  and whether it exists. Missing paths are broken pointers already. It can't judge sections,
  flags or bare file names, so the reviewer still checks those;
- **the description's length.** The Agent Skills spec caps it at 1024 characters, and a skill
  listing can cut a long one, so trigger phrases late in it may never be seen. Over the limit is a
  finding by itself;
- **incoming references:** files outside the skill, in `--root` and every `--also` folder, that
  name it. When a rule moves out of a skill or a skill changes scope, the stale copy is usually in
  another skill, a script's error message, or a sibling repo nobody opened;
- **with `--grep`:** every line that contains the changed rule's key phrase, across the skill and
  those folders. A rule restated in eight places drifts in some of them after each change.

Pass `--also` for any sibling repo the skill works with, and `--grep` with one or two phrases
from the change you just made. From the map, pick the outside sections the skill relies on, and
the incoming references that restate or route to it. Name sections, not whole files: the
reviewer reads what you list.

## 2. Hand it to a fresh reviewer

Spawn one general-purpose agent with the brief in `references/reviewer-brief.md`, filled in with:
the skill folder, the map's output (including its incoming references and grep hits), the outside
sections, one or two lines on what changed recently (new rules are where old text most often
disagrees), and the report language (step 0).

Don't tell it which findings you expect or what you think is fine. A fresh reader is useful
precisely because it doesn't share your assumptions. It only reads; it never edits. Run it in
the background and carry on with work that doesn't depend on it.

## 3. Check every finding yourself

The report is a list of claims, written with the same confidence whether right or wrong. For each
one, open both locations and sort it:
- **Real:** the two places tell the reader different things today; the pointer is broken; the
  script checks something else.
- **Already handled:** the old text is clearly marked as replaced (strike-through, or a dated note
  pointing to the current rule), or the two rules cover different situations.
- **Not worth it:** an efficiency item whose saving is smaller than the risk of moving text.

Never fix a finding you haven't opened.

## 4. Fix the real ones

- **Snapshot first, always:** `cp -r <skill> <scratch>/<skill>-snapshot` before the first edit, so
  step 5 has an old version to compare with, whether or not skill-creator is installed.
- **Make the fixes through skill-creator** when it is installed (any skill in your list named
  `skill-creator`, with or without a plugin prefix: `skill-creator:skill-creator`,
  `anthropic-skills:skill-creator`, …): invoke it once per skill you are changing, before editing.
  The project's settings win if they say otherwise.
- **When a script and its text disagree,** the side that matches the user's most recent decision
  wins (a dated rule, a changelog entry); if neither does, ask before changing either.
- Fix at the single source of truth and point to it from elsewhere. Don't copy the rule into a
  third place.
- When old text explains why a rule exists, mark it replaced (strike-through plus a dated note)
  or move it to a changelog. Keep the main `SKILL.md` to current rules.
- When a rule keeps getting broken and the check is mechanical, prefer a script check over one
  more sentence: a sentence can be skipped and nothing fails; a check fails.
- After fixing, run the skill's own scripts once on real input, and on a deliberately broken copy
  if you changed a check.
- If two rules both trace back to something the user decided, don't pick one yourself: ask which
  wins.
- If the fixes are many (moving history out of several references, merging duplicated rules),
  report first and ask before the large reshuffle.

## 5. Test the behaviour when a fix changed it

Size the test by the change; the table and the steps for each level are in
`references/behaviour-test.md`:
- **Text only** (one pointer, one duplicate, one stale line): no behaviour test; the scripts
  from step 4 are enough.
- **Behaviour change** in one or a few skills: old vs new on the same prompts, plus one
  negative-control prompt.
- **Large prune or rule rewrite**, including duplicates or history removed across several files:
  a full ablation. Ask before starting; it is many runs, and its judge sends outputs to another
  vendor.

`diff -ru <snapshot> <skill>` shows how much moved, if the level isn't obvious. The runs read
neutral copies of each version, never the snapshot's own path (see the reference).

With skill-creator, its comparison runs the old-vs-new runs (the control is one more prompt in
it, results in its viewer); the reference says what you add on top. Report (step 6) once you have
read the outputs, and at level 3 applied the decision rule; the user's comments in the viewer
come back through skill-creator's own loop.

**Keep test runs harmless.** Each run gets: "read `<path>/SKILL.md` and follow it; write outputs only
to `<scratch>/<run>/`; no commits, posts, uploads or edits outside that folder." A skill that only
makes sense against real external systems gets a dry-run prompt instead.

**Without skill-creator**, nothing breaks; you do a lighter version:
- make the fixes directly, following the project's usual process;
- run each test prompt in fresh subagents, one per version (neutral copies), with the
  harmless-run prompt above, and compare the outputs yourself, side by side; a large prune still
  follows the reference's ablation steps;
- say once in the report that installing the `skill-creator` plugin adds the full old-vs-new test
  with a viewer, and don't repeat it on later runs in the same session.

## 6. Report

Short, in the user's language:
- how many findings, how many were real, what you fixed and where;
- what you left alone and why, one line each;
- any decision that belongs to the user;
- what you tested: scripts on real input and on a broken copy, and the behaviour test at the
  level you chose, with the reference's report items (or why none was needed).

Don't paste the reviewer's full report.

## What it doesn't do

- It doesn't review what a skill produces (an article, a script, code). Only the skill itself.
- It doesn't rebuild skill-creator's test loop; step 5 only decides how big the test is and adds
  the controls (a negative-control prompt, replicates, a blind judge) that loop doesn't have.
- It doesn't commit.
- It runs once per change; its own fixes don't trigger another review. The user can always ask again.
