class_name Updater
extends Node
## Updates out of the official releases of the game. Only the file with the contents of the game is fetched, never a
## program: https, size and SHA-256 must be right, and where the game carries the public key of the makers the list must
## bear their signature. It is laid beside the game (see boot.gd); the installation and the saved games stay untouched.
## When the new version does not get as far as the main menu, it is left out again.

const PAGE := "https://github.com/clodecode393/Gta-6/releases/latest"
const LIST_URL := "https://github.com/clodecode393/Gta-6/releases/latest/download/update.json"
const KEY := "res://data/update_key.pub"

signal progress(part: float)

## the folder for updates ("" where the game cannot update itself: on phones, in the editor)
static func dir() -> String:
	var t := OS.get_environment("SM_UPDATE_DIR")      # (tests play it through in a folder of their own)
	if t != "":
		return t
	if OS.has_feature("editor") or Device.real() or Boot.base == "":
		return ""
	for d: String in Boot.places():
		if DirAccess.make_dir_recursive_absolute(d) == OK and Boot.write(d + ".probe", {}):
			DirAccess.remove_absolute(d + ".probe")
			return d
	return ""

static func works() -> bool:
	return dir() != ""

static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false

static func engine() -> String:
	return String(Engine.get_version_info()["hash"]).left(9)

## the menu is on the screen: this version runs, it stays
static func fine() -> void:
	if Boot.pack == "":
		return
	for d: String in Boot.places():
		var s: Dictionary = Boot.read(d + "state.json")
		if int(s.get("tries", 0)) > 0:
			s["tries"] = 0
			Boot.write(d + "state.json", s)

static func has_old() -> bool:
	return Boot.pack != ""

## without the update from the next start on
static func back() -> bool:
	var ok := false
	for d: String in (Boot.places() if OS.get_environment("SM_UPDATE_DIR") == "" else [dir()]):
		if FileAccess.file_exists(d + "state.json"):
			ok = DirAccess.remove_absolute(d + "state.json") == OK or ok
	return ok

static func start_again(t: SceneTree) -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	t.quit()

# ------------------------------------------------------------------ asking and fetching
func _get_bytes(url: String) -> Array:
	var h := HTTPRequest.new()
	h.timeout = 25.0
	add_child(h)
	if h.request(url, PackedStringArray(["Accept: application/octet-stream"])) != OK:
		h.queue_free()
		return [0, PackedByteArray()]
	var r: Array = await h.request_completed
	h.queue_free()
	return [int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0, r[3]]

## {"err": …} or {"v": version, "new": is it newer, "whole": the program itself changed, get it from the page, …}
func look(url := LIST_URL) -> Dictionary:
	var r := await _get_bytes(url)
	if int(r[0]) == 404:
		return {"err": "Список обновлений пока не опубликован."}
	if int(r[0]) != 200:
		return {"err": "Нет связи с сервером обновлений. Проверьте интернет и попробуйте ещё раз."}
	var raw: PackedByteArray = r[1]
	if FileAccess.file_exists(KEY):
		var s := await _get_bytes(url + ".sig")
		if int(s[0]) != 200 or not signed(raw, Marshalls.base64_to_raw((s[1] as PackedByteArray).get_string_from_ascii().strip_edges()), FileAccess.get_file_as_string(KEY)):
			return {"err": "Подпись списка обновлений не подтверждена. Обновление не установлено."}
	var d: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not d is Dictionary or not (d as Dictionary).has_all(["v", "engine", "base", "pck"]):
		return {"err": "Список обновлений повреждён."}
	d["new"] = newer(String(d["v"]), Settings.game_version())
	d["whole"] = String(d["engine"]) != engine() or String(d["base"]) != Boot.base or not works()
	return d

static func signed(raw: PackedByteArray, sig: PackedByteArray, pem: String) -> bool:
	var k := CryptoKey.new()
	if k.load_from_string(pem, true) != OK or sig.is_empty():
		return false
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(raw)
	return Crypto.new().verify(HashingContext.HASH_SHA256, c.finish(), sig, k)

## "" when the new contents lie ready; they are used from the next start on
func fetch(d: Dictionary) -> String:
	var b := dir()
	if b == "":
		return "Здесь обновить нельзя: скачайте новую версию с официальной страницы."
	var url := String(d["pck"]["url"])
	if not url.begins_with("https://") and OS.get_environment("SM_UPDATE_DIR") == "":
		return "Адрес обновления небезопасен. Обновление не установлено."
	if DirAccess.make_dir_recursive_absolute(b) != OK:
		return "Нет прав на запись в папку игры."
	var part := b + "new.part"
	DirAccess.remove_absolute(part)
	var h := HTTPRequest.new()
	h.download_file = part
	h.use_threads = true
	add_child(h)
	if h.request(url) != OK:
		h.queue_free()
		return "Нет связи с сервером обновлений. Проверьте интернет и попробуйте ещё раз."
	var state := []
	h.request_completed.connect(func(res: int, code: int, _hd: PackedStringArray, _bd: PackedByteArray) -> void: state.append_array([res, code]))
	while state.is_empty():
		progress.emit(clampf(float(h.get_downloaded_bytes()) / maxf(float(d["pck"]["size"]), 1.0), 0.0, 1.0))
		await get_tree().process_frame
	h.queue_free()
	if int(state[0]) != HTTPRequest.RESULT_SUCCESS or int(state[1]) != 200:
		DirAccess.remove_absolute(part)
		return "Загрузка прервалась. Игра осталась прежней."
	return put(part, d)

## checks the fetched file and lays it ready
static func put(part: String, d: Dictionary) -> String:
	var f := FileAccess.open(part, FileAccess.READ)
	if f == null:
		return Integrity.BLOCKED
	var n := f.get_length()
	f.close()
	if n != int(d["pck"]["size"]) or FileAccess.get_sha256(part) != String(d["pck"]["sha256"]).to_lower():
		DirAccess.remove_absolute(part)
		return "Файл обновления повреждён: контрольная сумма не совпала. Игра осталась прежней."
	var name := "SanMirado_%s.pck" % String(d["v"]).validate_filename()
	DirAccess.remove_absolute(dir() + name)
	if DirAccess.rename_absolute(part, dir() + name) != OK \
			or not Boot.write(dir() + "state.json", {"v": String(d["v"]), "file": name, "size": n, "base": Boot.base, "tries": 0}):
		return "Не удалось поставить обновление. Игра осталась прежней."
	return ""
