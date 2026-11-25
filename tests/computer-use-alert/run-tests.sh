#!/usr/bin/env bash
# Behaviour tests for bin/cu-alert. Silent (CU_ALERT_MUTE=1) and isolated in a temp state dir.
# Run: tests/run-tests.sh   (macOS; shows a frame on screen for a few seconds)
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# the person's own settings (CU_ALERT_VOICE, …) must not leak into the tests
for v in $(env | sed -n 's/^\(CU_ALERT_[A-Z_]*\)=.*/\1/p'); do unset "$v"; done
export CU_ALERT_STATE_DIR="$(mktemp -d)" CU_ALERT_MUTE=1 CU_ALERT_LANG=zh-Hans
CU="$ROOT/skills/macos/computer-use-alert/scripts/cu-alert"
pass=0; fail=0
ok()  { echo "ok   $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
pid() { cat "$CU_ALERT_STATE_DIR/banner.pid" 2>/dev/null; }
count() { pgrep -f "$CU_ALERT_STATE_DIR/cu-banner" | wc -l | tr -d ' '; }

"$CU" build >/dev/null && ok "overlay compiles" || bad "overlay compiles"
[ "$("$CU" status)" = off ] && ok "status off before start" || bad "status off before start"

"$CU" beat; sleep 1
[ "$("$CU" status)" = on ] && ok "first beat starts the alert" || bad "first beat starts the alert"
first=$(pid)
"$CU" beat; "$CU" beat; "$CU" start; sleep 1
[ "$(pid)" = "$first" ] && [ "$(count)" = 1 ] && ok "repeat beats/starts keep one overlay" || bad "repeat beats/starts keep one overlay (count=$(count))"

"$CU" stop; sleep 1
[ "$("$CU" status)" = off ] && [ "$(count)" = 0 ] && ok "stop removes the overlay" || bad "stop removes the overlay"
"$CU" stop && ok "stop when nothing shows is harmless" || bad "stop when nothing shows is harmless"

CU_ALERT_IDLE=3 "$CU" start; sleep 8
[ "$(count)" = 0 ] && ok "overlay clears itself after the idle time" || bad "overlay clears itself after the idle time"
"$CU" stop

CU_ALERT_DISABLE=1 "$CU" start; sleep 1
[ "$(count)" = 0 ] && ok "CU_ALERT_DISABLE=1 does nothing" || bad "CU_ALERT_DISABLE=1 does nothing"

t0=$(python3 -c 'import time;print(time.time())')
CLAUDE_PLUGIN_ROOT="$ROOT" bash -c "\"\${CLAUDE_PLUGIN_ROOT}/skills/macos/computer-use-alert/scripts/cu-alert\" beat" </dev/null
t1=$(python3 -c 'import time;print(time.time())')
python3 -c "import sys; sys.exit(0 if $t1-$t0 < 2 else 1)" && ok "hook command returns fast" || bad "hook command returns fast"
"$CU" stop

# language: built-in strings, fallback to English, voice fallback when none is installed
out=$(CU_ALERT_LANG=zh-Hant-TW "$CU" lang)
echo "$out" | grep -q "language: zh-Hant" && echo "$out" | grep -q "請先不要動滑鼠" && ok "zh-Hant tag picks Traditional Chinese" || bad "zh-Hant tag picks Traditional Chinese"
out=$(CU_ALERT_LANG=xx "$CU" lang)
echo "$out" | grep -q "language: en" && ok "unknown language falls back to English" || bad "unknown language falls back to English"
out=$(CU_ALERT_LANG=ja CU_ALERT_TEXT="custom banner" "$CU" lang)
echo "$out" | grep -q "banner:   custom banner" && echo "$out" | grep -q "操作を始めます" && ok "CU_ALERT_TEXT overrides only the banner" || bad "CU_ALERT_TEXT overrides only the banner"
fake="$(mktemp -d)"; printf '#!/bin/sh\n[ "$1" = "-v" ] && [ "$2" = "?" ] && echo "Samantha            en_US    # Hello"\nexit 0\n' > "$fake/say"; chmod +x "$fake/say"
out=$(PATH="$fake:$PATH" CU_ALERT_LANG=ja "$CU" lang)
echo "$out" | grep -q "voice:    Samantha" && echo "$out" | grep -q "start:    Claude is using the computer" && echo "$out" | grep -q "マウス" \
  && ok "no voice for the language: banner stays, speech falls back to English" || bad "no voice for the language: banner stays, speech falls back to English"
rm -rf "$fake"
fake="$(mktemp -d)"; printf '#!/bin/sh\n[ "$1" = "-v" ] && [ "$2" = "?" ] && printf "Eddy (Chinese (China mainland)) zh_CN    # hi\\nTingting (Chinese (China mainland)) zh_CN    # hi\\n"\nexit 0\n' > "$fake/say"; chmod +x "$fake/say"
out=$(PATH="$fake:$PATH" CU_ALERT_LANG=zh-Hans "$CU" lang)
echo "$out" | grep -q "voice:    Tingting" && ok "preferred voice found under macOS's new long name" || bad "preferred voice found under macOS's new long name [$out]"
rm -rf "$fake"

# Orca background mode: the Bash hook fires only on acting `orca computer` commands
hook() { printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$1" | "$CU" hook-bash; }
hook 'ls -la'; sleep 1
[ "$("$CU" status)" = off ] && ok "hook-bash ignores other commands" || bad "hook-bash ignores other commands"
hook 'orca computer get-app-state --app CapCut --json'; sleep 1
[ "$("$CU" status)" = off ] && ok "hook-bash ignores read-only orca computer commands" || bad "hook-bash ignores read-only orca computer commands"
hook 'orca computer click --app CapCut --x 10 --y 20 --json'; sleep 1
[ "$("$CU" status)" = on ] && ok "hook-bash starts the alert on an acting orca computer command" || bad "hook-bash starts the alert on an acting orca computer command"
"$CU" stop
out=$(CU_ALERT_LANG=zh-Hans CU_ALERT_MODE=background CU_ALERT_APP=CapCut "$CU" lang)
echo "$out" | grep -q "后台操作 CapCut" && ok "background banner names the app" || bad "background banner names the app"
out=$(CU_ALERT_LANG=en CU_ALERT_MODE=background CU_ALERT_APP=CapCut "$CU" lang)
echo "$out" | grep -q "^start:    Claude is working in CapCut in the background" && echo "$out" | grep -q "^end:      Claude is done in the background" && ok "background mode speaks its own lines" || bad "background mode speaks its own lines"
out=$(CU_ALERT_LANG=en CU_ALERT_MODE=background "$CU" lang)
echo "$out" | grep -q "working in an app in the background" && ok "background banner without an app name" || bad "background banner without an app name"
t0=$(python3 -c 'import time;print(time.time())'); hook 'git status'; t1=$(python3 -c 'import time;print(time.time())')
python3 -c "import sys; sys.exit(0 if $t1-$t0 < 0.3 else 1)" && ok "hook-bash returns fast on other commands" || bad "hook-bash returns fast on other commands"

# parsing: the command only, any spacing, the app name in every form
banner() { ps -o args= -p "$(pid)" 2>/dev/null; }
hookj() { python3 -c 'import json,sys;print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1],"description":sys.argv[2] if len(sys.argv)>2 else ""}}))' "$@" | "$CU" hook-bash; }
hookj 'git commit -m "alert on orca computer click"'; sleep 1
[ "$("$CU" status)" = off ] && ok "a quoted mention in a commit message does not fire" || bad "a quoted mention in a commit message does not fire"
hookj 'ls' 'run orca computer click on CapCut'; sleep 1
[ "$("$CU" status)" = off ] && ok "the description is ignored" || bad "the description is ignored"
hookj 'orca computer scroll-to --app X'; sleep 1
[ "$("$CU" status)" = off ] && ok "a subcommand prefix (scroll-to) does not fire" || bad "a subcommand prefix (scroll-to) does not fire"
for c in $'orca computer  click --app "Final Cut Pro" --x 1' $'orca computer \\\n  click --app=CapCut' $'orca\tcomputer\tlaunch-app --app CapCut' 'orca computer get-app-state --app CapCut; orca computer click --app Safari;'; do
  hookj "$c"; sleep 1
  case "$c" in *Final*) want="Final Cut Pro" ;; *Safari*) want="Safari" ;; *) want="CapCut" ;; esac
  banner | grep -qF "后台操作 $want" && ok "fires and names the app: $(printf '%s' "$c" | tr '\n\t' '  ' | cut -c1-40)" || bad "fires and names the app: $(printf '%s' "$c" | tr '\n\t' '  ' | cut -c1-40) [$(banner | cut -c1-120)]"
  "$CU" stop
