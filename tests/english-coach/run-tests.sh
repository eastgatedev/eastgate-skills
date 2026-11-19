#!/usr/bin/env bash
# Tests for skills/learning/english-coach/scripts/ec. No sound: EC_DRY_RUN prints the speech command.
# Run: tests/english-coach/run-tests.sh
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
EC="$ROOT/skills/learning/english-coach/scripts/ec"
export EC_HOME="$(mktemp -d)"; export EC_DRY_RUN=1
trap 'rm -rf "$EC_HOME"' EXIT
pass=0; fail=0
ok()  { echo "ok   $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
prompt() { python3 -c 'import json,sys; print(json.dumps({"prompt": sys.argv[1]}))' "$1" | "$EC" hook-prompt; }

[ -z "$(prompt 'I have checked the script, please proceed to the next step')" ] && ok "not set up: hook prints nothing" || bad "not set up: hook prints nothing"
"$EC" status | grep -q "off (not set up" && ok "status before setup says off" || bad "status before setup"

"$EC" on >/dev/null
[ -f "$EC_HOME/config.json" ] && [ -f "$EC_HOME/mistake-log.md" ] && ok "on creates settings and log" || bad "on creates settings and log"
grep -q "| Wrong | Right | Rule | Count | Last seen |" "$EC_HOME/mistake-log.md" && ok "log has the table header" || bad "log header"

OUT="$(prompt 'script checked. proceed next step please, and use the new CTA')"
echo "$OUT" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["hookSpecificOutput"]["hookEventName"]=="UserPromptSubmit"; assert "[english-coach]" in d["hookSpecificOutput"]["additionalContext"]' 2>/dev/null \
  && ok "English message: one reminder line as hook JSON" || bad "English message: reminder"
echo "$OUT" | python3 -c 'import json,sys; assert "🔊" not in json.load(sys.stdin)["hookSpecificOutput"]["additionalContext"]' && ok "voice off: no 🔊 instruction" || bad "voice off: no 🔊 instruction"
[ -z "$(prompt '帮我把这一集的封面重新生成,主字太小了,副标也要大一点')" ] && ok "Chinese message: silent" || bad "Chinese message: silent"
[ -z "$(prompt 'ok do it, 但是先把 EPD013 的图检查一遍,封面主字要对,还有 b-roll 的字')" ] && ok "mostly-Chinese mixed message: silent" || bad "mixed message: silent"
[ -z "$(prompt '/english-coach status')" ] && ok "slash command: silent" || bad "slash command: silent"
[ -z "$(prompt 'ok go')" ] && ok "two-word message: silent" || bad "two-word message: silent"
[ -z "$(prompt 'ok do it')" ] && ok "three-word okay message: silent" || bad "ok do it: silent"
[ -z "$(prompt 'Bonjour, je voudrais réserver une table pour deux personnes ce soir')" ] && ok "French: silent" || bad "French: silent"
[ -z "$(prompt 'Saya mahu tempah meja untuk dua orang malam ini boleh')" ] && ok "Malay: silent" || bad "Malay: silent"
prompt 'I has checked the script yesterday and it look fine' | grep -q "$HOME" && bad "reminder hides the home path" || ok "reminder hides the home path"
[ -z "$(prompt 'see `skills/foo/SKILL.md` and https://example.com/a/b ```python
print(1)
```')" ] && ok "code, paths and URLs don't count as English" || bad "code, paths and URLs"

"$EC" voice on >/dev/null
prompt 'I has checked the script yesterday and it look fine' | python3 -c 'import json,sys; assert "🔊" in json.load(sys.stdin)["hookSpecificOutput"]["additionalContext"]' && ok "voice on: reminder asks for 🔊 lines" || bad "voice on: 🔊 instruction"

T="$EC_HOME/t.jsonl"
cat > "$T" <<'J'
{"type":"user","message":{"role":"user","content":"i has checked it"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Done.\n\n**English note:** \"i has\" -> \"I **have**\".\n🔊 I have checked it."}]}}
{"type":"user","message":{"role":"user","content":[{"type":"tool_result","content":"x"}]}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"🔊 **The funds may be permanently lost.**"}]}}
J
SAY="$(python3 -c 'import json,sys; print(json.dumps({"transcript_path": sys.argv[1]}))' "$T" | "$EC" hook-stop)"
[ "$(echo "$SAY" | grep -c '^SPEAK')" = 2 ] && echo "$SAY" | grep -q "I have checked it" && echo "$SAY" | grep -q "The funds may be permanently lost" && ! echo "$SAY" | grep -q '\*\*' \
  && ok "stop hook reads the 🔊 lines of the last reply, markup stripped" || bad "stop hook 🔊 lines: $SAY"
cat > "$T" <<'J'
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"🔊 Old reply."}]}}
{"type":"user","message":{"role":"user","content":"new question"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"No note this time."}]}}
J
[ -z "$(python3 -c 'import json,sys; print(json.dumps({"transcript_path": sys.argv[1]}))' "$T" | "$EC" hook-stop)" ] && ok "stop hook ignores 🔊 lines from earlier turns" || bad "stop hook earlier turns"
[ -z "$(echo '{"transcript_path":"/nonexistent","stop_hook_active":true}' | "$EC" hook-stop)" ] && ok "stop hook quiet when re-entered or transcript missing" || bad "stop hook re-entry"

"$EC" say practise, practice | grep -q "^SPEAK .*practise, practice" && ok "say reads the given words" || bad "say"
"$EC" rate 140 >/dev/null; "$EC" say hello | grep -q -- " 140 .*hello" && ok "rate is passed to the speech command" || bad "rate"
"$EC" path "$EC_HOME/logs/en.md" >/dev/null; [ -f "$EC_HOME/logs/en.md" ] && ok "path moves the log and creates it" || bad "path"
"$EC" lang zh >/dev/null; prompt 'I has checked the script yesterday and it look fine' | grep -q "explained in zh" && ok "lang is used in the reminder" || bad "lang"

"$EC" off >/dev/null
[ -z "$(prompt 'I has checked the script yesterday and it look fine')" ] && ok "off: hook prints nothing" || bad "off: hook prints nothing"
[ -z "$(python3 -c 'import json,sys; print(json.dumps({"transcript_path": sys.argv[1]}))' "$T" | "$EC" hook-stop)" ] && ok "off: stop hook says nothing" || bad "off: stop hook"
"$EC" bogus >/dev/null 2>&1; [ $? -eq 2 ] && ok "unknown command exits 2" || bad "unknown command"

OUT="$("$EC" say -- '--version; rm -rf ~')"; echo "$OUT" | grep -q "^SPEAK say -r [0-9]* version; rm -rf ~$" && ok "leading dashes dropped; text stays one argument" || bad "dash/argv safety: $OUT"
grep -q "\$env:EC_TEXT" "$EC" && ! grep -q "Speak('" "$EC" && ok "Windows path reads text from an env var, not from built code" || bad "Windows env var"
mkdir -p "$EC_HOME/repo/.git"; "$EC" path "$EC_HOME/repo/log.md" | grep -q "inside the git repository" && ok "path warns when the log is in a git repo" || bad "path git warning"
printf '%s' "don't say \$(whoami)" | "$EC" say - | grep -q "don't say \$(whoami)" && ok "say - reads text from stdin unchanged" || bad "say -"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
