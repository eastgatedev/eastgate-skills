#!/usr/bin/env python3
"""Run an independent Codex research pass on one prompt, for the verified-research skill.

No model is named here: the pass runs `codex exec` with no `-m`, so it uses whatever
`$CODEX_HOME/config.toml` (default ~/.codex/config.toml) sets, and follows that file when you change
it. The model that actually ran is written next to the output, so the note can record it.
`--model NAME` is for the one run where the user names a model; never a default. A full name passes
through; a family word ("astra", any case) becomes the newest listed model of that family (`gpt-6.2-astra`,
not an older one remembered from notes); if it can't be resolved, `run` stops instead of guessing.

  codex_pass.py check                    is Codex installed? prints the version (no model call).
  codex_pass.py version [--force]        check, plus: is it the newest release? The newest comes from the
                                         npm registry (else GitHub releases), looked up at most once a day
                                         and cached; `upgrade` is the command for the installer it came
                                         from. An old CLI can't run new models and isn't told about them.
  codex_pass.py model                    what the next run will use: the config's `model`, or when none is
                                         pinned, Codex's own default (from its model list).
  codex_pass.py models                   the models the installed Codex lists, newest first, and its default.
  codex_pass.py quota                    the account's 5-hour and weekly windows (% used, reset times in
                                         local time), read from `codex app-server`: no model call, no tokens.
  codex_pass.py run DIR [--at HH:MM] [--model NAME] [--no-wait]
                                         wait until HH:MM (local clock; 3:05PM works too, and a time
                                         already past means tomorrow) if given, then run Codex on
                                         DIR/prompt.md; writes DIR/codex.md, codex.log, codex.model.json.
                                         Returns when the run has ended: start it in the background.
  codex_pass.py status DIR               ok / running / usage limit (with the retry time) /
                                         model at capacity / error / not started.

`run` checks the quota first: when a window is exhausted it waits for the reset (plus two minutes)
instead of burning a failed call; with --no-wait it reports and exits.
Each call prints one JSON line. Web search is live and the sandbox is read-only: Codex can't write or
change files, but its shell CAN still read files anywhere your user account can (tested 2026-11-13).
What keeps the pass independent of the notes the first pass is writing is (1) starting it inside DIR, a
scratch folder outside the repository, (2) the prompt's instruction to use web sources only, and (3) the
non-research tools (browser, computer use, apps, plugins, sub-agents) switched off. That is a strong
nudge, not a wall: a web page with injected instructions could still ask it to read a local file.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime

CODEX = os.environ.get("VERIFIED_RESEARCH_CODEX", "codex")
CONFIG = os.path.join(os.path.expanduser(os.environ.get("CODEX_HOME", "~/.codex")), "config.toml")
CACHE = os.path.join(os.path.expanduser(os.environ.get(
    "VERIFIED_RESEARCH_CACHE", os.path.join(os.environ.get("XDG_CACHE_HOME", "~/.cache"), "verified-research"))),
    "codex-version.json")
BASE = ["exec", "--skip-git-repo-check", "--ephemeral", "-s", "read-only", "-c", 'web_search="live"']
# Tools a research pass doesn't need, switched off so a web page that tries to steer the run has less to
# work with. Names from `codex features list` (codex-cli 0.159); VERIFIED_RESEARCH_KEEP_FEATURES=1 skips this
# for a Codex version that rejects one of them.
OFF = ["apps", "browser_use", "browser_use_external", "browser_use_full_cdp_access", "computer_use",
       "in_app_browser", "multi_agent", "plugins"]
FEATURES = [] if os.environ.get("VERIFIED_RESEARCH_KEEP_FEATURES") else [x for f in OFF for x in ("--disable", f)]
INDEPENDENT = ("\n\nThis is an independent research pass: use web sources only. Do not read files on this "
               "machine (no repository, notes or skills), and do not run other agents or tools beyond web "
               "search and fetch.\n")
LIMIT = re.compile(r"usage limit.*?try again at ([0-9]{1,2}:[0-9]{2}\s*[AP]M)", re.I | re.S)


def out(obj, code=0):
    print(json.dumps(obj, ensure_ascii=False))
    sys.exit(code)


def check():
    path = shutil.which(CODEX)
    if not path:
        return {"ok": False, "installed": False,
                "reason": "codex not found: run the Claude-only pass and say so in the note"}
    r = subprocess.run([CODEX, "--version"], capture_output=True, text=True)
    return {"ok": r.returncode == 0, "installed": True, "path": path, "version": (r.stdout or r.stderr).strip()}


def vtuple(v):
    """'codex-cli 0.169.0-alpha.11.1' -> (0, 169, 0); None when there is no version number. The pre-release
    part is ignored, which is close enough for "is a newer release out"."""
    m = re.search(r"(\d+)\.(\d+)\.(\d+)", v or "")
    return tuple(int(x) for x in m.groups()) if m else None


def installer_for(real):
    """Which installer owns the codex binary at this resolved path, and the command that upgrades it.
    npm is checked first: Homebrew's node puts global npm packages under /opt/homebrew/lib/node_modules."""
    if "node_modules" in real:
        return "npm", "npm install -g @openai/codex@latest"
    if "/Caskroom/" in real:
        return "homebrew cask", "brew upgrade --cask codex"
    if "/Cellar/" in real:
        return "homebrew", "brew upgrade codex"
    return "unknown", "reinstall from https://github.com/openai/codex/releases"


