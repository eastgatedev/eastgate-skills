#!/usr/bin/env bash
# Tests for skills/authoring/skill-review/scripts/skill_map.py against a fixture skill.
# Run: tests/skill-review/run-tests.sh
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="$ROOT/skills/authoring/skill-review/scripts/skill_map.py"
FX="$ROOT/tests/skill-review/fixture"
pass=0; fail=0
ok()  { echo "ok   $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
j()   { python3 -c "import json,sys; d=json.loads(sys.stdin.read()); print($1)"; }
OUT="$(python3 "$S" "$FX/sample-skill" --root "$FX" --json)"

echo "$OUT" | j 'd["ok"]' | grep -q True && ok "maps a skill folder" || bad "maps a skill folder"
echo "$OUT" | j '"docs/missing-page.md" in d["missing"]' | grep -q True && ok "reports a missing path" || bad "reports a missing path"
echo "$OUT" | j '"references/gone.md" in d["missing"]' | grep -q True && ok "reports a missing markdown link" || bad "reports a missing markdown link"
echo "$OUT" | j 'all(p not in d["missing"] for p in ("references/rules.md","docs/guide.md","scripts/check.py"))' | grep -q True \
  && ok "finds paths next to the skill and at the root" || bad "finds paths next to the skill and at the root"
echo "$OUT" | j 'not any("example.com" in p["path"] or "<" in p["path"] or "*" in p["path"] or "$" in p["path"] for p in d["pointers"])' | grep -q True \
  && ok "skips URLs, placeholders, globs and variables" || bad "skips URLs, placeholders, globs and variables"
echo "$OUT" | j '"report.md" in d["bare_names_not_checked"] and "report.md" not in d["missing"]' | grep -q True \
  && ok "bare file names are listed, not counted as missing" || bad "bare file names are listed, not counted as missing"
echo "$OUT" | j '[f for f in d["files"] if f["file"]=="references/rules.md"][0]["history_lines"]>=4' | grep -q True \
  && ok "counts struck-through, dated and old-section lines as history" || bad "counts history lines"
echo "$OUT" | j '[f for f in d["files"] if f["file"]=="SKILL.md"][0]["history_lines"]==0' | grep -q True \
  && ok "a file with no history scores zero" || bad "a file with no history scores zero"
python3 "$S" "$FX/docs" --json | j 'd["ok"]' | grep -q False && ok "refuses a folder without SKILL.md" || bad "refuses a folder without SKILL.md"
python3 "$S" "$FX/sample-skill" --root "$FX" | grep -q "missing pointers (4)" && ok "text report prints the missing count" || bad "text report prints the missing count"

echo "$OUT" | j '"scripts/lint-missing.py" in d["missing"]' | grep -q True && ok "checks paths inside a command span" || bad "checks paths inside a command span"
echo "$OUT" | j '"scripts/fenced-missing.py" in d["missing"] and "scripts/check.py" not in d["missing"]' | grep -q True && ok "checks paths inside a fenced code block" || bad "checks paths inside a fenced code block"
echo "$OUT" | j '[f for f in d["files"] if f["file"]=="references/notes.md"][0]["history_lines"]>=1' | grep -q True && ok "an ## Old heading counts as history" || bad "an ## Old heading counts as history"
python3 "$S" "$FX/docs" | grep -q "^error:" && ok "plain-text error without --json" || bad "plain-text error without --json"
python3 "$S" "$FX/sample-skill" --root "$FX" --json | j '"80/20" not in d["missing"]' | grep -q True && ok "prose with a slash (80/20) is not a missing path" || bad "prose with a slash (80/20) is not a missing path"
LONG="$(python3 "$S" "$FX/long-skill" --root "$FX" --json)"
echo "$LONG" | j 'd["description_chars"]>1024 and "「late trigger phrase」" in d["description_late_phrases"]' | grep -q True && ok "flags a description over 1024 characters and the trigger phrases past it" || bad "flags a long description"
echo "$OUT" | j 'd["description_chars"]<=1024 and not d["description_late_phrases"]' | grep -q True && ok "a short description is not flagged" || bad "a short description is not flagged"
echo "$OUT" | j 'any("docs/route.md" in h for h in d["incoming"]) and not any("sample-skill/" in h.split(":")[0] for h in d["incoming"])' | grep -q True && ok "lists incoming references outside the skill" || bad "lists incoming references outside the skill"
G="$(python3 "$S" "$FX/sample-skill" --root "$FX" --grep "first insert comes at" --json)"
echo "$G" | j 'd["grep"]["first insert comes at"]["total"]>=2' | grep -q True && ok "--grep lists the phrase in the skill and outside it" || bad "--grep lists the phrase in the skill and outside it"
echo "$OUT" | j '[f for f in d["files"] if f["file"]=="references/compare.md"][0]["history_lines"]==4' | grep -q True && ok "an 'old vs new' heading is not history; '## The old version' is" || bad "old-vs-new heading counted as history"
T="$(mktemp -d)"; mkdir -p "$T/s/references"
printf -- '---\nname: s\ndescription: d\n---\n' > "$T/s/SKILL.md"
python3 -c "print('## ' + ' '*60000 + 'x')" > "$T/s/references/long.md"
start=$(date +%s); python3 "$S" "$T/s" --root "$T" --json >/dev/null; secs=$(( $(date +%s) - start )); rm -rf "$T"
[ "$secs" -le 2 ] && ok "a heading with 60k spaces maps in under 2 s" || bad "a heading with 60k spaces took ${secs}s"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
