#!/usr/bin/env python3
"""The texts cut into units a translator works with (single lines, list items), in the order of the scripts."""
import re, json, os, collections, extract
SEP = re.compile(r'(\n| • |  ▸|◂ |● )')

def data_texts():
    out = []
    def walk(x):
        if isinstance(x, str):
            if extract.CYR.search(x): out.append(x)
        elif isinstance(x, list):
            for y in x: walk(y)
        elif isinstance(x, dict):
            for y in x.values(): walk(y)
    for f in ('dialogue', 'barks'):
        walk(json.load(open(os.path.join(extract.ROOT, 'data', f + '.json'), encoding='utf-8')))
    return out

def sources():
    s = extract.strings()
    for t in data_texts(): s.setdefault(t, 'data')
    return s

def units(src=None):
    u = collections.OrderedDict()
    s = src or sources()
    for t in sorted(s, key=lambda x: s[x]):
        for l in SEP.split(t):
            l = l.strip()
            if extract.CYR.search(l): u.setdefault(l, s[t])
    return u

if __name__ == '__main__':
    import sys
    H = os.path.dirname(os.path.abspath(__file__))
    en = json.load(open(os.path.join(H, 'en.json'), encoding='utf-8'))
    u = units()
    if sys.argv[1] == '--new':
        for t in u:
            if t not in en: print(t)
    elif sys.argv[1] == '--add':           # a file of lines «Russian=English»; texts the game no longer has are dropped
        for l in open(sys.argv[2], encoding='utf-8'):
            if '=' not in l: continue
            r, e = l.rstrip('\n').split('=', 1)
            ph = lambda x: re.findall('%[-+0-9.]*[sdfx%]', x)
            if r not in u: print('not in the game:', r)
            elif ph(r) != ph(e): print('placeholders:', r, '|', e)
            else: en[r] = e
        en = {t: en[t] for t in u if t in en}
        json.dump(en, open(os.path.join(H, 'en.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
        print(len(en), 'known,', sum(t not in en for t in u), 'missing')
