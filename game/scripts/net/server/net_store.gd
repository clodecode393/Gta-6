class_name NetStore
extends RefCounted
## The server's database: every record is a file of its own (a table is a folder), written into a new file first that
## then takes the place of the old one, with a checksum in front. The version before it stays next to it as .bak, and
## twice a day the whole database is packed into backups/. A broken file never takes the rest with it: it is read from
## .bak or from the newest backup, and is never replaced by an empty record.

const SCHEMA := 3        # version of the records; NetStore.up() brings older ones up to it
const KEEP := 28         # packed backups

var dir := ""
var _dirty := {}         # "table/id" → true
var tables := {}         # table → {id: record}
var broken: Array = []   # what could not be read at all (stays on the disk, is never written over)
var restored := 0
var upgraded := 0
var _last_pack := 0

func open(path: String) -> bool:
	dir = path
	if DirAccess.make_dir_recursive_absolute(dir + "/backups") != OK and not DirAccess.dir_exists_absolute(dir + "/backups"):
		return false
	var meta := _read(dir + "/meta.json")
	if int(meta.get("schema", SCHEMA)) > SCHEMA:
		push_error("the database was made by a newer server")
		return false
	if not meta.is_empty() and int(meta["schema"]) < SCHEMA:
		pack("before_v%d" % SCHEMA)      # (a copy of everything before the records change)
	for t: String in ["accounts", "groups", "dms", "worlds"]:
		_load(t)
	if meta.is_empty():
		meta = {"created": now()}
	meta["schema"] = SCHEMA
	_write(dir + "/meta.json", meta)
	flush()
	_last_pack = now()
	return true

static func now() -> int:
	return int(Time.get_unix_time_from_system())

func _load(t: String) -> void:
	var out := {}
	tables[t] = out
	var td := dir + "/" + t
	DirAccess.make_dir_recursive_absolute(td)
	var seen := {}
	for f in DirAccess.get_files_at(td):
		for ext: String in [".json", ".json.bak", ".json.tmp"]:
			if f.ends_with(ext):
				seen[f.trim_suffix(ext)] = true
				break
	for id: String in seen:
		var p := td + "/" + id + ".json"
		var r := _read(p)
		if r.is_empty():
			r = _read(p + ".bak")
			if r.is_empty():
				r = _from_backup(t + "/" + id + ".json")
			if r.is_empty():
				if FileAccess.file_exists(p):
					broken.append(t + "/" + id)
				continue
			restored += 1
			_dirty[t + "/" + id] = true
		if int(r.get("v", 1)) < SCHEMA:
			up(t, r)
			upgraded += 1
			_dirty[t + "/" + id] = true
		out[id] = r

## a record of an older server: what it has stays, what it lacks is added
static func up(t: String, r: Dictionary) -> void:
	if t == "accounts":
		if int(r.get("v", 1)) < 2 and r.get("friends") is Dictionary:
			r["friends"] = (r["friends"] as Dictionary).keys()      # (v1 kept them as a set)
		LifeState._merge(r, NetServer.new_account())
	elif t == "groups":
		LifeState._merge(r, NetGroups.new_group())
	elif t == "worlds":
		LifeState._merge(r, NetSession.new_world())
	r["v"] = SCHEMA

func has(t: String, id: String) -> bool:
	return (tables[t] as Dictionary).has(id)

func rec(t: String, id: String) -> Dictionary:
	return (tables[t] as Dictionary).get(id, {})

func put(t: String, id: String, r: Dictionary) -> void:
	r["v"] = SCHEMA
	tables[t][id] = r
	_dirty[t + "/" + id] = true

func touch(t: String, id: String) -> void:
	if (tables[t] as Dictionary).has(id):
		_dirty[t + "/" + id] = true

