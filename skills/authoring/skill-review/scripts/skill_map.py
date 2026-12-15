#!/usr/bin/env python3
"""Map a skill for review: its files and sizes, the paths it points to and whether they exist,
and a rough share of each text file that is history.

Usage:
  skill_map.py <skill-folder> [--root <repo-root>] [--also <dir> ...] [--grep <phrase> ...] [--json]

Besides the outgoing pointers it reports:
  - the description: its length (the Agent Skills spec caps it at 1024 characters, and a listing
    may cut a long one, hiding whatever trigger phrases sit past the cut);
  - incoming references: files in --root and every --also folder (a sibling repo) that name the
    skill, outside the skill folder. A rule moved out of a skill most often survives there;
  - with --grep: every line in the skill, --root and --also that contains a phrase, so a rule
    restated in several places can be checked in one pass.

Pointers are paths that look like files (contain a slash or end in a known extension), found in
backtick spans, markdown links and fenced code blocks. A span with spaces (a command such as
`python3 <script> --flag`) and every code-block line is split into words, and each word that
is a plain file path (letters, digits, . - / ~, ending in a known extension) is checked. Each is looked for next to the file that names it, in the skill folder, and
at the repository root. A bare file name (no slash) is also looked for anywhere in the skill
folder; if it is not there it is listed as "not checked", because bare names are often files a
run produces (script.md, report.md) rather than pointers. Only paths with a slash count as
missing. URLs, globs, placeholders (<...>) and shell variables are skipped.

History share is a heuristic: lines that are struck through (~~...~~), dated change notes (a date
followed within 40 characters by changed / replaced / superseded / removed / 改 / 作废 / 推翻 /
取代 / 拿掉), or sit under a heading that says the section is an old copy (history / old / 旧版 /
原文 / 全文 / 作废 / superseded). Use it to see where
history piles up, not as an exact number.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

TEXT_EXT = {'.md', '.py', '.sh', '.json', '.txt', '.yaml', '.yml', '.toml'}
FILE_EXT = TEXT_EXT | {'.png', '.mp4', '.html', '.csv', '.srt', '.tsv'}
TICK = re.compile(r'`([^`\n]+)`')
LINK = re.compile(r'\]\(([^)\s]+)\)')
WORD_PATH = re.compile(r'[\w.\-/~]+')
DATE_NOTE = re.compile(
    r'20\d\d-\d\d-\d\d.{0,40}(changed|replaced|superseded|removed|改|作废|推翻|取代|拿掉)', re.I)
# "old" counts only as a heading's first word or before a word for a copy ("## Old rules",
# "## The old version"), not in "## Level 2: old vs new". One space after the hashes, so " *" and
# ".*" never compete for the same spaces (that backtracking is quadratic on a long line).
OLD_HEADING = re.compile(
    r'^#{2,6} (?: *old\b|.*(\bhistory\b|\bold (rules?|versions?|cop(y|ies)|text|wording)\b'
    r'|旧版|原文|全文|作废|superseded))', re.I)


def repo_root(start):
    try:
        out = subprocess.run(['git', '-C', str(start), 'rev-parse', '--show-toplevel'],
                             capture_output=True, text=True, timeout=10)
        if out.returncode == 0:
            return Path(out.stdout.strip())
    except (OSError, subprocess.SubprocessError):
        pass
    return Path.cwd()


def first_segment_exists(base, here, skill, root):
    first = base.split('/')[0]
    return any((d / first).exists() for d in (here, skill, root))


def looks_like_path(s):
    s = s.strip()
    if not s or ' ' in s or s.startswith(('http://', 'https://', 'mailto:', '#')):
        return False
    if any(c in s for c in '*<>{}$|') or s.startswith(('-', '/')) and s.count('/') < 2:
        return False
    base = s.split('#')[0].split(':')[0]
    return '/' in base or Path(base).suffix in FILE_EXT


def is_pointer(raw, here, skill, root):
    """A slash with no extension is often prose (80/20, and/or, Cache/effect inside a sentence).
    Count it as a pointer only when its first segment exists, it starts like a path, or it ends
    with a slash."""
    base = raw.strip().split('#')[0].split(':')[0]
    if Path(base).suffix in FILE_EXT or base.startswith(('~', '.', '/')) or base.endswith('/'):
        return True
    if re.fullmatch(r'[\d/]+', base):
        return False
    return first_segment_exists(base, here, skill, root)


def description_of(skill_md):
    text = skill_md.read_text(encoding='utf-8', errors='replace')
    m = re.match(r'^---\n(.*?)\n---', text, re.S)
    if not m:
        return None
    d = re.search(r'^description:\s*(.*?)(?=^\w[\w-]*:|\Z)', m.group(1), re.S | re.M)
    return d.group(1).strip().strip('"\'') if d else None


def grep(dirs, needle, exclude=None, limit=80):
    hits = []
    for d in dirs:
        if not d or not Path(d).is_dir():
            continue
        try:   # git grep (tracked and untracked, honours .gitignore); plain grep outside a repo
            r = subprocess.run(['git', '-C', str(d), 'grep', '--untracked', '-n', '-I', '-F', '-e', needle, '--', '.',
                                ':!*.json', ':!*.srt', ':!*.tsv'],
                               capture_output=True, text=True, timeout=30)
            if r.returncode not in (0, 1):
                r = subprocess.run(['grep', '-rnIF', '--exclude=*.json', '--exclude=*.srt', '--exclude=*.tsv',
                                    '-e', needle, '--', '.'], cwd=str(d), capture_output=True, text=True, timeout=30)
            lines = r.stdout.splitlines() if r.returncode in (0, 1) else []
            lines = [l[2:] if l.startswith('./') else l for l in lines]
        except (OSError, subprocess.SubprocessError):
            lines = []
        for line in lines:
            path = Path(d) / line.split(':', 1)[0]
            if exclude and str(path.resolve()).startswith(str(exclude) + os.sep):
                continue
            hits.append(f'{path}:{line.split(":", 2)[1]}: {line.split(":", 2)[2].strip()[:120]}')
    return hits[:limit], len(hits)


def candidates(raw, here, skill, root):
    p = raw.split('#')[0]
    p = re.sub(r':\d+(-\d+)?$', '', p)            # file:line
    p = os.path.expanduser(p)
    if os.path.isabs(p):
        return [Path(p)]
    return [here / p, skill / p, root / p]


def history_share(lines):
    hist, in_old, old_level = 0, False, 0
    for line in lines:
        m = re.match(r'^(#{1,6}) ', line)
        if m:
            level = len(m.group(1))
            if OLD_HEADING.match(line):
                in_old, old_level = True, level
            elif in_old and level <= old_level:
                in_old = False
        if in_old or '~~' in line or DATE_NOTE.search(line):
            hist += 1
    return hist


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('skill')
    ap.add_argument('--root')
    ap.add_argument('--also', action='append', default=[], help='another folder to search for references (a sibling repo); repeatable')
    ap.add_argument('--grep', action='append', default=[], help='list every line with this phrase in the skill, --root and --also; repeatable')
    ap.add_argument('--json', action='store_true')
    a = ap.parse_args()
    skill = Path(a.skill).resolve()
    if not (skill / 'SKILL.md').is_file():
        reason = f'no SKILL.md in {skill}'
        print(json.dumps({'ok': False, 'reason': reason}) if a.json else f'error: {reason}')
        sys.exit(1)
    root = Path(a.root).resolve() if a.root else repo_root(skill)

    files, pointers, names = [], {}, set()
    for f in sorted(p for p in skill.rglob('*') if p.is_file() and '__pycache__' not in p.parts):
        rel = str(f.relative_to(skill))
        if f.suffix not in TEXT_EXT:
            files.append({'file': rel, 'bytes': f.stat().st_size})
            continue
        text = f.read_text(encoding='utf-8', errors='replace')
        lines = text.split('\n')
        entry = {'file': rel, 'lines': len(lines), 'bytes': len(text.encode('utf-8'))}
        if f.suffix == '.md':
            h = history_share(lines)
            entry['history_lines'] = h
            entry['history_pct'] = round(100 * h / max(1, len(lines)))
        files.append(entry)
        fenced = False
        for n, line in enumerate(lines, 1):
            if line.lstrip().startswith('```'):
                fenced = not fenced
                continue
            raws = LINK.findall(line)
            spans = [line] if fenced and f.suffix == '.md' else TICK.findall(line)
            for span in spans:
                if ' ' in span.strip() or fenced:
                    # a command or a code line: only words that are plainly file paths
                    raws += [w for w in (x.strip('"\'(),;`') for x in span.split())
                             if WORD_PATH.fullmatch(w) and Path(w).suffix in FILE_EXT]
                else:
                    raws.append(span)
            for raw in raws:
                if not looks_like_path(raw) or not is_pointer(raw, f.parent, skill, root):
                    continue
                key = raw.strip()
                found = next((c for c in candidates(key, f.parent, skill, root) if c.exists()), None)
                bare = '/' not in key.split('#')[0]
                if not found and bare:
                    found = next(iter(skill.rglob(key.split('#')[0].split(':')[0])), None)
                if not found and bare:
                    names.add(key)  # a bare file name (often a per-run output); not checked
                    continue
                pt = pointers.setdefault(key, {'path': key, 'exists': bool(found), 'from': []})
                if found:
                    pt['exists'] = True
                    pt['resolved'] = str(found)
                pt['from'].append(f'{rel}:{n}')

    desc = description_of(skill / 'SKILL.md') or ''
    late = [(m.start(), m.group(0)) for m in re.finditer(r'「[^」]{1,30}」|"[^"]{2,40}"', desc) if m.start() > 1024]
    dirs = [root] + [Path(x).resolve() for x in a.also]
    name = skill.name
    incoming, n_in = grep(dirs, name, exclude=skill)
    greps = {g: grep([skill] + dirs, g) for g in a.grep}
    out = {'ok': True, 'skill': str(skill), 'root': str(root), 'files': files,
           'description_chars': len(desc), 'description_late_phrases': [t for _, t in late],
           'incoming': incoming, 'incoming_total': n_in,
           'grep': {g: {'hits': h, 'total': n} for g, (h, n) in greps.items()},
           'pointers': sorted(pointers.values(), key=lambda p: (p['exists'], p['path'])),
           'missing': sorted(p['path'] for p in pointers.values() if not p['exists']),
           'bare_names_not_checked': sorted(names)}
    if a.json:
        print(json.dumps(out, ensure_ascii=False, indent=1))
        return
    print(f'skill: {skill}\nroot:  {root}\n\nfiles')
    for e in files:
        size = f"{e['lines']:>5} lines" if 'lines' in e else f"{e['bytes']:>8} B"
        hist = f"  history ~{e['history_pct']}%" if 'history_pct' in e else ''
        print(f'  {e["file"]:<45} {size}{hist}')
    print(f'\nmissing pointers ({len(out["missing"])})')
    for p in out['pointers']:
        if not p['exists']:
            print(f'  {p["path"]:<45} from {", ".join(p["from"][:3])}')
    print(f'\nbare file names not checked ({len(names)}): ' + ', '.join(sorted(names)[:15])
          + (' …' if len(names) > 15 else ''))
    print(f'\ndescription: {len(desc)} characters' + ('  <<< over 1024: the spec limit; a listing may cut it' if len(desc) > 1024 else ''))
    if late:
        print('  trigger phrases past character 1024 (may never be seen): ' + ', '.join(t for _, t in late[:12]))
    print(f'\nincoming references to "{name}" outside the skill ({n_in}' + (f', first {len(incoming)}' if n_in > len(incoming) else '') + ')')
    for h in incoming:
        print(f'  {h}')
    for g, (h, n) in greps.items():
        print(f'\ngrep "{g}" ({n}' + (f', first {len(h)}' if n > len(h) else '') + ')')
        for line in h:
            print(f'  {line}')
    found = [p for p in out['pointers'] if p['exists']]
    print(f'\npointers found ({len(found)})')
    for p in found:
        print(f'  {p["path"]}')


if __name__ == '__main__':
    main()
