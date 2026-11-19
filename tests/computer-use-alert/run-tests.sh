#!/usr/bin/env bash
# Behaviour tests for bin/cu-alert. Silent (CU_ALERT_MUTE=1) and isolated in a temp state dir.
# Run: tests/run-tests.sh   (macOS; shows a frame on screen for a few seconds)
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export CU_ALERT_STATE_DIR="$(mktemp -d)" CU_ALERT_MUTE=1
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

python3 -c "import json;json.load(open('$ROOT/hooks/hooks.json'));json.load(open('$ROOT/.claude-plugin/plugin.json'));json.load(open('$ROOT/.claude-plugin/marketplace.json'))" && ok "JSON manifests parse" || bad "JSON manifests parse"

rm -rf "$CU_ALERT_STATE_DIR"
echo "$pass passed, $fail failed"; [ "$fail" = 0 ]