done
hookj 'orca computer click --app '"'"'x" & do shell script "touch /tmp/cu-pwn" & "'"'"' --x 1'; sleep 1
! banner | grep -q 'shell' && ! banner | grep -q '"' && [ ! -e /tmp/cu-pwn ] && ok "an app name is reduced to plain characters" || bad "an app name is reduced to plain characters [$(banner | cut -c1-140)]"
"$CU" stop
# mode switch and the end line
hookj 'orca computer click --app CapCut'; sleep 1
grep -q '^background	CapCut' "$CU_ALERT_STATE_DIR/mode" && ok "background mode is recorded" || bad "background mode is recorded"
"$CU" beat; sleep 1
grep -q '^foreground' "$CU_ALERT_STATE_DIR/mode" && banner | grep -q "不要动鼠标" && ok "a real computer-use beat replaces the amber frame" || bad "a real computer-use beat replaces the amber frame"
"$CU" stop
hookj 'orca computer click --app CapCut'; sleep 1
out=$(CU_ALERT_SAY_END="x" "$CU" lang)
"$CU" stop; [ ! -f "$CU_ALERT_STATE_DIR/mode" ] && ok "stop clears the recorded mode" || bad "stop clears the recorded mode"

python3 -c "import json;json.load(open('$ROOT/hooks/hooks.json'));json.load(open('$ROOT/.claude-plugin/plugin.json'));json.load(open('$ROOT/.claude-plugin/marketplace.json'))" && ok "JSON manifests parse" || bad "JSON manifests parse"

rm -rf "$CU_ALERT_STATE_DIR"
echo "$pass passed, $fail failed"; [ "$fail" = 0 ]
