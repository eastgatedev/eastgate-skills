# verified-research

**Research you can act on, not a search summary.** When an answer will feed a decision (which
vendor, which library, what a rule says, whether the evidence supports a claim), this skill makes
Claude open and read every source the conclusion leans on, follow each claim back to the page that
owns it, keep the places where sources disagree, and write a dated note in your repository.

Optionally, it also asks [Codex](https://github.com/openai/codex) the same question, started from a
folder outside your repository and told to use web sources only, and compares the two readings: an
independent second opinion that doesn't pick up the first one's draft.

- **Sources opened, not summarised.** Search summaries invent numbers and attach findings to the
  wrong paper. Each finding in the note links the page it came from, with the date for anything
  that changes (prices, limits, versions).
- **Disagreements kept.** Between sources and between passes, written down.
- **Spends your Codex allowance only when it can change the answer.** A price on a vendor's page
  is Claude-only; a market sweep or contested evidence gets the Codex pass. Uses the model your
  Codex config sets; another model only when you name one.
- **Doesn't flood your conversation.** Claude's own reading runs in a background agent; you get
  the findings and the note.
- **Fits your repository.** Notes go where your project keeps research, or where you tell it.

Works without Codex: then it runs Claude's pass only and says so in the note.

## Install

Comes with the `eastgate` plugin (see the [main README](../README.md#install)). Optional: the
[Codex CLI](https://github.com/openai/codex), logged in, for the second pass.

## Use

Ask in plain words: "research which payment provider fits a small café in Malaysia", "verify the
claim in this video that X", "查一下 Supabase 免费版的限制". Say "Codex too" to ask for the second
pass, or name a model ("run it on astra as well").

## Project settings

Add a `## Research` section to your `AGENTS.md` (or `CLAUDE.md`) to tell it:

```markdown
## Research

Use the verified-research skill for research and fact-finding.

- **Notes:** `docs/research/<YYYY-MM-DD>-<slug>.md`, indexed in `docs/research/README.md`.
- **Look first in:** `docs/research/`, `docs/specs/`.
- **Codex policy:** Claude-only for facts a vendor's own page states; a Codex pass when the answer
  drives a decision that costs money or weeks of work.
- **Report language:** English.
- **Domain rules:** tax and payment rules cite the official authority; flag anything an accountant
  should confirm.
```

Without it, notes follow the repository's existing convention, or go to `docs/research/`.

## The Codex helper

`skills/research/verified-research/scripts/codex_pass.py`:

| Command | What it does |
|---|---|
| `check` | is Codex installed (no model call) |
| `version [--force]` | `check`, plus whether the installed Codex CLI is the newest release (npm registry, else GitHub releases; looked up at most once a day and cached) and the upgrade command for its installer (no model call) |
| `model` | which model the next run uses: `model` in `~/.codex/config.toml` (or `$CODEX_HOME`), or Codex's own default when none is pinned |
| `models` | the models your Codex lists, newest first, and its default (no model call) |
| `quota` | your 5-hour and weekly Codex windows, % used and reset time (no model call) |
| `run DIR [--model NAME] [--at HH:MM] [--no-wait]` | `--model` takes a full name or a family word (`astra` → the newest listed astra); runs Codex on `DIR/prompt.md` read-only, inside `DIR`, web sources only; writes `codex.md` |
| `status DIR` | ok / running / usage limit (with retry time) / model at capacity / error |

Settings: `VERIFIED_RESEARCH_CODEX` (path to the codex binary), `CODEX_HOME` (where its config lives), `VERIFIED_RESEARCH_CACHE` (where the daily version check is cached; default `~/.cache/verified-research`).

## Privacy

When the Codex pass runs, the prompt goes to OpenAI. The skill tells Claude to keep private files,
credentials, client names and internal plans out of it, and to describe you only as you describe
yourself publicly.

Codex runs with `--sandbox read-only` and with its browser, computer-use, apps, plugin and sub-agent
tools switched off. Read-only stops it writing or changing files; **it does not stop it reading them**:
its shell can read any file your user account can. Staying out of your repository and off your disk
is an instruction in the prompt, not an enforced boundary, and a web page with injected
instructions could try to make it read a local file. If you keep secrets in plain files (keys in
`.env`, SSH keys), use the Claude-only pass, or run Codex in a container or a separate user account
that can't read them. `VERIFIED_RESEARCH_KEEP_FEATURES=1` leaves Codex's tools as they are, for a
Codex version that rejects one of the `--disable` names.
