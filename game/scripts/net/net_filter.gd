class_name NetFilter
extends RefCounted
## Coarse words in chat, names and descriptions: the letters are replaced with stars, names with them are refused.

const STEMS := ["хуй", "хуе", "хуё", "хуя", "пизд", "ебат", "ебал", "ебан", "ёбан", "еблан", "ебну", "заеб", "уеб", "бляд", "блят", "мудак", "мудил", "гандон", "пидор", "пидар",
	"долбоеб", "долбоёб", "шлюх", "сука ", "fuck", "shit", "bitch", "cunt", "nigger", "nigga", "faggot", "whore", "asshole", "kurwa", "chuj", "jeban", "jebac", "pierdol", "pizda", "huesos"]
const RESERVED := ["admin", "system", "server", "sanmirado", "админ", "сервер", "система"]
const WEAK := ["password1", "qwerty123", "12345678a", "пароль123", "qwerty12345", "1q2w3e4r", "1q2w3e4r5t"]
const SAME := {"a": "а", "e": "е", "o": "о", "p": "р", "c": "с", "x": "х", "y": "у", "0": "о", "3": "з", "6": "б", "@": "а"}

## the same text in small letters, look-alike Latin letters inside Russian words made Russian
static func _plain(s: String, cyr: bool) -> String:
	var out := ""
	for ch in s.to_lower():
		out += String(SAME.get(ch, ch)) if cyr else ch
	return out

static func _marks(s: String) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(s.length())
	for cyr: bool in [false, true]:
		var t := _plain(s, cyr) + " "
		for st: String in STEMS:
			var i := t.find(st)
			while i >= 0:
				# (the whole word: from its beginning to its end)
				var a := i
				while a > 0 and t[a - 1] != " " and i - a < 6:
					a -= 1
				var b := i + st.strip_edges().length()
				while b < s.length() and t[b] != " ":
					b += 1
				for k in range(a, mini(b, s.length())):
					m[k] = 1
				i = t.find(st, i + 1)
	return m

static func bad(s: String) -> bool:
	return _marks(s).has(1)

static func clean(s: String) -> String:
	var m := _marks(s)
	var out := ""
	for i in s.length():
		out += "*" if m[i] == 1 else s[i]
	return out

## one line of a player's text: no control characters, no longer than n, coarse words starred
static func line(v: Variant, n: int) -> String:
	var out := ""
	for ch in str(v).strip_edges():
		if ch.unicode_at(0) >= 32 and not (ch.unicode_at(0) >= 0x202A and ch.unicode_at(0) <= 0x202E):
			out += ch
		if out.length() >= n:
			break
	return clean(out)
