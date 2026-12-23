"""The second engine: MADLAD-400 3B-MT by Google (Apache 2.0), converted to CTranslate2 int8, for the languages the Firefox
models do not have. MAD_HOME is a folder with ct/ (the model) and spm.model. Short texts, the labels of the buttons, are
where such a model invents things: for them it makes several versions, translates them back and takes the one that comes
back best; when none does, the English word stays."""
import os, re, collections
HOME = os.environ.get('MAD_HOME', '')

def chrf(h, r):
    h, r = h.replace(' ', '').lower(), r.replace(' ', '').lower()
    p = q = k = 0
    for i in range(1, 7):
        a = collections.Counter(h[j:j + i] for j in range(len(h) - i + 1)); c = collections.Counter(r[j:j + i] for j in range(len(r) - i + 1))
        if not a or not c: continue
        m = sum((a & c).values()); p += m / sum(a.values()); q += m / sum(c.values()); k += 1
    return 5 * p / k * q / k / (4 * p / k + q / k) if k and p + q else 0.0

class Mad:
    def __init__(self, threads=4):
        import ctranslate2, sentencepiece
        self.sp = sentencepiece.SentencePieceProcessor(model_file=os.path.join(HOME, 'spm.model'))
        self.m = ctranslate2.Translator(os.path.join(HOME, 'ct'), 'cpu', compute_type='int8', inter_threads=1, intra_threads=threads)
    def go(self, tag, texts, beam=1, n=1):
        if not texts: return []
        r = self.m.translate_batch([self.sp.encode('<2%s> %s' % (tag, t), out_type=str) + ['</s>'] for t in texts], beam_size=beam, num_hypotheses=n,
            max_decoding_length=200, max_batch_size=2600 if beam == 1 else 900, batch_type='tokens', repetition_penalty=1.05)
        return [[self.sp.decode(h).strip() for h in x.hypotheses] for x in r]
    def tr(self, tag, texts):
        uniq = list(dict.fromkeys(texts)); got = {}
        short = [t for t in uniq if len(t.split()) <= 4]
        long_ = [t for t in uniq if len(t.split()) > 4]
        for t, h in zip(long_, self.go(tag, long_)): got[t] = h[0]
        bad = [t for t in long_ if len(got[t]) > 3.2 * len(t) + 20 or len(got[t]) < 0.15 * len(t) or re.search(r'(.{4,}?)\1{3,}', got[t])]
        for t, h in zip(bad, self.go(tag, bad, 4)): got[t] = h[0] if len(h[0]) <= 3.2 * len(t) + 20 and not re.search(r'(.{4,}?)\1{3,}', h[0]) else t
        for i in range(0, len(short), 600):
            part = short[i:i + 600]
            hs = [[h for h in dict.fromkeys(x) if h and len(h) < 4 * len(t) + 16][:3] for t, x in zip(part, self.go(tag, part, 3, 3))]
            back = self.go('en', [h for x in hs for h in x]); k = 0
            for t, x in zip(part, hs):
                best = (0.0, t)
                for j, h in enumerate(x):
                    s = chrf(back[k][0], t) - 0.04 * j - (0.25 if h.lower() == t.lower() else 0.0); k += 1
                    if s > best[0]: best = (s, h)
                got[t] = best[1] if best[0] >= 0.32 else t
        return [got[t] for t in texts]
