class_name Lang
extends RefCounted
## The language of the game. Russian is the original; every other one is a file in res://lang (made by
## tools/lang) or a pack of the player in the folder «lang» next to the settings: a table «Russian;English;
## translation» that can be filled in with Excel, for any language in the world.

const DEFAULT := "ru"

static var code := DEFAULT
static var pack: LangPack
static var _names := []

## [[code, name in the language itself, Russian name, English name]…]: the ones the game brings along
static func built_in() -> Array:
	if _names.is_empty():
		_names = JSON.parse_string(FileAccess.get_file_as_string("res://lang/list.json"))
	return _names

static func dir() -> String:
	return Settings.base_dir.path_join("lang")

## packs of the player: [[code, name, file]…]
static func own() -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir()) if DirAccess.dir_exists_absolute(dir()) else PackedStringArray():
		if f.get_extension().to_lower() == "csv":
			out.append(["own_" + f.get_basename(), f.get_basename(), dir().path_join(f)])
	return out

static func has(c: String) -> bool:
	for x in built_in() + own():
		if String(x[0]) == c:
			return true
	return false

static func name_of(c := code) -> String:
	for x in built_in() + own():
		if String(x[0]) == c:
			return String(x[1])
	return c

## the language of the computer, for the very first start
static func system() -> String:
	var l := OS.get_locale()
	if l.begins_with("zh") and (l.contains("Hant") or l.contains("TW") or l.contains("HK")):
		return "zh_hant"
	var c := {"no": "nb", "nn": "nb", "fil": "tl", "in": "id", "iw": "he"}.get(OS.get_locale_language(), OS.get_locale_language()) as String
	return c if has(c) else "en"

static func use(c: String) -> void:
	if not has(c):
		c = DEFAULT
	if pack != null:
		TranslationServer.remove_translation(pack)
	pack = null
	code = c
	var loc := TranslationServer.standardize_locale("zh_Hant" if c == "zh_hant" else (c if not c.begins_with("own_") else "en"))
	if c != DEFAULT:
		var p := LangPack.new()
		p.locale = loc
		p.right_to_left = c in ["ar", "fa", "he", "ps", "sd", "ug", "ur"]
		var keys: Array = JSON.parse_string(FileAccess.get_file_as_string("res://lang/keys.json"))
		if c.begins_with("own_"):
			_read_own(p, c, keys)
		else:
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://lang/%s.json" % c))
			p.setup(keys, d["t"])
		pack = p
		TranslationServer.add_translation(p)
	# (last, with the texts in place: this makes everything on the screen draw itself anew)
	TranslationServer.set_locale(loc)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.propagate_notification(Node.NOTIFICATION_TRANSLATION_CHANGED)

## for texts drawn by hand; everything in labels and buttons is translated by itself
static func t(s: String) -> String:
	return s if pack == null else pack.tr_text(s)

# ------------------------------------------------------------------ packs of the player
static func _read_own(p: LangPack, c: String, keys: Array) -> void:
	var texts := {}
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://lang/en.json"))
	for i in keys.size():
		texts[keys[i]] = en["t"][i]
	for x in own():
		if String(x[0]) == c:
			var f := FileAccess.open(String(x[2]), FileAccess.READ)
			var sep := ";"
			while f != null and not f.eof_reached():
				var row := f.get_csv_line(sep)
				if row.size() == 1 and row[0].contains(","):
					sep = ","
					continue
				if row.size() >= 3 and texts.has(_dec(row[0])) and row[2].strip_edges() != "":
					texts[_dec(row[0])] = _dec(row[2])
	p.setup(texts.keys(), texts.values())

static func _dec(s: String) -> String:
	return s.trim_prefix("\ufeff").replace("\\n", "\n")

## an empty table for a new language: "" or what went wrong
static func make_template(title: String) -> String:
	var n := title.strip_edges().validate_filename()
	if n == "":
		return "Введите название языка."
	DirAccess.make_dir_recursive_absolute(dir())
	var path := dir().path_join(n + ".csv")
	if FileAccess.file_exists(path):
		return "Такой язык уже есть."
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Не удалось создать файл."
	f.store_string("\ufeff")
	f.store_csv_line(PackedStringArray(["Русский", "English", n]), ";")
	var keys: Array = JSON.parse_string(FileAccess.get_file_as_string("res://lang/keys.json"))
	var en: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://lang/en.json")) as Dictionary)["t"]
	for i in keys.size():
		f.store_csv_line(PackedStringArray([String(keys[i]), String(en[i]), ""]), ";")
	return ""
