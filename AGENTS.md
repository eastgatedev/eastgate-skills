# AGENTS.md

Guidance for AI agents working in this repository (the `eastgate` Claude Code plugin, public on GitHub).

## Before any push to GitHub

**Run a security review of what you are about to push, locally, before you commit and push (author).**
This repo is public and its scripts turn outside text (hook payloads, command lines, file names)
into shell and AppleScript, so a hole ships to everyone who installs the plugin.

- Review the diff with `/security-review` (or a fresh agent briefed to look only for injection,
  unsafe quoting, secrets and data leaving the machine). Fix every real finding and add a test for it
  before committing.
- Then the usual checks: `claude plugin validate .` and every `tests/*/run-tests.sh`.
- Releases follow `docs/RELEASING.md`; its step 3 includes this review.

Why: v0.2.0 was first pushed with an AppleScript injection in `computer-use-alert`'s notification
fallback; an automated review found it only after the push, and the tag had to be moved.
