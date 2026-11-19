---
name: sample-skill
description: A fixture skill for skill-review's tests.
---

# Sample

Read `references/rules.md` for the details and `docs/guide.md` for the user guide.
Run `scripts/check.py` after every edit. See also `docs/missing-page.md` and [old](references/gone.md).
Ignore `https://example.com/a/b.md`, `<episode>/script.md`, `*.md` and `$HOME/x/y.md`.
Each run writes `report.md`.
Then run `python3 scripts/lint-missing.py --strict` on the output.

```bash
python3 scripts/check.py && python3 scripts/fenced-missing.py
```

Pareto is `80/20`, and the first insert comes at 0:15.
