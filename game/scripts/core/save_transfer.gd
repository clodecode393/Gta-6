class_name SaveTransfer
extends RefCounted
## Saves survive a new version of the game. They live next to the game, so a new version unpacked into another folder
## started empty. Now:
## - every save is also copied into the player's own data folder (mirror), which all versions share;
## - a game folder without saves looks for older ones - the mirror, folders it knows, folders beside it, Downloads,
##   the desktop - and takes everything over by itself on its first start: saves, settings, own languages;
## - the window «Перенос сохранений» shows all that was found and carries single saves over.
## Nothing is overwritten without a copy in saves/backup, nothing is ever deleted at the source.

const SLOTS := 6
const KEEP := 12              # copies in saves/backup
const LIST := "installs.json"

static var taken := {}        # what the first start took over: {n, from, version}
static var home := "user://"  # the player's own data folder (tests use another one)

static func _dir(p: String) -> String:
	return p if p.ends_with("/") else p + "/"

static func mirror_dir() -> String:
	return _dir(home) + "mirror/"

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()      # (parse_string writes an error for every broken file)
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary else {}

## a save that can be read: the short facts about it, {} when it is none
static func read(path: String) -> Dictionary:
	var d := _json(path)
	if d.is_empty() or not d.has("money") or not d.has("story_index"):
		return {}
	return {"path": path, "money": int(d["money"]), "story": int(d["story_index"]), "day": int(d.get("day", 1)), "at": String(d.get("saved_at", "")).replace("T", " "),
		"game": String(d.get("game", "")), "time": FileAccess.get_modified_time(path), "cars": (d.get("owned_vehicles", []) as Array).size()}

## the saves in a folder "saves": {slot: facts}
static func saves_in(dir: String) -> Dictionary:
	var out := {}
	for s in SLOTS:
		var p := _dir(dir) + "save_%d.json" % s
		if FileAccess.file_exists(p):
			var r := read(p)
			if not r.is_empty():
				out[s] = r
	return out

# ------------------------------------------------------------------ the mirror
## after every save: the same file in the player's own folder, with where it came from
static func mirror(slot: int, saves_dir: String, base: String, version: String) -> void:
	var m := mirror_dir()
	if ProjectSettings.globalize_path(_dir(saves_dir)).simplify_path() == ProjectSettings.globalize_path(m + "saves").simplify_path():
		return
	DirAccess.make_dir_recursive_absolute(m + "saves")
	DirAccess.make_dir_recursive_absolute(m + "config")
	var tmp := m + "saves/save_%d.json.tmp" % slot
	if DirAccess.copy_absolute(_dir(saves_dir) + "save_%d.json" % slot, tmp) == OK:
		DirAccess.rename_absolute(tmp, m + "saves/save_%d.json" % slot)
	if FileAccess.file_exists(_dir(base) + "config/settings.cfg"):
		DirAccess.copy_absolute(_dir(base) + "config/settings.cfg", m + "config/settings.cfg")
	remember(base, version)