def newest_release():
    """Newest Codex CLI release: the npm registry if npm is here, else GitHub releases (both are the
    publisher's own, unlike a Homebrew tap, which is only as fresh as the last `brew update`).
    Returns (version or None, where it came from or why it failed). Network, a few seconds."""
    if os.environ.get("VERIFIED_RESEARCH_LATEST") is not None:  # tests; "" simulates a failed lookup
        v = os.environ["VERIFIED_RESEARCH_LATEST"]
        return (v, "env") if v else (None, "lookup failed: test")
    if shutil.which("npm"):
        try:
            r = subprocess.run(["npm", "view", "@openai/codex", "version"], capture_output=True, text=True,
                               timeout=30)
            if r.returncode == 0 and vtuple(r.stdout):
                return r.stdout.strip(), "npm registry"
        except Exception:
            pass
    try:
        import urllib.request
        req = urllib.request.Request("https://api.github.com/repos/openai/codex/releases/latest",
                                     headers={"User-Agent": "verified-research"})
        tag = json.load(urllib.request.urlopen(req, timeout=20))["tag_name"]
        if vtuple(tag):
            return tag, "github releases"
        return None, f"lookup failed: unexpected tag {tag!r}"
    except Exception as e:  # offline, rate-limited: report, never block the research
        return None, f"lookup failed: {type(e).__name__}"


def version(force=False):
    """Is Codex installed, and is it the newest release? The newest is looked up at most once a day (a
    failed lookup is retried after an hour); the cache is keyed by the installed version, so an upgrade
    is seen at once."""
    c = check()
    if not c.get("installed"):
        return c
    installer, upgrade = installer_for(os.path.realpath(c["path"]))
    now = time.time()
    cached = None
    try:
        cached = json.load(open(CACHE))
    except (OSError, ValueError):
        pass
    fresh = cached and cached.get("installed") == c["version"] and now < cached.get("expires", 0)
    if fresh and not force:
        latest, source, checked = cached.get("latest"), cached.get("source"), "cached"
    else:
        latest, source = newest_release()
        checked = "looked up now"
        tomorrow = datetime.now().replace(hour=0, minute=0, second=0, microsecond=0).timestamp() + 86400
        try:
            os.makedirs(os.path.dirname(CACHE), exist_ok=True)
            json.dump({"installed": c["version"], "latest": latest, "source": source,
                       "expires": tomorrow if latest else now + 3600}, open(CACHE, "w"))
        except OSError:
            pass
    have, new = vtuple(c["version"]), vtuple(latest)
    outdated = bool(have and new and new > have)
    return {"ok": True, "installed": c["version"], "path": c["path"], "installer": installer,
            "latest": latest, "latest_source": source, "checked": checked,
            "outdated": outdated, "upgrade": upgrade if outdated else None}


def configured_model():
    """`model` / `model_reasoning_effort` from the top level of the config (before any [table])."""
    res = {"model": None, "effort": None, "config": CONFIG}
    try:
        for line in open(CONFIG):
            line = line.strip()
            if line.startswith("["):
                break
            m = re.match(r'(model|model_reasoning_effort)\s*=\s*"([^"]*)"', line)
            if m:
                res["model" if m.group(1) == "model" else "effort"] = m.group(2)
    except OSError:
        res["error"] = "config not readable (Codex then uses its own default model)"
    return res


