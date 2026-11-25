# Eastgate skills

Skills for [Claude Code](https://claude.com/claude-code) from a working developer and
creator's daily setup. Each one exists because a real session needed it; each one is small,
tested, and documented.

## Install

```
/plugin marketplace add eastgatedev/eastgate-skills
/plugin install eastgate@eastgatedev
```

Restart Claude Code. Skills appear as `eastgate:<skill>`.

Update later with `/plugin marketplace update eastgatedev`, then `/plugin update eastgate@eastgatedev`.

## Skills

| Skill | Platform | What it does |
|---|---|---|
| [`computer-use-alert`](docs/computer-use-alert.md) | macOS | While Claude drives your screen with computer use: a click-through red frame and banner on every monitor, a chime and a spoken line, so you know not to touch the mouse; an amber frame naming the app when Claude works in it in the background through Orca's `orca computer` (the Mac is yours, just leave that app open). Starts and stops by itself through hooks. Also carries troubleshooting notes for computer use (invisible windows blocking clicks, a monitor plugged in mid-session, the one-session lock). |
| [`english-coach`](docs/english-coach.md) | any (voice: macOS, Linux, Windows) | Opt-in, off by default. When you write to Claude in English, it ends its reply with one or two fixes (wrong → right + a short rule), keeps a mistake log and offers a drill when a pattern repeats. Can read the corrected sentence, or any word, aloud with your computer's own voice. `/english-coach on` to start; off costs no tokens. |
| [`skill-review`](docs/skill-review.md) | any | A second reading of a skill after every change: a fresh agent reads the skill and the rule files it leans on and reports conflicting instructions, stale rules not marked as replaced, broken pointers, scripts that check something else than the text says, and wasted effort; Claude checks each finding and fixes the real ones; fixes and the behaviour test go through Anthropic's `skill-creator` plugin when installed. Runs by itself after skill edits. |
| [`verified-research`](docs/verified-research.md) | any | Research you can act on: Claude opens every source a conclusion leans on and follows each claim to the page that owns it, optionally runs an independent Codex pass on the same question and compares, keeps the disagreements, and writes a dated note in your repo. Codex optional; uses your Codex config's model. |

## Layout

```
.claude-plugin/plugin.json        plugin manifest: name, version, skill list
.claude-plugin/marketplace.json   lets this repo be added as a marketplace
hooks/hooks.json                  hooks shared by the plugin
skills/<group>/<skill>/SKILL.md   one folder per skill, with its own scripts/
docs/<skill>.md                   the user guide for each skill
tests/<skill>/                    tests for each skill
```

Each skill is self-contained: its scripts live in its own folder, and its settings are
environment variables with its own prefix, so one skill can be switched off without the rest.

## Versioning

One version for the whole collection, [semantic versioning](https://semver.org):

- **patch** (0.1.x): a fix or wording change; nothing you rely on changes.
- **minor** (0.x.0): a new skill, or a new option in an existing one.
- **major** (x.0.0): a skill removed or renamed, or a setting that now means something else.

Every release is recorded in [CHANGELOG.md](CHANGELOG.md) and tagged in git. How to cut one:
[docs/RELEASING.md](docs/RELEASING.md).

## Contributing

Issues and pull requests are welcome. For a new skill, open an issue first: describe the real
situation it came from. Run the tests in `tests/` before a pull request.

## License

[MIT](LICENSE)
