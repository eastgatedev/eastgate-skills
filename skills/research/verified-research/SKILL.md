---
name: verified-research
description: Research you can act on. Claude opens and reads every source a conclusion leans on (never a search snippet), follows each claim back to the source that owns it, optionally runs an independent Codex pass on the same question and compares the two, keeps the disagreements, and writes a dated note where the project keeps research. Use it whenever an answer will feed a decision or be relied on later — choosing a vendor, library, hosting plan or payment provider, market and competitor questions, pricing, regulations and tax rules, "is there evidence for X", checking a claim from a video, article or doc — and whenever the user says research, verify, fact-check, compare options, find out properly, 查一下, 做研究, 找资料, 核实, or "Codex 也跑一下", even when the question looks small, because a search summary is not a source. For a single fact you only need to read off one official page (an API signature, a CLI flag), just read that page; this skill is for answers someone will act on.
---

# Verified research

A search engine's summary is not a source. Summaries invent numbers, attach a finding to the wrong
paper, and blend a vendor's marketing with the facts. An answer the user will act on needs every
load-bearing claim checked against the page that owns it, and the places where sources disagree
written down rather than smoothed over.

What this skill adds over an ordinary "search and summarise":
- **Sources opened.** Every source a conclusion leans on is opened and read. A claim is followed
  back to the source that owns it: the vendor's own price page, the regulation's text, the paper,
  the source code, not a blog post about them.
- **An independent second reading, when it can change the answer.** Codex answers the same prompt,
  started from a scratch folder outside the repository and told to use web sources only, so it
  doesn't pick up the first pass's notes. Its sandbox is read-only, which stops writes, not reads:
  treat that independence as instructed, not enforced (see Privacy below).
- **Disagreements kept.** Between sources and between passes, in the note.
- **A dated note**, so the next person doesn't redo it and can see how much to trust it.

The rules come from real failures: a day of research that leaned on one model with unchecked
citations (the other pass then found a study that contradicted the conclusion, and a number the
search summary had pinned on the wrong paper), and a second pass that ran inside the repository,
read the first pass's draft, and so was not independent.

## 0. Read the project's research settings

Look for a `## Research` section in the project's `AGENTS.md` (or `CLAUDE.md`). It can set:
- where notes go and whether there is an index to update;
- where to look first for prior work;
- the Codex policy (when to spend a pass);
- the report language;
- domain rules (for example "tax rules: cite the official authority").

The project's section wins over the defaults here. With no such section:
- **Notes:** follow the convention the repository already has (`research/`, `docs/research/`,
  `notes/`). If there is none, use `docs/research/` and say where you put it.
- **Language:** the language the user is writing in.
- Mention once that a `## Research` section would let them set these.

## 1. Choose the passes

Say in one line, before starting, which passes run and why. If a Codex pass is in the plan, run
`scripts/codex_pass.py version` first (below), so the announcement is true: Codex installed or not.

- **Claude only.** The answer is something a primary source states directly and you can open it: a
  price page, a library's docs or changelog, an API reference, a regulation's text, one paper's
  abstract. A second model reading the same page adds cost, not independence. Still open it, quote
  it, and date it.
- **Claude + Codex.** The question needs a broad sweep or judgement: a market, a vendor landscape,
  contested evidence, "why does X happen". Use Codex's configured default model.
- **A model the user names** ("run astra too", "两个都跑"): only then pass `--model`. "Too" / 「也」
  / 「两个都」 means **in addition**: the default pass still runs, and the named model gets its own
  folder. Only "use astra instead" / 「只跑 astra」 replaces it. Pass the family word as the user
  said it (`--model astra`): the script turns it into the newest listed model of that family, so
  an older name remembered from notes never gets used. Bigger models cost several times more of
  the user's Codex allowance; you may suggest one in a line when a question looks contested, never
  run it unasked.

**The user's request wins over these defaults.** If they ask for Codex ("Codex 也跑一下") on a
question you'd have kept Claude-only, run it; say in one line if you think it adds little. If they
say Claude only, don't run Codex.

When unsure, start Claude-only and add the Codex pass if your own pass leaves a gap or a
disagreement it can't close.

**Codex is optional. Before any Codex pass, run `scripts/codex_pass.py version`.** It says whether
Codex is installed and whether it is the newest release (looked up at most once a day, then
cached). If it isn't installed, run the Claude-only pass and write "Codex not available" in the
note's Passes line; never skip a pass you announced without saying so. If `outdated` is true, tell
the user in one line, since an old CLI can't run newer models and silently stays a generation
behind, and offer to run the `upgrade` command it gives: upgrading their tools is their call. A
failed lookup never blocks the research. If they don't upgrade, still run the pass and add
"(Codex CLI <version>, outdated)" to the Passes line.

## 2. Look for prior work

Search the notes folder and the places the Research section names (for example
`grep -ril "<keyword>" docs/`). Read what you find. In the note, say what was already known, or
"nothing found". Don't redo last week's question unless something changed (a new price, a new
release), and say why if you do.

## 3. Write the prompt