def state(d):
    o, log = os.path.join(d, "codex.md"), os.path.join(d, "codex.log")
    if os.path.exists(o) and os.path.getsize(o) > 0:
        return {"state": "ok", "bytes": os.path.getsize(o)}
    if not os.path.exists(log):
        return {"state": "not started"}
    text = open(log, errors="ignore").read()
    # a live log can already contain "ERROR" from a fetch the run recovers from, so ask the process table first
    if subprocess.run(["pgrep", "-f", f"exec.*-o {o}"], capture_output=True).returncode == 0:
        return {"state": "running", "log_bytes": len(text)}
    m = LIMIT.search(text)
    if m:
        return {"state": "usage limit", "retry_at": m.group(1).replace(" ", "")}
    if "at capacity" in text:
        return {"state": "model at capacity (server-side; rerun a little later)"}
    if "ERROR" in text:
        return {"state": "error", "tail": text.strip()[-300:]}
    return {"state": "ended without output", "log_bytes": len(text)}


def app_server(method, params=None):
    """One JSON-RPC call to the local `codex app-server` (over stdio). Used for account and model-list
    lookups: no model call, no tokens. Returns the response message, or None."""
    import queue
    import threading
    p = subprocess.Popen([CODEX, "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                         stderr=subprocess.DEVNULL, text=True, bufsize=1)
    lines = queue.Queue()

    def reader():  # a thread, not select(): select can't see lines already sitting in Python's buffer
        for line in p.stdout:
            lines.put(line)
        lines.put(None)
    threading.Thread(target=reader, daemon=True).start()

    def send(o):
        p.stdin.write(json.dumps(o) + "\n")
        p.stdin.flush()

    def recv(i, timeout=30):
        end = time.time() + timeout
        while time.time() < end:
            try:
                line = lines.get(timeout=max(0.1, end - time.time()))
            except queue.Empty:
                return None
            if line is None:
                return None
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            if msg.get("id") == i:
                return msg
        return None
    try:
        send({"jsonrpc": "2.0", "id": 1, "method": "initialize",
              "params": {"clientInfo": {"name": "verified-research", "version": "1"}}})
        recv(1)
        send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
        send({"jsonrpc": "2.0", "id": 2, "method": method, "params": params})
        return recv(2)
    except OSError:
        return None
    finally:
        p.terminate()


def models():
    """The models this account can use, newest first, as the installed Codex lists them, and its default.
    An outdated CLI lists an outdated set: run `version` first."""
    if not shutil.which(CODEX):
        return {"ok": False, "reason": "codex not found"}
    r = app_server("model/list", {})
    res = (r or {}).get("result") or {}
    rows = [m for m in (res.get("data") or res.get("models") or []) if not m.get("hidden")]
    names = [m.get("model") or m.get("id") for m in rows]
    if not names:
        return {"ok": False, "reason": "no model list from codex app-server", "raw": r}
    default = next((m.get("model") or m.get("id") for m in rows if m.get("isDefault")), None)
    return {"ok": True, "default": default, "models": names}


def family_version(name):
    """'gpt-6.2-astra' -> (6, 2); names without a number sort last."""
    m = re.search(r"\d+(?:\.\d+)*", name)
    return tuple(int(x) for x in m.group().split(".")) if m else ()


def resolve_model(name):
    """A full model name passes through. A family word ("astra", "sol", any case) becomes the newest
    listed model of that family: names that end in the word beat variants (`-astra-mini`), then the
    highest version number wins, whatever order Codex lists them in. Returns (model, error)."""
    if not name or re.search(r"\d", name):
        return name, None
    m = models()
    if not m.get("ok"):
        return None, f"model list unavailable, so {name!r} can't be resolved: {m.get('reason')}"
    w = name.lower()
    hits = [x for x in m["models"] if re.search(rf"(^|-){re.escape(w)}($|-)", x.lower())]
    if not hits:
        return None, f"no listed model matches {name!r}; listed: {', '.join(m['models'])}"
    hits.sort(key=lambda x: (x.lower().endswith("-" + w) or x.lower() == w, family_version(x)), reverse=True)
    return hits[0], None


def quota():
    """Rate limits from the local Codex app-server. It asks the account's usage endpoint, not a model,
    so it costs no tokens."""
    if not shutil.which(CODEX):
        return {"ok": False, "reason": "codex not found"}
    r = app_server("account/rateLimits/read")
    if not r or "result" not in r:
        return {"ok": False, "reason": "no answer from codex app-server", "raw": r}
    res = r["result"]
    rl = res.get("rateLimits") or {}

    def win(w):
        if not w:
            return None
        at = datetime.fromtimestamp(w["resetsAt"]).astimezone()
        return {"used_pct": w.get("usedPercent"), "window_min": w.get("windowDurationMins"),
                "resets": at.strftime("%Y-%m-%d %H:%M %Z"), "resets_at": w["resetsAt"]}
    return {"ok": True, "usable": res.get("ordinaryUsageAllowed"), "plan": rl.get("planType"),
            "five_hour": win(rl.get("primary")), "weekly": win(rl.get("secondary")),
            "reset_credits_available": (res.get("rateLimitResetCredits") or {}).get("availableCount")}


def at_target(at, now=None):
    """--at as a datetime: '14:20', '3:05PM' or '3:05 PM' (the form `status` gives for a usage limit).
    A time already past today means tomorrow, so a reset after midnight still waits."""
    from datetime import timedelta
    now = now or datetime.now()
    m = re.fullmatch(r"\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])?\s*", at)
    if not m:
        raise ValueError(f"--at wants HH:MM or H:MMAM/PM, got {at!r}")
    hh, mm, ap = int(m.group(1)), int(m.group(2)), (m.group(3) or "").upper()
    if ap:
        hh = hh % 12 + (12 if ap == "PM" else 0)
    t = now.replace(hour=hh, minute=mm, second=0, microsecond=0)
    return t if t > now else t + timedelta(days=1)


def default_model():
    """The model a run without --model uses: the config's pin, else Codex's own default from its list."""
    c = {**configured_model(), "source": "config"}
    if not c.get("model"):
        c.update(model=models().get("default") or "unknown (codex default; model list unavailable)",
                 source="codex default (nothing pinned in the config)")
    return c


def run(d, at=None, wait=True, model=None):
    d = os.path.abspath(d)
    prompt = os.path.join(d, "prompt.md")
    if not os.path.exists(prompt):
        out({"ok": False, "reason": f"{prompt} missing"}, 1)
    if not shutil.which(CODEX):
        out(check(), 1)
    # resolve the model before any wait, so a typo fails now, not after hours of waiting
    if model:
        asked = model
        model, err = resolve_model(model)
        if err:
            out({"ok": False, "reason": err}, 1)
        # -m changes only the model: the config's reasoning effort still applies
        used = {"model": model, "effort": configured_model().get("effort"), "source": "--model", "asked": asked}
    else:
        used = default_model()
    if at:
        try:
            until_at = at_target(at)
        except ValueError as e:
            out({"ok": False, "reason": str(e)}, 1)
        while datetime.now() < until_at:
            time.sleep(30)
    q = quota()
    if q.get("ok") and q.get("usable") is False:
        blocked = [w for w in (q["five_hour"], q["weekly"]) if w and (w["used_pct"] or 0) >= 100]
        until = max((w["resets_at"] for w in blocked), default=None)
        if not wait or until is None:
            out({"ok": False, "reason": "codex quota exhausted", "quota": q}, 1)
        while time.time() < until + 120:
            time.sleep(30)
    for f in ("codex.md", "codex.log"):
        if os.path.exists(os.path.join(d, f)):
            os.remove(os.path.join(d, f))
    extra = ["-m", model] if model else []
    p = subprocess.Popen([CODEX] + BASE + FEATURES + extra + ["-C", d, "-o", os.path.join(d, "codex.md"), "-"],
                         cwd=d, stdin=subprocess.PIPE, stdout=open(os.path.join(d, "codex.log"), "w"),
                         stderr=subprocess.STDOUT, text=True)
    p.stdin.write(open(prompt).read() + INDEPENDENT)
    p.stdin.close()
    p.wait()
    json.dump(used, open(os.path.join(d, "codex.model.json"), "w"))
    out({"ok": True, "finished": datetime.now().strftime("%H:%M"), "model": used, "codex": state(d)})


if __name__ == "__main__":
    a = sys.argv[1:]
    opt = lambda name: a[a.index(name) + 1] if name in a and a.index(name) + 1 < len(a) else None
    if a[:1] == ["check"]:
        out(check())
    if a[:1] == ["version"]:
        out(version(force="--force" in a))
    if a[:1] == ["model"]:
        out(default_model())
    if a[:1] == ["models"]:
        out(models())
    if a[:1] == ["quota"]:
        out(quota())
    if len(a) >= 2 and a[0] == "status":
        out({"codex": state(os.path.abspath(a[1]))})
    if len(a) >= 2 and a[0] == "run":
        run(a[1], opt("--at"), wait="--no-wait" not in a, model=opt("--model"))
    sys.exit(__doc__)