## out of the database, into the trash folder: a group closed by mistake can still be brought back by hand
func drop(t: String, id: String) -> void:
	(tables[t] as Dictionary).erase(id)
	_dirty.erase(t + "/" + id)
	DirAccess.make_dir_recursive_absolute(dir + "/trash")
	var p := "%s/%s/%s.json" % [dir, t, id]
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, "%s/trash/%s_%s_%d.json" % [dir, t, id, now()])
	DirAccess.remove_absolute(p + ".bak")

func flush() -> int:
	var n := 0
	for k: String in _dirty.keys():
		var a := k.split("/")
		if k in broken or not (tables[a[0]] as Dictionary).has(a[1]):
			_dirty.erase(k)
			continue
		if _write("%s/%s.json" % [dir, k], tables[a[0]][a[1]]):
			_dirty.erase(k)
			n += 1
	if now() - _last_pack > 12 * 3600:
		_last_pack = now()
		pack("auto")
	return n

func _write(p: String, r: Dictionary) -> bool:
	var js := JSON.stringify(r)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_line(js.sha256_text())
	var ok := f.store_string(js)
	f.close()
	if not ok:
		return false
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(p + ".tmp", p) == OK

static func parse(txt: String) -> Dictionary:
	var i := txt.find("\n")
	if i != 64 or txt.substr(65).sha256_text() != txt.substr(0, 64):
		return {}
	var d: Variant = JSON.parse_string(txt.substr(65))
	return whole(d) if d is Dictionary else {}

static func _read(p: String) -> Dictionary:
	return parse(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else {}

## JSON knows only fractions: 5.0 → 5 again
static func whole(v: Variant) -> Variant:
	if v is float:
		return int(v) if v == floorf(v) and absf(v) < 9.0e15 else v
	if v is Dictionary:
		for k in (v as Dictionary):
			v[k] = whole(v[k])
	elif v is Array:
		for i in (v as Array).size():
			v[i] = whole(v[i])
	return v

# ------------------------------------------------------------------ packed backups
func pack(tag := "auto") -> String:
	var name := "%s/backups/%s_%s.zip" % [dir, Time.get_datetime_string_from_system(true).replace(":", "-"), tag]
	var z := ZIPPacker.new()
	if z.open(name + ".tmp") != OK:
		return ""
	for t: String in ["accounts", "groups", "dms", "worlds", "."]:
		for f in DirAccess.get_files_at(dir + "/" + t):
			if f.ends_with(".json"):
				z.start_file(f if t == "." else t + "/" + f)
				z.write_file(FileAccess.get_file_as_bytes(dir + "/" + t + "/" + f))
				z.close_file()
	z.close()
	DirAccess.rename_absolute(name + ".tmp", name)
	var all := backups()
	while all.size() > KEEP:
		DirAccess.remove_absolute(dir + "/backups/" + String(all.pop_front()))
	return name

func backups() -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir + "/backups"):
		if f.ends_with(".zip"):
			out.append(f)
	out.sort()
	return out

func _from_backup(path: String) -> Dictionary:
	var all := backups()
	all.reverse()
	for b: String in all:
		var z := ZIPReader.new()
		if z.open(dir + "/backups/" + b) != OK:
			continue
		var r := parse(z.read_file(path).get_string_from_utf8()) if z.file_exists(path) else {}
		z.close()
		if not r.is_empty():
			return r
	return {}

# ------------------------------------------------------------------ large files: a player's own progress in a group
func blob_path(gid: String, uid: String) -> String:
	return "%s/progress/%s/%s.bin" % [dir, gid, uid]

func put_blob(gid: String, uid: String, data: PackedByteArray) -> bool:
	var p := blob_path(gid, uid)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null or not f.store_buffer(data):
		return false
	f.close()
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(p + ".tmp", p) == OK

func get_blob(gid: String, uid: String) -> PackedByteArray:
	var p := blob_path(gid, uid)
	for q: String in [p, p + ".bak"]:
		if FileAccess.file_exists(q):
			return FileAccess.get_file_as_bytes(q)
	return PackedByteArray()