In a scratch folder outside the repository (the session scratchpad,
`<scratch>/research/<slug>/prompt.md`). Give what another researcher would need:
- the question and today's date;
- what is already known, with numbers and where they came from;
- the sub-questions;
- named sources to check, if any;
- "separate PRIMARY sources (the owner's own pages, official data, the code) from SECONDARY
  (blogs, news, newsletters); flag anyone selling a course or service on the topic";
- "cite every claim with URL and date; say 'not found' rather than guess";
- if the user holds a view, state it and ask for the strongest evidence **for and against** it;
- "end with a short verdict and a confidence level".

**State as fact only what you have verified.** Put anything uncertain as a question, or the pass
spends its effort disproving your premise, or builds on it.

**Privacy.** The prompt leaves the machine when Codex runs. Describe the user only as they describe
themselves publicly; leave out private files, credentials, client names, internal plans and
anything the project marks private. And Codex reads web pages, which can carry instructions aimed at
it; its read-only shell can still read local files. So on a machine holding secrets in plain files,
prefer Claude-only, or run Codex where those files aren't readable. If the user asked for Codex
anyway, their request wins: run it, with a one-line warning that its shell can read local files.

## 4. Start the Codex pass in the background (if any)

```bash
S=<skill folder>/scripts/codex_pass.py
python3 $S version                   # installed and newest? (see step 1)
python3 $S quota                     # free: a usage lookup, not a model call
python3 $S model                     # optional: which model the next run will use
python3 $S models                    # optional: what --model can resolve to; `run` records both anyway
python3 $S run <dir>                 # the configured default model
python3 $S run <dir2> --model NAME   # only a model the user named (a family word like astra is enough);
                                     # its own folder, e.g. <dir>-astra, with a copy of prompt.md
                                     # (run overwrites codex.md); start both runs together
python3 $S run <dir> --at 14:20      # not before a given local time
python3 $S status <dir>
```

Start `run` in the background (the Bash tool's `run_in_background`); you are told when it ends.
Don't poll in the foreground.
- **Quota:** check it first and mention the weekly window when it is above about 80%. `run` waits
  for a reset by itself when a window is exhausted (`--no-wait` reports instead). Using a free
  "reset credit" is the user's decision, never yours.
- **Usage limit** (`status` gives the retry time): tell the user at once, carry on with your own
  pass, and offer `run <dir> --at <after the reset>`.
- **Model at capacity** is server-side: rerun a little later.
- **Stopping:** kill only the `codex exec` process you started.

## 5. Your own pass

For anything bigger than one or two pages, **run it in a background agent** (the Agent tool), so
the long page reads stay out of the main conversation and the user can keep working. Give the agent
the prompt from step 3 plus these rules, and ask it to return, for each finding: the claim, the URL,
the sentence quoted from the page, the page's date, and "opened" or "search result, not opened".
The quoted sentence is what lets you check its work without reopening every page. For one or two
pages, do it inline.

The rules, for you or the agent:
- **Read the source itself,** never a search tool's summary of it.
- **Follow each claim back to the source that owns it.** A price belongs to the vendor's price
  page, a rule to the regulator, a benchmark to the paper or repository that ran it. Secondary
  sources are fine for context; label them.
- **Company and vendor claims stay claims:** "states 50,000+ users, not verified".
- **Date everything that changes:** prices, limits, versions, rules ("as of <date>, from <page>").
- **PDFs:** extract the text (for example `uv run --with pypdf python -c "..."`) rather than skip.
- **403 or paywall:** try another copy (the author's site, an archive). If none opens, cite it as
  "search result, not opened".
- **Sources disagree:** keep both, say which you opened.

## 6. Compare (when Codex ran)

Read each Codex report in full, then (with two Codex models, across all three passes):
- **agree:** points all passes make, with the best opened source;
- **disagree:** each side's claim and which holds up when opened. **Open Codex's key citations
  yourself:** its citations can be wrong too. Note which ones you opened;
- **only some passes found it:** say which, keep it or not, and why;
- **verdict change:** whether the comparison moves the conclusion.

## 7. Write the note

`<notes folder>/<YYYY-MM-DD>-<slug>.md`:

```markdown
# <Question as a title>

**Date:** <YYYY-MM-DD> · **Passes:** <"Claude only (facts from the vendors' own pages)" | "Claude + Codex (<model>, <effort>)" | "Claude + Codex (<default model>, <effort>) + Codex (<named model>, <effort>)" (model and effort from each `codex.model.json`) | "Claude only; Codex not available" | "Claude only; Codex hit its usage limit, rerun at …">
**Question:** <one sentence>

## Short answer
<the verdict in 2–4 sentences, with a confidence level>

## What we already knew
<prior notes and numbers, or "nothing found">

## Findings
<each finding with an inline link to the opened source; primary or secondary; dated where it can change>

## Counterpoint
<the strongest case against the verdict>

## Disagreements and unverified claims
<each disagreement and each claim that could not be opened or verified>

## Codex comparison
<when Codex ran: agree / disagree / only one found / verdict change; which of its citations were opened>

## Sources
<every URL cited, marked opened or "search result, not opened">
```

Prompts, agent output and Codex output stay in the scratch folder; only the note goes into the
repository. Update the index if the project keeps one. Follow the project's commit rules.

## 8. Report

Lead with the answer, then the 4–7 findings that carry it, each with its source. Then what the
comparison changed and which passes are missing. End with the note's path.
