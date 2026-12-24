"""The second engine: MADLAD-400 3B-MT by Google (Apache 2.0), converted to CTranslate2 int8, for the languages the Firefox
models do not have. MAD_HOME is a folder with ct/ (the model) and spm.model. Short texts, the labels of the buttons, are
where such a model invents things: for them it makes several versions, translates them back and takes the one that comes
back best; when none does, the English word stays."""
import os, re, json, collections
HOME = os.environ.get('MAD_HOME', '')

def chrf(h, r):
    h, r = h.replace(' ', '').lower(), r.replace(' ', '').lower()
    p = q = k = 0
    for i in range(1, 7):
        a = collections.Counter(h[j:j + i] for j in range(len(h) - i + 1)); c = collections.Counter(r[j:j + i] for j in range(len(r) - i + 1))
        if not a or not c: continue
        m = sum((a & c).values()); p += m / sum(a.values()); q += m / sum(c.values()); k += 1
    return 5 * p / k * q / k / (4 * p / k + q / k) if k and p + q else 0.0

TAILS = re.compile(r"\s*(?:(?:optional, probably does not need a translation|star name|weather (?:condition|forecast)|object name(?: \(optional\))?|Country name|color|Generic|Stencils|Language|@ action|Name|Comment|Description|Title|Keyboard label|unit-format|(?:usa|world|france|spain|italy|mexico|brazil|japan|russia|sudan|caribbean|puertorico|california|australia|canada)_?\. kgm)|City in [A-Z][\w ]*)$")
def clean(t, h):
    """remarks for translators the model learned along with the words"""
    h = re.sub(r'(?<=[^\W\d_A-Za-z\u00c0-\u024f])[A-Za-z][\w .]*$', '', h) if ord(max(h or ' ')) > 0x36f else h      # Latin letters stuck to another alphabet
    if h.startswith(t) and re.search(r'(?:\. kgm|_)$', h): return t
    m = TAILS.search(h)
    return h[:m.start()].strip() if m and m.start() > 0 and m[0].strip().split()[0].lower() not in t.lower() else h

def odd(t, h):
    """something stuck to a name («SigmaName»), or Latin words in another alphabet that were not in the text"""
    if h == t: return False
    if len(h) < 2 and len(t) > 3 or h.endswith(('_', '. kgm')): return True
    if re.match('Ag (freagairt|tabhairt freagra)', h) and not re.search('(?i)answer|respon|repl', t): return True
    if len(t.split()) == 1 and len(t) > 3 and t.lower() in h.lower() and len(h) > len(t) + 3: return True
    if sum(c.isalpha() and ord(c) > 0x36f for c in h) < 3: return False
    return any(w.lower() not in t.lower() for w in re.findall('[A-Za-z]{3,}', h))

class Mad:
    def __init__(self, threads=4):
        import ctranslate2, sentencepiece
        self.sp = sentencepiece.SentencePieceProcessor(model_file=os.path.join(HOME, 'spm.model'))
        self.m = ctranslate2.Translator(os.path.join(HOME, 'ct'), 'cpu', compute_type='int8', inter_threads=1, intra_threads=threads)
    def go(self, tag, texts, beam=1, n=1):
        if not texts: return []
        r = self.m.translate_batch([self.sp.encode('<2%s> %s' % (tag, t), out_type=str) + ['</s>'] for t in texts], beam_size=beam, num_hypotheses=n,
            max_decoding_length=200, max_batch_size=2600 if beam == 1 else 900, batch_type='tokens', repetition_penalty=1.05)
        return [[clean(t, self.sp.decode(h).strip()) for h in x.hypotheses] for t, x in zip(texts, r)]
    def tr(self, tag, texts):
        # (what is done is kept on the disk: a language takes a quarter of an hour, the work may be broken off at any time)
        cache = os.path.join(HOME, 'cache_%s.json' % tag); got = json.load(open(cache, encoding='utf-8')) if os.path.exists(cache) else {}
        def keep():
            json.dump(got, open(cache + '.tmp', 'w', encoding='utf-8'), ensure_ascii=False); os.replace(cache + '.tmp', cache)
        cache2 = cache.replace('cache_', 'sure_'); sure = set(json.load(open(cache2, encoding='utf-8'))) if os.path.exists(cache2) else set()
        for t in got: got[t] = clean(t, got[t])
        for t in [t for t in got if len(t.split()) <= 4 and odd(t, got[t])]: del got[t]
        uniq = [t for t in dict.fromkeys(texts) if t not in got]
        short = [t for t in uniq if len(t.split()) <= 4]
        long_ = sorted([t for t in uniq if len(t.split()) > 4], key=len)
        for i in range(0, len(long_), 800):
            self.long(tag, long_[i:i + 800], got); keep(); print(tag, 'long', i + 800, 'of', len(long_), flush=True)
        for i in range(0, len(short), 600):
            self.short(tag, short[i:i + 600], got); keep(); print(tag, 'short', i + 600, 'of', len(short), flush=True)
        # now and then the machine tells something else altogether: everything goes back into English once
        rest = sorted([t for t in dict.fromkeys(texts) if len(t.split()) > 4 and t not in sure and got[t] != t], key=len)
        for i in range(0, len(rest), 800):
            self.check(tag, rest[i:i + 800], got); keep(); sure.update(rest[i:i + 800])
            json.dump(sorted(sure), open(cache2, 'w', encoding='utf-8'), ensure_ascii=False); print(tag, 'checked', i + 800, 'of', len(rest), flush=True)
        return [got[t] for t in texts]
    def check(self, tag, part, got):
        score = {t: chrf(b[0], t) - (0.3 if odd(t, got[t]) else 0.0) for t, b in zip(part, self.go('en', [got[t] for t in part]))}
        bad = [t for t in part if score[t] < 0.36]
        hs = [x for x in self.go(tag, bad, 4, 2)]; back = self.go('en', [h or '-' for x in hs for h in x]); k = left = 0
        for t, x in zip(bad, hs):
            for h in x:
                s = chrf(back[k][0], t) - (0.3 if odd(t, h) else 0.0); k += 1
                if s > score[t] and len(h) <= 3.2 * len(t) + 20: score[t] = s; got[t] = h
            if score[t] < 0.24: got[t] = t; left += 1
        print(tag, 'doubtful', len(bad), 'left in English', left, flush=True)
    def long(self, tag, part, got):
        for t, h in zip(part, self.go(tag, part)): got[t] = h[0]
        bad = [t for t in part if len(got[t]) > 3.2 * len(t) + 20 or len(got[t]) < 0.15 * len(t) or re.search(r'(.{4,}?)\1{3,}', got[t])]
        for t, h in zip(bad, self.go(tag, bad, 4)): got[t] = h[0] if len(h[0]) <= 3.2 * len(t) + 20 and not re.search(r'(.{4,}?)\1{3,}', h[0]) else t
    def short(self, tag, part, got):
        hs = [[h for h in dict.fromkeys(x) if h and len(h) < 4 * len(t) + 16][:3] for t, x in zip(part, self.go(tag, part, 2, 2))]
        back = self.go('en', [h for x in hs for h in x]); k = 0
        for t, x in zip(part, hs):
            best = (0.0, t)
            for j, h in enumerate(x):
                s = chrf(back[k][0], t) - 0.04 * j - (0.25 if h.lower() == t.lower() else 0.0) - (0.4 if odd(t, h) else 0.0); k += 1
                if s > best[0]: best = (s, h)
            got[t] = best[1] if best[0] >= 0.32 else t