## the folders the game has run from
static func remember(base: String, version: String) -> void:
	DirAccess.make_dir_recursive_absolute(_dir(home))
	var d := _json(_dir(home) + LIST)
	var key := ProjectSettings.globalize_path(_dir(base))
	if String(d.get(key, "")) == version:
		return
	d[key] = version
	var f := FileAccess.open(_dir(home) + LIST, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
		f.close()

# ------------------------------------------------------------------ finding older versions
## the game folders with saves that are not this one, the freshest first: [{base, version, saves, time, mirror}]
static func find(base: String, places: PackedStringArray = PackedStringArray()) -> Array:
	var me := ProjectSettings.globalize_path(_dir(base)).simplify_path()
	var known := _json(_dir(home) + LIST)
	var dirs := {}
	for k in known:
		dirs[_dir(String(k))] = String(known[k])
	dirs[ProjectSettings.globalize_path(mirror_dir())] = ""
	# beside this folder: .../SanMirado (1)/Game and .../SanMirado (2)/Game are two levels up from each other
	var up := me
	for i in 3:
		up = up.get_base_dir()
		if up == "" or up == "/" or up.length() <= 3:
			break
		_beside(up, dirs)
	for p in places:
		_beside(p, dirs)
	var out := []
	for d: String in dirs:
		if d.simplify_path() == me:
			continue
		var s := saves_in(d + "saves")
		if s.is_empty():
			continue
		var t := 0
		var ver := String(dirs[d])
		for k2 in s:
			if int(s[k2]["time"]) > t:
				t = int(s[k2]["time"])
				if String(s[k2]["game"]) != "":
					ver = String(s[k2]["game"])
		out.append({"base": d, "version": ver, "saves": s, "time": t, "mirror": d.simplify_path() == ProjectSettings.globalize_path(mirror_dir()).simplify_path()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["time"]) > int(b["time"]) if a["time"] != b["time"] else bool(b["mirror"]) and not bool(a["mirror"]))
	return out

## game folders directly in a folder or one below it (only names that can be ours; big folders are not walked through)
static func _beside(dir: String, out: Dictionary) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	var n := 0
	for sub in da.get_directories():
		n += 1
		if n > 400:
			return
		var p := _dir(dir) + sub + "/"
		var ours := sub.to_lower().contains("mirado") or sub.to_lower().contains("gta") or sub == "Game"
		if not ours:
			continue
		for q in [p, p + "Game/", p + "SanMirado_Windows_x64/Game/"]:
			if DirAccess.dir_exists_absolute(q + "saves") and not out.has(q):
				out[q] = ""

## where unpacked games usually are
static func usual_places() -> PackedStringArray:
	var out := PackedStringArray()
	for k in [OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DESKTOP, OS.SYSTEM_DIR_DOCUMENTS]:
		var p := OS.get_system_dir(k)
		if p != "" and not out.has(p):
			out.append(p)
	return out

# ------------------------------------------------------------------ taking over
## one save into a slot here; what was in the slot goes to saves/backup first
static func take(from: String, saves_dir: String, slot: int) -> bool:
	if read(from).is_empty():
		return false
	var to := _dir(saves_dir) + "save_%d.json" % slot
	if FileAccess.file_exists(to) and not backup(saves_dir, slot):
		return false
	DirAccess.make_dir_recursive_absolute(saves_dir)
	if DirAccess.copy_absolute(from, to + ".tmp") != OK or read(to + ".tmp").is_empty():
		DirAccess.remove_absolute(to + ".tmp")
		return false
	return DirAccess.rename_absolute(to + ".tmp", to) == OK

static func backup(saves_dir: String, slot: int) -> bool:
	var b := _dir(saves_dir) + "backup/"
	DirAccess.make_dir_recursive_absolute(b)
	var name_ := "save_%d_%s" % [slot, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var k := 0
	while FileAccess.file_exists(b + name_ + ("" if k == 0 else "_%d" % k) + ".json"):
		k += 1
	if DirAccess.copy_absolute(_dir(saves_dir) + "save_%d.json" % slot, b + name_ + ("" if k == 0 else "_%d" % k) + ".json") != OK:
		return false
	# (only the copies this function made, the oldest go)
	var all := []
	for f in DirAccess.get_files_at(b):
		if f.begins_with("save_") and f.ends_with(".json"):
			all.append([FileAccess.get_modified_time(b + f), f])
	all.sort()
	while all.size() > KEEP:
		DirAccess.remove_absolute(b + String((all.pop_front() as Array)[1]))
	return true

## all saves of a found game: each into its own slot if that is free, else into the next free one; [taken, left over]
static func take_all(src: Dictionary, saves_dir: String) -> Array:
	var n := 0
	var left := 0
	for s in src["saves"]:
		var to := -1
		if not FileAccess.file_exists(_dir(saves_dir) + "save_%d.json" % int(s)):
			to = int(s)
		else:
			if FileAccess.get_file_as_string(String(src["saves"][s]["path"])) == FileAccess.get_file_as_string(_dir(saves_dir) + "save_%d.json" % int(s)):
				continue
			for k in range(1, SLOTS):
				if not FileAccess.file_exists(_dir(saves_dir) + "save_%d.json" % k):
					to = k
					break
		if to >= 0 and take(String(src["saves"][s]["path"]), saves_dir, to):
			n += 1
		else:
			left += 1
	return [n, left]

## settings and languages of a found game, only what is not here yet
static func take_config(src_base: String, base: String) -> void:
	for f in ["config/settings.cfg"]:
		if FileAccess.file_exists(_dir(src_base) + f) and not FileAccess.file_exists(_dir(base) + f):
			DirAccess.make_dir_recursive_absolute((_dir(base) + f).get_base_dir())
			DirAccess.copy_absolute(_dir(src_base) + f, _dir(base) + f)
	# the pictures of the phone's camera (the album in the save knows only their names)
	for f3 in DirAccess.get_files_at(_dir(src_base) + "photos") if DirAccess.dir_exists_absolute(_dir(src_base) + "photos") else PackedStringArray():
		if f3.begins_with("mirado_") and f3.ends_with(".jpg") and not FileAccess.file_exists(_dir(base) + "photos/" + f3):
			DirAccess.make_dir_recursive_absolute(_dir(base) + "photos")
			DirAccess.copy_absolute(_dir(src_base) + "photos/" + f3, _dir(base) + "photos/" + f3)
	var da := DirAccess.open(_dir(src_base) + "lang")
	if da != null:
		DirAccess.make_dir_recursive_absolute(_dir(base) + "lang")
		for f2 in da.get_files():
			if not FileAccess.file_exists(_dir(base) + "lang/" + f2):
				DirAccess.copy_absolute(_dir(src_base) + "lang/" + f2, _dir(base) + "lang/" + f2)

## the first start of a new version in its own folder: everything of the latest older one comes along
static func first_start(base: String, places: PackedStringArray = PackedStringArray()) -> bool:
	if not saves_in(_dir(base) + "saves").is_empty() or FileAccess.file_exists(_dir(base) + "config/settings.cfg"):
		return false
	var l := find(base, places)
	if l.is_empty():
		return false
	var r := take_all(l[0], _dir(base) + "saves")
	if int(r[0]) == 0:
		return false
	take_config(String(l[0]["base"]), base)
	taken = {"n": int(r[0]), "from": String(l[0]["base"]), "version": String(l[0]["version"]), "mirror": bool(l[0]["mirror"])}
	return true

# ------------------------------------------------------------------ to another computer
## a copy of all saves and the settings as a folder in the documents: returns the folder or ""
static func export_to(dir: String, base: String) -> String:
	var out := _dir(dir) + "SanMirado_%s/" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var s := saves_in(_dir(base) + "saves")
	if s.is_empty() or DirAccess.make_dir_recursive_absolute(out + "saves") != OK:
		return ""
	for k in s:
		if DirAccess.copy_absolute(String(s[k]["path"]), out + "saves/save_%d.json" % int(k)) != OK:
			return ""
	take_config(base, out)
	return out
