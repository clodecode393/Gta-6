class_name LangPack
extends Translation
## Turns the Russian texts of the game into another language at the moment they are shown. The labels keep their
## Russian text; Godot asks here for what to draw. A text is looked up as a whole, then as a filled-in pattern
## («Гонка: %s ($%d)»), then phrase by phrase, so that texts put together from pieces come out right as well.

const SEPS := ["\n", " • ", "  ▸", "◂ ", "● "]
const PARTS := ["   ", "  ", ". ", ": ", " → ", " — ", ", ", " (", " + "]     # where a text of unknown make-up is taken apart

var exact := {}            # Russian unit -> translation
var lower := {}            # the same in small letters -> Russian unit
var forms: Array = []      # patterns, the most exact first: [longest piece, RegEx or pattern, translation]
var right_to_left := false
var _groups := RegEx.create_from_string("(?<=[0-9]) (?=[0-9]{3})")
var longest := 1           # words in the longest unit
var _cache := {}
var _cyr := RegEx.create_from_string("[А-Яа-яЁё]")
var _word := RegEx.create_from_string("[^\\s,;:!?()\\[\\]«»\"…/+×]+")
var _solo := RegEx.create_from_string("(^|[^а-яё])[а-яё]$")
var _edge := RegEx.create_from_string("(?s)^([\\s(\\[«\"→—,.;:]*)(.*?)([\\s)\\]»\".,:;!?…→—]*)$")
var _tag := RegEx.create_from_string("\\[/?[a-z]+(=[^\\]]*)?\\]")
var _ph := RegEx.create_from_string("%[-+0-9.]*[sdfx%]")
## tests: a file for everything that stayed Russian
static var log_to := OS.get_environment("LANG_MISSES")

func setup(keys: Array, texts: Array) -> void:
	for i in mini(keys.size(), texts.size()):
		add(String(keys[i]), String(texts[i]))
	finish()

func add(ru: String, text: String) -> void:
	var ph := _ph.search_all(ru)
	var real := ph.filter(func(m: RegExMatch) -> bool: return m.get_string() != "%%")
	if real.is_empty():
		var plain := ru.replace("%%", "%")
		exact[plain] = text
		lower[plain.to_lower()] = plain
		var bare := _bare(plain)
		if bare != plain and bare != "" and not lower.has(bare.to_lower()):
			exact[bare] = _bare(text)
			lower[bare.to_lower()] = bare
		longest = maxi(longest, mini(_word.search_all(plain).size(), 14))
		return
	ru = ru.to_lower()         # (compared in small letters: headings are often written in capitals)
	var pat := "(?s)^"
	var at := 0
	var piece := ""
	var letters := 0
	for m in ph:
		var bit := ru.substr(at, m.get_start() - at)
		pat += _esc(bit)
		letters += bit.length()
		if bit.length() > piece.length():
			piece = bit
		at = m.get_end()
		match m.get_string():
			"%%": pat += "%"
			"%s": pat += "(?![а-яё])(.*?)" if _solo.search(bit) != null else "(.*?)"      # («%d с%s» is no «5 секунд»)
			_: pat += "([-−+]?[0-9]+(?:\\.[0-9]+)?)"
	var rest := ru.substr(at)
	if rest.length() > piece.length():
		piece = rest
	forms.append([piece, pat + _esc(rest) + "$", text, letters + rest.length()])

func _bare(s: String) -> String:
	return _edge.search(s).get_string(2)

static func _esc(s: String) -> String:
	var o := ""
	for c in s:
		o += "\\" + c if c in "\\^$.|?*+()[]{}/-" else c
	return o

func finish() -> void:
	forms.sort_custom(func(a: Array, b: Array) -> bool: return int(a[3]) > int(b[3]))

func _get_message(src: StringName, _context: StringName) -> StringName:
	var s := String(src)
	if log_to != "" and not _cache.has(s) and int(find(s)[1]) > 0:
		var f := FileAccess.open(log_to, FileAccess.READ_WRITE if FileAccess.file_exists(log_to) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify([s, find(s)[0]]))
	var out: String = find(s)[0]
	if right_to_left:       # «$1 000 000» is one number: with ordinary spaces its groups would change places
		out = _groups.sub(out, "\u00a0", true)
	return StringName(out)

func tr_text(s: String) -> String:
	return find(s)[0]

## [translation, Russian letters nobody knew how to translate]
func find(s: String) -> Array:
	if _cache.has(s):
		return _cache[s]
	var r := [s, 0]
	if _cyr.search(s) != null:
		r = _pieces(s, 0)
	if _cache.size() > 5000:
		_cache.clear()
	_cache[s] = r
	return r

func _letters(s: String) -> int:
	return _cyr.search_all(s).size()

