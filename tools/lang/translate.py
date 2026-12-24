#!/usr/bin/env python3
"""English -> every other language with the offline Firefox models. Keeps numbers, %s and signs in place."""
import os, re, sys, json, hashlib, unicodedata
H = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(H, '..', '..', 'game', 'lang')
MT = os.environ.get('MT_HOME', '')
CYRILLIC = ('uk', 'be', 'bg', 'sr', 'mk')
PH = re.compile(r'%[-+0-9.]*[sdfx%]')
MASK = ['371', '482', '593', '614', '725', '836', '947', '158', '269', '813', '924', '735']
LEAD = re.compile(r'^(?:[^\w%\[({"$“]|_)*')
TAIL = re.compile(r'(?:\s*[:…→◂▸]+\s*|\s+)$')
NAMES = set('Marcus Elena Dave Carmen Ollie Rita Samir Greta Tony Louise Victor Aisha Anna Lucia Olga Emily Rosa Chloe Eva Martha Jane Pauline Isabelle Teresa Sophie Gloria Ines Diego Tom Luis Henry Max Pablo Oscar Gleb Sam Juan Neil Eddie Mark Bruno Ramos Wallace Bell Ortega Krueger Hill Moreno Fletcher Sanchez Becker Lawson Duval Parker Vega Cole Rivas Alex Felix Mika Nina Holt Kane Mia Artem Leo Vera Sal WASD'.split()) | {
    'Marco Vega', 'Irina Sato', 'Dan Holloway', 'Luca Ferraro', 'Anya Kovacs', 'Theo Barnes', 'Nico Ramos', 'Jade Winters', 'Oleg Marchenko', 'Sam Okafor', 'Clara Lind', 'Rick Stone', 'Mia Torres', 'Victor Grey',
    'Yuna Pak', 'Bill Carter', 'Pasha Orlov', 'Greta Nilsen', 'Hugo Mendez', 'Leah Chen', 'Adam Novak', 'Sonya Bell', 'Kai Andersen', 'Ray Morgan', 'Tropic Cola', 'Palma Bank', 'Rapira', 'Strela Auto', 'TROPIC COLA', 'CASTILLO CUSTOMS', 'PALMA BANK', 'MIRADO PLAZA', 'RADIO LAGUNA', 'Laguna Racing', 'Tornado Motorsport', 'X-Proto', 'GT Mirado',
    'Nina Ortega', 'Victor Kane', 'Felix Arroyo', 'Domingo Rivas', 'Ray Castillo', 'Alcantara', 'San Mirado', 'SAN MIRADO', 'Castillo Customs', 'Pueblo Seco', 'Laguna', 'Castillo', 'Vesper GT', 'Neon FM 101.5', 'Beat City 98.7',
    'Sol Latino 105.2', 'Chill Wave 89.1', 'Rock Highway 94.3', 'Synthwave', 'Hip-hop', 'Laguna Bay', 'Sierra Verde', 'Eldorado Hills', 'Mirado Express', 'GLONASS'}

