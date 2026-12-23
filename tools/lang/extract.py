#!/usr/bin/env python3
"""Collects every Russian text the game shows: string literals of the scripts, comments and tests left out."""
import os, re, json, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'game')
SKIP = ('net_filter.gd', 'lang_pack.gd', 'autotest.gd', 'life_test.gd', 'qa_test.gd', 'empire_test.gd', 'news_test.gd')
CYR = re.compile('[А-Яа-яЁё]')

def literals(src):
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == '#':
            j = src.find('\n', i)
            i = n if j < 0 else j
        elif c in '"\'':
            q = src[i:i+3] if src[i:i+3] in ('"""', "'''") else c
            j = i + len(q)
            out = []
            while j < n and src[j:j+len(q)] != q:
                if src[j] == '\\':
                    e = src[j+1]
                    out.append({'n': '\n', 't': '\t', '"': '"', "'": "'", '\\': '\\'}.get(e, e) if e != '\n' else '')
                    j += 2
                else:
                    out.append(src[j]); j += 1
            yield ''.join(out)
            i = j + len(q)
        else:
            i += 1

def strings():
    seen = {}
    for base, _, files in sorted(os.walk(os.path.join(ROOT, 'scripts'))):
        for f in sorted(files):
            if not f.endswith('.gd') or f in SKIP or f.endswith('_test.gd'):
                continue
            for s in literals(open(os.path.join(base, f), encoding='utf-8').read()):
                if CYR.search(s):
                    seen.setdefault(s, f)
    return seen

if __name__ == '__main__':
    s = strings()
    print(len(s), sum(map(len, s)))
