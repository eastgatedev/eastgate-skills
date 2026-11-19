#!/usr/bin/env bash
# Tests for skills/research/verified-research/scripts/codex_pass.py, against a fake codex:
# no network, no model calls, no quota used.
# Run: tests/verified-research/run-tests.sh
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
S="$ROOT/skills/research/verified-research/scripts/codex_pass.py"
T="$(mktemp -d)"
export VERIFIED_RESEARCH_CODEX="$ROOT/tests/verified-research/fake-codex" CODEX_HOME="$T/codex-home"
export FAKE_CODEX_ARGS="$T/args.jsonl"
chmod +x "$VERIFIED_RESEARCH_CODEX"
pass=0; fail=0
ok()  { echo "ok   $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
j()   { python3 -c "import json,sys; d=json.loads(sys.stdin.read()); print($1)"; }

python3 "$S" check | j 'd["installed"] and "fake" in d["version"]' | grep -q True && ok "check finds codex" || bad "check finds codex"
VERIFIED_RESEARCH_CODEX=/nonexistent/codex python3 "$S" check | j 'd["installed"]' | grep -q False \
  && ok "check reports a missing codex" || bad "check reports a missing codex"

export VERIFIED_RESEARCH_CACHE="$T/cache"
VERIFIED_RESEARCH_LATEST=9.9.9 python3 "$S" version | j 'd["outdated"] and d["latest"]=="9.9.9" and d["checked"]=="looked up now" and bool(d["upgrade"])' | grep -q True \
  && ok "version flags a CLI older than the newest release" || bad "version flags a CLI older than the newest release"
VERIFIED_RESEARCH_LATEST=0.0.1 python3 "$S" version | j 'd["checked"]=="cached" and d["latest"]=="9.9.9"' | grep -q True \
  && ok "version looks the newest up once a day" || bad "version looks the newest up once a day"
VERIFIED_RESEARCH_LATEST=0.0.0 python3 "$S" version --force | j 'not d["outdated"] and d["upgrade"] is None and d["checked"]=="looked up now"' | grep -q True \
  && ok "version --force looks up again; up to date is not outdated" || bad "version --force looks up again"
VERIFIED_RESEARCH_LATEST= python3 "$S" version --force | j 'd["latest"] is None and "failed" in d["latest_source"] and not d["outdated"]' | grep -q True \
  && ok "a failed lookup is reported, not called outdated" || bad "a failed lookup is reported"
VERIFIED_RESEARCH_LATEST=9.9.9 python3 "$S" version | j 'd["checked"]=="cached" and d["latest"] is None' | grep -q True \
  && ok "a failed lookup is cached for a while too" || bad "a failed lookup is cached for a while too"
python3 -c "
import sys; sys.path.insert(0, '$(dirname "$S")'); from codex_pass import installer_for as f
assert f('/opt/homebrew/lib/node_modules/@openai/codex/bin/codex.js')[0] == 'npm'
assert f('/opt/homebrew/Caskroom/codex/0.169.0/codex')[0] == 'homebrew cask'
assert f('/opt/homebrew/Cellar/codex/0.169.0/bin/codex')[0] == 'homebrew'
assert f('/usr/local/bin/codex')[0] == 'unknown'" && ok "installer detected from the resolved path (npm under the Homebrew prefix is npm)" \
  || bad "installer detected from the resolved path"

mkdir -p "$CODEX_HOME"; printf 'model = "test-model"\nmodel_reasoning_effort = "medium"\n[profiles.x]\nmodel = "other"\n' > "$CODEX_HOME/config.toml"
python3 "$S" model | j 'd["model"]=="test-model" and d["effort"]=="medium"' | grep -q True \
  && ok "model read from the config's top level, not a profile" || bad "model read from the config's top level"

python3 "$S" models | j 'd["default"]=="fam-2.2-sol" and "fam-hidden-astra" not in d["models"]' | grep -q True \
  && ok "models lists the default and skips hidden ones" || bad "models lists the default"
printf 'model_reasoning_effort = "low"\n' > "$CODEX_HOME/config.toml"
python3 "$S" model | j 'd["model"]=="fam-2.2-sol" and "default" in d["source"]' | grep -q True \
  && ok "model reports Codex's default when nothing is pinned" || bad "model reports Codex's default when nothing is pinned"
D0="$T/q0"; mkdir -p "$D0"; echo "What is X?" > "$D0/prompt.md"
python3 "$S" run "$D0" >/dev/null
python3 -c "import json; d=json.load(open('$D0/codex.model.json')); assert d['model']=='fam-2.2-sol' and d['source'].startswith('codex default')" \
  && ok "codex.model.json records Codex's default when nothing is pinned" || bad "codex.model.json records Codex's default"
python3 "$S" run "$D0" --model astra >/dev/null
tail -1 "$FAKE_CODEX_ARGS" | j 'd["argv"][d["argv"].index("-m")+1]=="fam-2.2-astra"' | grep -q True \
  && ok "--model astra resolves to the newest listed astra" || bad "--model astra resolves to the newest listed astra"
python3 -c "import json; d=json.load(open('$D0/codex.model.json')); assert d['effort']=='low' and d['asked']=='astra'" \
  && ok "a --model run records the config's effort, which still applies" || bad "a --model run records the config's effort"
python3 "$S" run "$D0" --model ASTRA >/dev/null
tail -1 "$FAKE_CODEX_ARGS" | j 'd["argv"][d["argv"].index("-m")+1]=="fam-2.2-astra"' | grep -q True \
  && ok "family word matches in any case; newest version beats list order and -mini variants" || bad "family word case / order"
python3 -c "
import sys; sys.path.insert(0, '$(dirname "$S")'); from codex_pass import at_target as f
from datetime import datetime as D
n = D(2026, 11, 18, 14, 0)
assert f('3:05PM', n) == D(2026, 11, 18, 15, 5) and f('3:05 pm', n) == D(2026, 11, 18, 15, 5)
assert f('12:30AM', n) == D(2026, 11, 19, 0, 30)          # past today -> tomorrow
assert f('16:20', n) == D(2026, 11, 18, 16, 20)
try: f('soon', n); raise SystemExit(1)
except ValueError: pass" && ok "--at reads the AM/PM retry time status gives, and rolls a past time to tomorrow" || bad "--at parsing"
python3 "$S" run "$D0" --model nosuch --at 23:59 | j 'not d["ok"] and "no listed model" in d["reason"]' | grep -q True \
  && ok "an unknown family word stops the run at once, before any --at wait" || bad "an unknown family word stops the run"
FAKE_CODEX_MODE=nolist python3 "$S" run "$D0" --model astra | j 'not d["ok"] and "unavailable" in d["reason"]' | grep -q True \
  && ok "a failed model list stops a family-word run" || bad "a failed model list stops a family-word run"
FAKE_CODEX_MODE=nolist python3 "$S" run "$D0" >/dev/null
python3 -c "import json; d=json.load(open('$D0/codex.model.json')); assert d['model'].startswith('unknown')" \
  && ok "a failed model list on a default run records unknown, not null" || bad "a failed model list on a default run"
printf 'model = "test-model"\nmodel_reasoning_effort = "medium"\n[profiles.x]\nmodel = "other"\n' > "$CODEX_HOME/config.toml"

python3 "$S" quota | j 'd["ok"] and d["five_hour"]["used_pct"]==12 and d["weekly"]["used_pct"]==40' | grep -q True \
  && ok "quota parsed from app-server" || bad "quota parsed from app-server"

D="$T/q1"; mkdir -p "$D"; echo "What is X?" > "$D/prompt.md"
python3 "$S" status "$D" | j 'd["codex"]["state"]' | grep -q "not started" && ok "status before a run" || bad "status before a run"
python3 "$S" run "$D" >/dev/null
[ "$(python3 "$S" status "$D" | j 'd["codex"]["state"]')" = ok ] && ok "run writes codex.md" || bad "run writes codex.md"
grep -q "independent=True" "$D/codex.md" && ok "prompt carries the web-sources-only line" || bad "prompt carries the web-sources-only line"
j_args=$(tail -1 "$FAKE_CODEX_ARGS")
echo "$j_args" | j '"-m" not in d["argv"]' | grep -q True && ok "default run passes no -m" || bad "default run passes no -m"
echo "$j_args" | j 'd["cwd"]=="'"$(cd "$D" && pwd -P)"'" or d["cwd"]=="'"$D"'"' | grep -q True && ok "codex runs inside the scratch folder" || bad "codex runs inside the scratch folder"
echo "$j_args" | j '"read-only" in d["argv"]' | grep -q True && ok "sandbox is read-only" || bad "sandbox is read-only"
echo "$j_args" | j 'all(f in d["argv"] for f in ("computer_use","browser_use","plugins","multi_agent","apps")) and d["argv"].count("--disable")>=5' | grep -q True \
  && ok "non-research tools are switched off" || bad "non-research tools are switched off"
python3 -c "import json; d=json.load(open('$D/codex.model.json')); assert d['model']=='test-model' and d['source']=='config'" \
  && ok "codex.model.json records the configured model" || bad "codex.model.json records the configured model"

D2="$T/q2"; mkdir -p "$D2"; cp "$D/prompt.md" "$D2/"
python3 "$S" run "$D2" --model named-model-9 >/dev/null
tail -1 "$FAKE_CODEX_ARGS" | j 'd["argv"][d["argv"].index("-m")+1]=="named-model-9"' | grep -q True \
  && ok "--model passes the named model through" || bad "--model passes the named model through"

D3="$T/q3"; mkdir -p "$D3"; cp "$D/prompt.md" "$D3/"
FAKE_CODEX_MODE=limit python3 "$S" run "$D3" >/dev/null
python3 "$S" status "$D3" | j 'd["codex"]["state"]=="usage limit" and d["codex"]["retry_at"]=="3:05PM"' | grep -q True \
  && ok "usage limit reported with its retry time" || bad "usage limit reported with its retry time"
FAKE_CODEX_MODE=capacity python3 "$S" run "$D3" >/dev/null
python3 "$S" status "$D3" | j 'd["codex"]["state"]' | grep -q "capacity" && ok "model at capacity reported" || bad "model at capacity reported"

D4="$T/q4"; mkdir -p "$D4"; cp "$D/prompt.md" "$D4/"
FAKE_CODEX_MODE=exhausted python3 "$S" run "$D4" --no-wait | j 'd["reason"]' | grep -q "quota exhausted" \
  && ok "--no-wait stops on an exhausted quota" || bad "--no-wait stops on an exhausted quota"

python3 "$S" run "$T/missing" 2>/dev/null | j 'd["ok"]' | grep -q False && ok "run without prompt.md refuses" || bad "run without prompt.md refuses"

rm -rf "$T"
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