TAG = {}                    # code of the game -> tag of the second engine where they differ
HINTS = dict(l.rstrip('\n').split('=', 1) for l in open(os.path.join(H, 'hints.txt'), encoding='utf-8') if '=' in l)
RULES = [(re.compile(a), b) for a, b in [(r'\bSpeedway\b', 'Autodrome'), (r'\bspeedway\b', 'autodrome'), (r'\bSPEEDWAY\b', 'AUTODROME'), (r'\b([Tt])est driver\b', r'\1est pilot'), (r'\bstands with spectators\b', 'grandstands full of spectators'),
    (r'\bspeed straight\b', 'high-speed straight road'), (r'\bSpeed [Ss]traight\b', 'High-speed straight road'), (r'\bSPEED STRAIGHT\b', 'HIGH-SPEED STRAIGHT ROAD'), (r'\b([Tt])ime attacks?\b', r'\1imed race'),
    (r'^Drivers?$', 'Racing drivers'), (r'\bdrivers and mechanics\b', 'racing drivers and mechanics'), (r'\bset-?ups?\b', 'car settings'), (r'\b[Pp]rogrammes\b', 'Tests'), (r'\b(?<!race )circuit\b', 'race track'), (r'\bCircuit\b', 'Race track'), (r'\bcones\b', 'traffic cones'), (r'\bCones\b', 'Traffic cones'), (r'\bcone hit\b', 'traffic cone hit'),
    (r'\b(?<!street )race\b(?! car|track)', 'car race'), (r'^Race\b(?! car)', 'Car race'), (r'\b(?<!fuel )tank\b', 'fuel tank'), (r'\btyres\b', 'car tyres'),
    (r'\brims\b', 'wheel rims'), (r'\bshift\b', 'work shift'), (r'\bthe hood\b', 'the car hood'), (r'\bset-up\b', 'settings'), (r'\bmarker\b', 'map marker'),
    (r'\bNo\. (?=%)', 'number '), (r'\blvl\b\.?', 'level')]]
# short units stay as they are; only where the alphabet differs they are written the local way
UNIT = re.compile(r'(?<![\w/])(km/h|km|kg|hp|mm|min|bar|rpm|m|s|h|l)(?![\w/])')
UNITS = {'uk': {'km/h': 'км/год', 'km': 'км', 'kg': 'кг', 'hp': 'к.с.', 'mm': 'мм', 'min': 'хв', 'bar': 'бар', 'rpm': 'об/хв', 'm': 'м', 's': 'с', 'h': 'год', 'l': 'л'},
    'be': {'km/h': 'км/г', 'km': 'км', 'kg': 'кг', 'hp': 'к.с.', 'mm': 'мм', 'min': 'хв', 'bar': 'бар', 'rpm': 'аб/хв', 'm': 'м', 's': 'с', 'h': 'г', 'l': 'л'},
    'bg': {'km/h': 'км/ч', 'km': 'км', 'kg': 'кг', 'hp': 'к.с.', 'mm': 'мм', 'min': 'мин', 'bar': 'бар', 'rpm': 'об/мин', 'm': 'м', 's': 'с', 'h': 'ч', 'l': 'л'},
    'sr': {'km/h': 'км/ч', 'km': 'км', 'kg': 'кг', 'hp': 'КС', 'mm': 'мм', 'min': 'мин', 'bar': 'бар', 'rpm': 'о/мин', 'm': 'м', 's': 'с', 'h': 'ч', 'l': 'л'},
    'mk': {'km/h': 'км/ч', 'km': 'км', 'kg': 'кг', 'hp': 'КС', 'mm': 'мм', 'min': 'мин', 'bar': 'бар', 'rpm': 'врт/мин', 'm': 'м', 's': 'с', 'h': 'ч', 'l': 'л'}}
HP = {'pl': 'KM', 'de': 'PS', 'fr': 'ch', 'es': 'CV', 'it': 'CV', 'pt': 'cv', 'ca': 'CV', 'gl': 'CV', 'cs': 'k', 'sk': 'k', 'sv': 'hk', 'nb': 'hk', 'da': 'hk', 'fi': 'hv', 'nl': 'pk', 'af': 'pk', 'tr': 'BG', 'hu': 'LE',
    'ro': 'CP', 'hr': 'KS', 'bs': 'KS', 'sl': 'KM', 'et': 'hj', 'lt': 'AG', 'lv': 'ZS', 'ja': '馬力', 'zh': '马力', 'zh_hant': '馬力', 'ko': '마력', 'id': 'PK', 'ms': 'kk'}

def units(lang, en):
    """a text that is nothing but numbers and units: no work for the machine"""
    if re.search('[A-Za-z]', UNIT.sub('', PH.sub('', en))) or not re.search('[A-Za-z]', PH.sub('', en)): return None
    return UNIT.sub(lambda m: UNITS.get(lang, {'hp': HP.get(lang, 'hp')}).get(m[0], m[0]), numbered(en))

