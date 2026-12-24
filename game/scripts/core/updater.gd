class_name Updater
extends Node
## Updates out of the official releases of the game. Only the file with the contents of the game (SanMirado.pck) is
## fetched, never a program: https, size and SHA-256 must be right, and where the game carries the public key of the
## makers the list must bear their signature. The old file is kept; when the new version does not get as far as the
## main menu, the old one comes back by itself. Saved games are never touched.

const PAGE := "https://github.com/clodecode393/Gta-6/releases/latest"
const LIST_URL := "https://github.com/clodecode393/Gta-6/releases/latest/download/update.json"
const KEY := "res://data/update_key.pub"

signal progress(part: float)

static var boot_note := ""             # what happened to an update at the start of the game

static func base() -> String:
	var t := OS.get_environment("SM_UPDATE_DIR")      # (tests play it through in a folder of their own)
	return t if t != "" else Integrity.dir()

static func pck() -> String:
	return "SanMirado.pck"

static func works() -> bool:
	return base() != "" and FileAccess.file_exists(base() + pck())

static func _state_file() -> String:
	return base() + "update/state.json"

static func _state() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_state_file())) if FileAccess.file_exists(_state_file()) else {}
	return d if d is Dictionary else {}

static func _put_state(d: Dictionary) -> void:
	var f := FileAccess.open(_state_file(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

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

# ------------------------------------------------------------------ at the start of the game
## Called before anything else. A new version that did not reach the menu last time is taken back: true = start again.
static func boot() -> bool:
	if base() == "":
		return false
	var s := _state()
	if s.is_empty():
		return false
	s["tries"] = int(s.get("tries", 0)) + 1
	if int(s["tries"]) >= 2:
		if back():
			return true
		return false
	_put_state(s)
	return false

## the new version runs: it stays
static func fine() -> void:
	if base() != "" and FileAccess.file_exists(_state_file()):
		DirAccess.remove_absolute(_state_file())

static func has_old() -> bool:
	return base() != "" and FileAccess.file_exists(base() + "update/old.pck")

## the version before this one back in its place
static func back() -> bool:
	if not has_old():
		return false
	var b := base()
	DirAccess.remove_absolute(b + "update/bad.pck")
	if DirAccess.rename_absolute(b + pck(), b + "update/bad.pck") != OK:
		return false
	if DirAccess.rename_absolute(b + "update/old.pck", b + pck()) != OK:
		DirAccess.rename_absolute(b + "update/bad.pck", b + pck())
		return false
	DirAccess.remove_absolute(b + "update/bad.pck")
	DirAccess.remove_absolute(_state_file())
	_note_file(b + pck())
	return true

## files.json has to know the file that lies there now
static func _note_file(p: String) -> void:
	var l := base() + "files.json"
	if not FileAccess.file_exists(l):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(l))
	if d is Dictionary and (d as Dictionary).has("files"):
		d["files"][pck()] = {"sha256": FileAccess.get_sha256(p), "size": FileAccess.open(p, FileAccess.READ).get_length()}
		var f := FileAccess.open(l, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d, "\t"))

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
	if not d is Dictionary or not (d as Dictionary).has_all(["v", "engine", "pck"]):
		return {"err": "Список обновлений повреждён."}
	d["new"] = newer(String(d["v"]), Settings.game_version())
	d["whole"] = String(d["engine"]) != engine() or not works()
	return d

static func signed(raw: PackedByteArray, sig: PackedByteArray, pem: String) -> bool:
	var k := CryptoKey.new()
	if k.load_from_string(pem, true) != OK or sig.is_empty():
		return false
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(raw)
	return Crypto.new().verify(HashingContext.HASH_SHA256, c.finish(), sig, k)

## "" when the new contents lie in their place; the game has to start again then
func fetch(d: Dictionary) -> String:
	if not works():
		return "Здесь обновить нельзя: скачайте новую версию с официальной страницы."
	var url := String(d["pck"]["url"])
	if not url.begins_with("https://") and OS.get_environment("SM_UPDATE_DIR") == "":
		return "Адрес обновления небезопасен. Обновление не установлено."
	var b := base()
	if DirAccess.make_dir_recursive_absolute(b + "update") != OK:
		return "Нет прав на запись в папку игры."
	var part := b + "update/new.part"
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

## checks the fetched file and puts it in the place of the old one
static func put(part: String, d: Dictionary) -> String:
	var f := FileAccess.open(part, FileAccess.READ)
	if f == null:
		return Integrity.BLOCKED
	var n := f.get_length()
	f.close()
	if n != int(d["pck"]["size"]) or FileAccess.get_sha256(part) != String(d["pck"]["sha256"]).to_lower():
		DirAccess.remove_absolute(part)
		return "Файл обновления повреждён: контрольная сумма не совпала. Игра осталась прежней."
	var b := base()
	DirAccess.remove_absolute(b + "update/old.pck")
	if DirAccess.rename_absolute(b + pck(), b + "update/old.pck") != OK:
		DirAccess.remove_absolute(part)
		return "Файл игры занят другой программой. Закройте её и попробуйте ещё раз. Игра осталась прежней."
	if DirAccess.rename_absolute(part, b + pck()) != OK:
		DirAccess.rename_absolute(b + "update/old.pck", b + pck())
		return "Не удалось поставить обновление. Игра осталась прежней."
	_put_state({"from": Settings.game_version(), "to": String(d["v"]), "tries": 0})
	_note_file(b + pck())
	return ""

static func start_again(t: SceneTree) -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	t.quit()