static func _join(bits: Array) -> Array:
	var out := ""
	var n := 0
	for b: Variant in bits:
		if b is Array:
			out += String(b[0])
			n += int(b[1])
		else:
			out += String(b)
	return [out, n]

func _pieces(s: String, k: int) -> Array:
	if k == 0 and s.begins_with("[") and s.contains(" • ") and s.find("] ") > s.find(" • "):      # [Таксист • Стажёр] Задание
		return _join(["[", find(s.substr(1, s.find("] ") - 1)), "] ", find(s.substr(s.find("] ") + 2))])
	if k >= SEPS.size():
		var core := s.strip_edges()
		if core == "" or _cyr.search(core) == null:
			return [s, 0]
		var i := s.find(core)
		return _join([s.substr(0, i), _one(core), s.substr(i + core.length())])
	if not s.contains(SEPS[k]):
		return _pieces(s, k + 1)
	var bits := []
	for p in s.split(SEPS[k]):
		if not bits.is_empty():
			bits.append(SEPS[k])
		bits.append(_pieces(p, k + 1))
	return _join(bits)

func _one(s: String) -> Array:
	var w: Variant = _whole(s)
	if w != null:
		return [w, 0]
	var low := s.to_lower()
	var big := s == s.to_upper() and s.length() > 3
	var best := [s, 9999]
	for f: Array in forms:
		if not low.contains(f[0]):
			continue
		if f[1] is String:
			f[1] = RegEx.create_from_string(f[1])      # (made when needed: 700 of them would delay the start)
		var m := (f[1] as RegEx).search(low)
		if m == null:
			continue
		var out: String = f[2]
		var n := 0
		if big:
			out = out.to_upper()
		for i in range(1, m.get_group_count() + 1):
			var g := s.substr(m.get_start(i), m.get_end(i) - m.get_start(i))
			var x := find(g) if g.length() < s.length() else [g, _letters(g)]
			out = out.replace("{%d}" % i, x[0])
			n += int(x[1])
		if n == 0:
			return [out, 0]
		if n < int(best[1]):
			best = [out, n]
	# [E] Войти, [color=…]Имя[/color]
	var tag := _tag.search(s)
	if tag != null:
		return _join([find(s.substr(0, tag.get_start())), tag.get_string(), find(s.substr(tag.get_end()))])
	if s[0] == "[" and s.contains("] "):
		var k := s.find("] ") + 2
		return _join(["[", find(s.substr(1, k - 3)), "] ", find(s.substr(k))])
	# made up of pieces: known phrases one after the other, or two parts of it by themselves: what leaves less Russian
	var x := _phrases(s)
	if int(x[1]) < int(best[1]):
		best = x
	var tries := 0
	for sep: String in PARTS:
		var at := s.find(sep)
		while at > 0 and int(best[1]) > 0 and tries < 12:
			x = _join([find(s.substr(0, at)), sep, find(s.substr(at + sep.length()))])
			if int(x[1]) < int(best[1]):
				best = x
			tries += 1
			at = s.find(sep, at + 1)
	var core := _edge.search(s)
	if int(best[1]) > 0 and core.get_string(2).length() < s.length() and core.get_string(2) != "":      # (ваше)
		x = _join([core.get_string(1), find(core.get_string(2)), core.get_string(3)])
		if int(x[1]) < int(best[1]):
			best = x
	return best

## the whole text, also when only the size of the letters differs
func _whole(s: String) -> Variant:
	if exact.has(s):
		return exact[s]
	var low := s.to_lower()
	if not lower.has(low):
		return null
	var t: String = exact[lower[low]]
	if s == s.to_upper() and s.length() > 1:
		return t.to_upper()
	var first := s.substr(0, 1)
	return t.substr(0, 1).to_upper() + t.substr(1) if first == first.to_upper() else t

## the longest known phrases one after the other; what nobody knows stays as it is
func _phrases(s: String) -> Array:
	var words := _word.search_all(s)
	var out := ""
	var at := 0
	var i := 0
	var left := 0
	while i < words.size():
		var a := words[i].get_start()
		var found := false
		for j in range(mini(words.size(), i + longest) - 1, i - 1, -1):
			var b := words[j].get_end()
			if _cyr.search(s.substr(a, b - a)) == null:
				continue
			for extra: int in [1, 0, -1]:
				if (extra > 0 and b >= s.length()) or (extra < 0 and (b - a < 2 or s[b - 1] != ".")):
					continue
				var bit := s.substr(a, b - a + extra).strip_edges(false, true)
				var w: Variant = _whole(bit) if bit.length() > 1 else null      # (single letters are signs on the map)
				if w != null:
					var e := a + bit.length()
					out += s.substr(at, a - at) + String(w)
					at = e
					i = j + 1
					found = true
					break
			if found:
				break
		if not found:
			left += _letters(words[i].get_string())
			i += 1
	return [out + s.substr(at), left]