## what the machine reads: English that cannot be misunderstood
def clear(ru, en):
    if ru in HINTS: return HINTS[ru]
    for a, b in RULES: en = a.sub(b, en)
    return en

def mask(en):
    k = [0]; ph = []
    def f(m):
        if m[0] == '%%': return '%'
        ph.append(m[0]); k[0] += 1
        return MASK[k[0] - 1]
    return PH.sub(f, en), ph

def plain_digits(s):
    return ''.join(str(unicodedata.digit(c)) if c.isdigit() and not c.isascii() and unicodedata.digit(c, None) is not None else c for c in s)

def prepare(en):
    m, ph = mask(en)
    lead = LEAD.match(m)[0]; core = m[len(lead):]
    t = TAIL.search(core); tail = t[0] if t else ''
    if tail: core = core[:-len(tail)]
    up = core.isupper() and len(core) > 3 and re.search(r'[A-Z]{3}', core)
    if up: core = core.capitalize()
    return lead, core, tail, bool(up), ph

def restore(text, lead, tail, up, n):
    text = plain_digits(text.strip())
    if n:
        for i in range(n):
            if len(re.findall(r'(?<!\d)' + MASK[i] + r'(?!\d)', text)) != 1: return None
        for i in range(n):
            text = re.sub(r'(?<!\d)' + MASK[i] + r'(?!\d)', '{%d}' % (i + 1), text)
    if up: text = text.upper()
    return lead + text + tail

def numbered(en):
    k = [0]
    def f(m):
        if m[0] == '%%': return '%'
        k[0] += 1
        return '{%d}' % k[0]
    return PH.sub(f, en)

def keep(ru, en):
    return en in NAMES or len(ru) <= 1 or not re.search(r'[A-Za-z]{2}', PH.sub('', en))

def state():
    """what the files in game/lang were made from: unit -> English the machine read"""
    p = os.path.join(H, 'done.json')
    return json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}

def load_lang(lang):
    k, p = os.path.join(OUT, 'keys.json'), os.path.join(OUT, lang + '.json')
    if not os.path.exists(k) or not os.path.exists(p): return {}
    keys, x = json.load(open(k, encoding='utf-8')), json.load(open(p, encoding='utf-8'))
    return dict(zip(keys, x['t'])) if len(keys) == len(x['t']) else {}

