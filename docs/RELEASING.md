# Releasing

1. Move the `[Unreleased]` notes in `CHANGELOG.md` under a new version heading with today's date,
   and update the compare links at the bottom.
2. Set the same version in both places:
   - `.claude-plugin/plugin.json` → `version`
   - `.claude-plugin/marketplace.json` → `metadata.version` and the `eastgate` entry's `version`
3. Security review first, locally (see `AGENTS.md` § Before any push to GitHub): run
   `/security-review` on the diff and fix every real finding. Then check and test:
   ```bash
   claude plugin validate .
   for t in tests/*/run-tests.sh; do "$t" || exit 1; done
   ```
4. Commit, then tag. `claude plugin tag .` creates `eastgate--v<version>` and checks that
   `plugin.json` and the marketplace entry agree:
   ```bash
   git commit -am "release: v0.2.0"
   claude plugin tag .
   git push && git push --tags
   ```
5. Optional: create a GitHub release from the tag and paste that version's changelog section.

Users get it with `/plugin marketplace update eastgatedev` and `/plugin update eastgate@eastgatedev`.

## Adding a skill

1. `skills/<group>/<name>/SKILL.md` (+ `scripts/` if it needs code). Keep it self-contained.
2. Add `./skills/<group>/<name>` to the `skills` list in `.claude-plugin/plugin.json`.
3. If it needs hooks, add them to `hooks/hooks.json`, pointing into the skill's own folder.
4. `docs/<name>.md` (user guide), a row in the README table, `tests/<name>/`.
5. A `### Added` line under `[Unreleased]` in `CHANGELOG.md`; release as a minor version.
