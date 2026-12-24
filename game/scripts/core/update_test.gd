extends Node
## Updates and the check of the files: --autotest=upd_all in a folder of its own (SM_UPDATE_DIR); --autotest=upd_real with the
## files of the installed game: the contents are swapped while the game runs, the way an update does it.

var results := []
var dir := ""

func _check(name: String, ok: bool, info := "") -> void:
	results.append(ok)
	print(("[PASS] " if ok else "[FAIL] ") + name + "  " + info)

func _file(p: String, t: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(t)
	f.close()

func _text(p: String) -> String:
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""

func _ready() -> void:
	await get_tree().process_frame
	if get_parent().autotest == "upd_real":
		_real()
	elif get_parent().autotest == "upd_who":
		_who()
	else:
		dir = OS.get_cache_dir().path_join("sm_upd_%d/" % OS.get_process_id())
		OS.set_environment("SM_UPDATE_DIR", dir)
		await _all()
		_wipe(dir)
	var bad := results.count(false)
	print("==== %d passed, %d failed ====" % [results.size() - bad, bad])
	get_tree().quit(1 if bad > 0 else 0)

func _wipe(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_wipe(d.path_join(s))
	DirAccess.remove_absolute(d)

func _set_up() -> void:
	_wipe(dir)
	_file(dir + "SanMirado.pck", "old contents")
	_file(dir + "saves/save_1.json", "{}")
	_file(dir + "files.json", JSON.stringify({"files": {"SanMirado.pck": {"sha256": "old contents".sha256_text(), "size": 12}}}))

func _all() -> void:
	_check("newer", Updater.newer("4.10", "4.9") and Updater.newer("5.0", "4.9.9") and not Updater.newer("4.8", "4.8") and not Updater.newer("4.7", "4.8") and Updater.newer("4.8.1", "4.8"), "")
	_set_up()
	_check("versions", Boot.number("4.10") > Boot.number("4.9.9") and Boot.number("4.7.1") > Boot.number("4.7") and Boot.number("5.0") > Boot.number("4.99"), "")
	_check("files_right", Integrity.check(true, dir).is_empty(), str(Integrity.check(true, dir)))
	var d := {"v": "9.0", "pck": {"size": 12, "sha256": "new contents".sha256_text(), "url": ""}}
	_file(dir + "new.part", "new kontents")
	var e := Updater.put(dir + "new.part", d)
	_check("damaged_refused", e != "" and not FileAccess.file_exists(dir + "new.part") and not FileAccess.file_exists(dir + "state.json"), e)
	_file(dir + "new.part", "new contents")
	e = Updater.put(dir + "new.part", d)
	_check("ready", e == "" and _text(dir + "SanMirado_9.0.pck") == "new contents" and String(Boot.read(dir + "state.json")["v"]) == "9.0", e)
	_check("installation_untouched", _text(dir + "SanMirado.pck") == "old contents" and _text(dir + "saves/save_1.json") == "{}" and Integrity.check(true, dir).is_empty(), "")
	_check("back", Updater.back() and not FileAccess.file_exists(dir + "state.json"), "")
	_set_up()
	# files
	_file(dir + "SanMirado.pck", "old kontents")
	_check("changed_seen", Integrity.check(true, dir) == [["SanMirado.pck", "changed"]] and Integrity.check(false, dir).is_empty(), "")
	DirAccess.remove_absolute(dir + "SanMirado.pck")
	_check("missing_seen", Integrity.check(false, dir) == [["SanMirado.pck", "missing"]] and Integrity.words(Integrity.check(false, dir))[0] == Integrity.BLOCKED, "")
	# signature
	var c := Crypto.new()
	var k := c.generate_rsa(2048)
	var raw := "{\"v\": \"9.0\"}".to_utf8_buffer()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	var sig := c.sign(HashingContext.HASH_SHA256, h.finish(), k)
	var pub := k.save_to_string(true)
	raw[7] = 56
	_check("forged_refused", not Updater.signed(raw, sig, pub), "")
	raw[7] = 57
	_check("signature", Updater.signed(raw, sig, pub) and not Updater.signed(raw, PackedByteArray(), pub) and not Updater.signed(raw, sig, c.generate_rsa(2048).save_to_string(true)), "")
	# a key and a signature as openssl makes them (see tools/README of the release)
	var sp := OS.get_environment("SM_SIG_DIR")
	if sp != "":
		_check("openssl", Updater.signed(FileAccess.get_file_as_bytes(sp + "/update.json"), Marshalls.base64_to_raw(_text(sp + "/update.json.sig").strip_edges()), _text(sp + "/key.pub")), "")
	# over the wire
	var url := OS.get_environment("SM_UPDATE_URL")
	if url != "":
		_set_up()
		var u := Updater.new()
		add_child(u)
		var r: Dictionary = await u.look(url + "/update.json")
		_check("look", not r.has("err") and bool(r["new"]) and not bool(r["whole"]), str(r))
		_check("fetch", await u.fetch(r) == "" and _text(dir + "SanMirado_99.0.pck") == "new contents", "")
		_check("no_list", (await u.look(url + "/nothing.json")).has("err"), "")
		var r2: Dictionary = r.duplicate(true)
		r2["pck"]["sha256"] = "0"
		_check("wrong_sum", await u.fetch(r2) != "" and _text(dir + "SanMirado.pck") == "old contents", "")
		_check("dead_server", (await u.look("http://127.0.0.1:9/update.json")).has("err"), "")

## in the finished game: the contents of this very version laid beside it as version 99.0. The script around it starts the game
## again and looks what it says about itself (upd_who).
func _real() -> void:
	var b := Integrity.dir()
	_check("here", Updater.works(), Updater.dir())
	_check("files", Integrity.check(true).is_empty() and not Integrity.list().is_empty(), str(Integrity.check(true)))
	var part := Updater.dir() + "new.part"
	_check("copy", DirAccess.copy_absolute(b + "SanMirado.pck", part) == OK, "")
	var h := FileAccess.open(part, FileAccess.READ)
	var n := h.get_length()
	h.close()              # (Windows does not rename a file somebody still holds)
	var e := Updater.put(part, {"v": "99.0", "pck": {"size": n, "sha256": FileAccess.get_sha256(part)}})
	_check("ready", e == "", e)

func _who() -> void:
	print("WHO %s pack=%s own=%s note=%s says=%s" % [Settings.game_version(), Boot.pack, Boot.own, Boot.note, NetProto.version()])
	_check("classes", load("res://scripts/ui/snake_game.gd") != null and Lang.t("x") == "x", "")
	if OS.get_environment("SM_FINE") != "":
		Updater.fine()
