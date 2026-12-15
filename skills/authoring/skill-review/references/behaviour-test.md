# Behaviour test, sized by the change

Step 5 of `SKILL.md` points here. The test should cost about as much as the change could break:
nothing for a text-only fix, a short old-vs-new run for one changed rule, a planned experiment
when many rules move at once.

The experiment ideas (a fixed decision rule, a control prompt, replicates, a blind judge from
another vendor, reading transcripts instead of trusting reports) are adapted from the eval
playbook and the `no-prose` skill in poteto's pstack (MIT licence). The wording and the levels
here are ours.

## Pick the level

| Level | When | Test |
|---|---|---|
| 1. Text only | A pointer fixed, history moved out of one place, a duplicate replaced by a pointer, a stale line marked. The skill does the same thing as before. | None. Running the skill's scripts (step 4) is enough. |
| 2. Behaviour change | A step, an order, a threshold, a required wording or a script's check changed, in one or a few skills (each skill gets its own runs). | Old vs new on the same prompts, plus one negative-control prompt. |
| 3. Large prune or rule rewrite | Many rules cut or merged, duplicates or history removed across several files, a reference removed, a section rewritten, or a large share of the text gone. | Full ablation: fixed decision rule, 2–3 replicates per arm, scripted checks, blind judge, transcript check. |

When unsure between two levels, take the higher one; `diff -ru <snapshot> <skill>` shows how
much moved. A cut that "only removes duplicates" across several files is level 3: the question it
must answer is whether the removed text was doing work.

## Rules for every run (levels 2 and 3)

- **Harmless:** each run gets the harmless-run prompt from `SKILL.md` step 5, plus its task.
- **Organic prompts:** write what a user would actually type. Don't name what is being measured.
- **Nothing that tips off the run.** Don't tell a run another version exists. Keep words like
  test, eval, baseline, compare, judge, score or benchmark out of its prompt and out of the
  folder names it sees: copy each version into a neutral folder (for example `<scratch>/a/<skill>/`
  and `<scratch>/b/<skill>/`) and keep the key to which is which in a note the runs never read.
  Runs list their parent folder, so give each arm and its outputs a separate parent (for
  example `<scratch>/runs-1/`, `<scratch>/runs-2/`) rather than siblings a run can see.
  At level 2 this is good practice; at level 3 it is required.
- **Don't ask a run what it followed.** A list of "rules I applied" reflects the question, not the
  work. Judge from the output and, at level 3, from the transcript.

## Level 2: old vs new, plus a control

1. **Prompts that hit the change:** 1–3 realistic prompts, each landing on a changed rule.
2. **One negative-control prompt:** ordinary work for the same skill that the change should not
   touch (a nearby task, or the skill's most common use). It catches a new rule that fires where it
   shouldn't, extra steps, or output that just got longer.
3. Run each prompt once on the snapshot and once on the new version.
4. **Read the pairs yourself.** On the change prompts, the new rule should show and nothing near
   it should break. On the control, the two outputs should match in substance, length and steps.
   A visible difference on the control is a finding to confirm, even if the new output looks
   fine: one run can be noise, so run the control once more on each version before calling it.

With skill-creator, the control is one more prompt in its comparison (the `evals.json` in its workspace),
graded and shown in its viewer like the others.

## Level 3: ablation

This is many runs (arms × prompts × replicates, plus judging). Say the count, and that the
judge sends outputs to another vendor's model, and ask the user before starting.

With skill-creator, it runs the arms and replicates and shows them in its viewer; you add the
written plan, the scripted checks it doesn't have, the other-vendor judge, the transcript check
and the decision.

**1. Write the plan down, then run.** Before any run, save a short plan in the scratch folder:
- the arms: the snapshot and the new version. When several independent cuts are bundled, add an
  arm per cut that keeps only that cut, so a cut that hurts can't hide behind the others;
- 1–3 prompts that exercise the cut or rewritten rules, plus the negative control from level 2;
- the scripted checks and, if a judge is needed, a 3–5 point rubric for what scripts can't decide;
- **the decision rule**, for example: "keep the cut unless the new arm fails a scripted check the
  old arm passes in most replicates, or the judge prefers the old arm in both orders". For a prune,
  say that a tie keeps the shorter text.

Don't change the plan after seeing results. If the plan was wrong, say so in the report and run
again with a new plan; don't reinterpret the old runs.

**2. Run 2–3 replicates per arm and prompt,** each a fresh agent with the same prompt. Models
vary from run to run; one run per arm can't tell a real difference from noise. Report the spread,
and call a difference that stays inside it inconclusive.

**3. Grade with scripts first.** Anything checkable by code: files created, a required section
present, a forbidden command absent, the output passing the skill's own script. If the scripts
decide the outcome, stop there.

**4. Then a blind judge from another vendor,** for what the rubric covers. Another vendor's model
doesn't share Claude's taste for Claude-written text (for example the Codex CLI, if installed).
The judge sees outputs as A and B only, with version names, folder names and run notes stripped.
Judge every pair twice with the order swapped; a pair whose winner flips with the order is a tie.
Check whether the winner is just the longer output. With no other vendor available, use a fresh
Claude agent with the same blinding and say in the report that the judge was not independent.

**5. Check the transcripts, not the reports.** For each run, read its transcript and list the
files it really opened (Read calls, `cat`, `sed`, …). Files merely mentioned in the prompt don't
count. Confirm that each arm opened its own version and the parts under test, and that no run read
the other arm's folder, the snapshot, git history or another run's output. In Claude Code the
transcripts are JSONL files under `~/.claude/projects/`; read only this project's folder, never
other projects'. A run that broke the setup still counts in the totals; report it, then any view
without it.

**6. Read every output yourself** and compare with the judge. If you disagree, the rubric is
unclear or the judge is biased; say which you think it is.

**7. Apply the rule.** Keep or revert each cut by the decision rule, even when you would have
liked the other answer. When the same failure shows up across replicates and is mechanical, turn
it into a script check rather than more text (step 4 of `SKILL.md`).

## Without skill-creator

Level 3 works the same with plain subagents (one per run, as `SKILL.md` step 5 says). With no
viewer, put the results in the report as a short table: arm, prompt, checks passed per replicate,
judge verdict per order, files opened.

## Report

Add to step 6's report: the level and why, the plan (or a pointer to it) for level 3, results
per arm with spread, the control's result, the judge's verdict in both orders, any run that read
what it shouldn't, and the decision the rule gave.
