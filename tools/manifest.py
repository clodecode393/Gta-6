#!/usr/bin/env python3
"""manifest.py <Game folder>            files.json (for the game) and files.lst (for the installer): size and SHA-256 of every file
manifest.py --update <Game folder> <version> <engine> <base url>    the list of updates, to standard output"""
import sys, os, json, hashlib
SKIP = ('saves/', 'config/', 'files.json', 'files.lst', 'assets/music/')
def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''): h.update(b)
    return h.hexdigest()
def files(d):
    out = {}
    for r, _, fs in os.walk(d):
        for f in sorted(fs):
            p = os.path.join(r, f); q = os.path.relpath(p, d).replace(os.sep, '/')
            if not q.startswith(SKIP): out[q] = {'sha256': sha(p), 'size': os.path.getsize(p)}
    return dict(sorted(out.items()))
if sys.argv[1] == '--update':
    d, v, eng, url = sys.argv[2:6]; p = os.path.join(d, 'SanMirado.pck')
    print(json.dumps({'v': v, 'engine': eng, 'pck': {'url': url + '/SanMirado.pck', 'size': os.path.getsize(p), 'sha256': sha(p)}}, indent=1))
else:
    d = sys.argv[1]; l = files(d)
    json.dump({'files': l}, open(os.path.join(d, 'files.json'), 'w'), indent='\t')
    open(os.path.join(d, 'files.lst'), 'w', newline='\n').write(''.join('%s  %s\n' % (x['sha256'], f) for f, x in l.items()))
    print(len(l), 'files')