def save(lang, keys, text):
    k = json.dumps(keys, ensure_ascii=False)
    json.dump({'n': len(keys), 'k': hashlib.md5(k.encode()).hexdigest(), 't': [text[r] for r in keys]}, open(os.path.join(OUT, lang + '.json.new'), 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'), indent=0)

def by_hand(lang):
    """core.txt: the words of the main menu; fixes.json: anything else"""
    out, head = {}, []
    for l in open(os.path.join(H, 'core.txt'), encoding='utf-8'):
        c = l.rstrip('\n').split('|')
        if c[0] == '': head = c[1:]
        elif c[0] == lang: out.update((k, v.upper() if k.isupper() else v) for k, v in zip(head, c[1:]))
    p = os.path.join(H, 'fixes.json')
    if os.path.exists(p): out.update(json.load(open(p, encoding='utf-8')).get(lang, {}))
    return out

def tidy(t, e):
    """remains of web pages and broken letters: «& # 160;», «& amp;», half a letter; what cannot be repaired stays English"""
    t = re.sub(r'\s*&\s*#\s*(?:160|xa0)\s*;?\s*(?=[!?.,:;)។៖៕]|$)', '', t, flags=re.I)
    t = re.sub(r'\s*&\s*(?:#\s*(?:160|xa0)|nbsp)\s*;?\s*', ' ', t, flags=re.I)
    for a, b in (('amp', '&'), ('quot', '"'), ('apos', "'"), ('lt', '<'), ('gt', '>')): t = re.sub(r'&\s*%s\s*;' % a, b, t, flags=re.I)
    if '\ufffd' in t or any(c in t and c not in e for c in '♪↩⁇⒒') or re.search(r'&\s*#\s*\d+', t): return numbered(e)
    loop = r'(.{2,12}?)\1{4,}|([^\W\d_])\2{5,}'          # the machine got stuck on a syllable
    if len(t) > 12 and re.search(loop, t) and not re.search(loop, e): return numbered(e)
    if re.search(r'0{7}', t) and not re.search(r'0{7}', e): return numbered(e)
    return t

def run(lang, en, tr):
    old, done = load_lang(lang), state()
    text, todo = {}, []
    for ru, e0 in en.items():
        if ru == 'а': text[ru] = ''
        elif units(lang, e0) is not None:
            text[ru] = units(lang, e0)
        elif keep(ru, e0):
            text[ru] = numbered(ru) if lang in CYRILLIC and len(ru) > 1 and not re.search('[ыэъё]', ru.lower() if lang != 'be' else '') else numbered(e0)
        elif old.get(ru, '').strip() and done.get(ru) == clear(ru, e0):
            text[ru] = old[ru]
        else:
            todo.append(ru)
    if todo:
        # gaps of several spaces and the names of cars are kept, the machine gets what is between them
        jobs = []                                   # (unit, [text or index of a job]) 
        pre = []
        for r in todo:
            en1 = clear(r, en[r]); k = 0; bits = []
            car = re.match(r'^([A-Z][\w\-.]*(?: [A-Z0-9][\w\-.]*)*) \((.+)\)$', en1)
            car = car if car and r.startswith(car[1]) else None
            for bit in ([car[1], ' (', car[2], ')'] if car else re.split(r'(\s{2,})', en1)):
                p = prepare(bit)
                if (car and bit != car[2]) or not re.search('[A-Za-z]', PH.sub('', bit)) or units(lang, bit) is not None:
                    bits.append((units(lang, bit) or numbered(bit), k))
                else:
                    bits.append((len(pre), k)); pre.append(p)
                k += len(p[4])
            jobs.append((r, bits))
        res = tr([p[1] for p in pre])
        done_bits, again = [], []
        for i, (p, x) in enumerate(zip(pre, res)):
            t = restore(x, p[0], p[2], p[3], len(p[4]))
            if t is None or not x.strip() or len(x) > 6 * len(p[1]) + 40: again.append(i); t = ''
            done_bits.append(t)
        # a number got lost: the pieces between the numbers one by one (all of them go to the machine together)
        split = {i: re.split('(' + '|'.join(MASK[:max(len(pre[i][4]), 1)]) + ')', pre[i][1]) for i in again}
        words = list(dict.fromkeys(b for bits in split.values() for b in bits if re.search(r'[A-Za-z]{2}', b) and b not in MASK))
        got = dict(zip(words, tr([w.strip() for w in words]))) if words else {}
        for i in again:
            p, bits = pre[i], split[i]
            out = ''
            for b in bits:
                if b in MASK: out += '{%d}' % (MASK.index(b) + 1)
                elif b in got: out += re.match(r'\s*', b)[0] + got[b].strip() + re.search(r'\s*$', b)[0]
                else: out += b
            if not out.strip():            # silence: once more as a sentence, else in English
                out = tr([p[1].lower() + '!'])[0].strip(' !.¡') or p[1]
            done_bits[i] = p[0] + (out.upper() if p[3] else out) + p[2]
        shift = lambda t, k: re.sub(r'\{(\d+)\}', lambda m: '{%d}' % (int(m[1]) + k), t)
        for r, bits in jobs:
            text[r] = ''.join(shift(b if isinstance(b, str) else done_bits[b], k) for b, k in bits)
        print(lang, 'translated', len(todo), 'in pieces', len(again), flush=True)
    for ru in text: text[ru] = tidy(text[ru], en[ru])
    for ru, t in text.items():         # a dash or a full stop that the English text does not have
        if not re.match(r'\s*[-–—]', en[ru]): t = re.sub(r'^[-–—] ', '', t)
        if len(en[ru]) < 30 and not re.search(r'[.!?…]\s*$', en[ru]) and '.' not in en[ru]: t = re.sub(r'(?<=\w\w)[.。]$', '', t)
        if re.match(r'[A-ZА-ЯЁ][a-zа-яё]', ru) and re.match(r'[A-Z]', en[ru]) and t[:1].islower(): t = t[0].upper() + t[1:]
        text[ru] = t
    hand = by_hand(lang)
    low = {k.lower(): v for k, v in hand.items()}
    for ru in text:                          # also «✕ Закрыть», «НАСТРОЙКИ», «Настройки:»
        m = re.match(r'^([^\w%{]*)(.*?)([^\w%}]*)$', ru, re.S)
        if ru in hand: text[ru] = hand[ru]
        elif ru != 'а' and m[2].lower() in low and len(m[2]) > 1:
            t = low[m[2].lower()].rstrip(':')
            text[ru] = m[1] + (t.upper() if m[2].isupper() else t.lower() if m[2].islower() and lang != 'de' else t) + m[3]
    save(lang, list(en), text)

def english():
    en = json.load(open(os.path.join(H, 'en.json'), encoding='utf-8'))
    en['а'] = ''
    return en

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    en = english()
    if sys.argv[1] == 'one':       # one language in this process
        lang = sys.argv[2]
        sys.path.insert(0, MT); import mt
        m = mt.load('en-' + lang, int(os.environ.get('THREADS', '1')))
        run(lang, en, lambda t: mt.tr(m, t) if t else [])
        sys.exit()
    if sys.argv[1] == 'mad':       # languages of the second engine, one after the other; «put» puts them in place at once (new ones)
        sys.path.insert(0, H); import mad
        m = mad.Mad(int(os.environ.get('THREADS', '4')))
        for lang in [a for a in sys.argv[2:] if a != 'put']:
            run(lang, en, lambda t: m.tr(TAG.get(lang, lang), t))
            if 'put' in sys.argv: os.replace(os.path.join(OUT, lang + '.json.new'), os.path.join(OUT, lang + '.json'))
        sys.exit()
    # all of them, or nothing: the files share one list of units
    import subprocess, concurrent.futures as cf
    langs = sorted(d[3:] for d in os.listdir(os.path.join(MT, 'models')) if d.startswith('en-') and d != 'en-no')
    with cf.ThreadPoolExecutor(3) as ex:
        codes = list(ex.map(lambda l: subprocess.run([os.path.join(MT, 'v310/bin/python'), __file__, 'one', l]).returncode, langs))
    if any(codes):
        sys.exit('failed: ' + ' '.join(l for l, c in zip(langs, codes) if c))
    more = [x[0] for x in json.load(open(os.path.join(OUT, 'list.json'), encoding='utf-8')) if x[0] not in langs + ['ru', 'en'] and os.path.exists(os.path.join(OUT, x[0] + '.json'))]
    if more and subprocess.run([os.path.join(os.environ['MAD_HOME'], 've/bin/python'), __file__, 'mad'] + more).returncode: sys.exit('failed: the second engine')
    langs += more
    save('en', list(en), {r: numbered(e) for r, e in en.items()})
    for l in langs + ['en']:
        os.replace(os.path.join(OUT, l + '.json.new'), os.path.join(OUT, l + '.json'))
    json.dump(list(en), open(os.path.join(OUT, 'keys.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    json.dump({r: clear(r, e) for r, e in en.items()}, open(os.path.join(H, 'done.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    print(len(langs) + 2, 'languages,', len(en), 'texts')
