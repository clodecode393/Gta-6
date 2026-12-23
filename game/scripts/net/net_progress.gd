class_name NetProgress
extends RefCounted
## What a player owns in the world of a group: a save of its own, apart from the saves of the single game (which are
## never opened for writing here). It lies on the server with the account, and a copy on this computer.

static func dir(gid: String) -> String:
	return Settings.saves_dir + "/online/%s/%s" % [String(Net.me.get("id", "x")).validate_filename(), gid.validate_filename()]

static func file(gid: String) -> String:
	return dir(gid) + "/save_0.json"

## from now on „save" and „load" mean the files of this group
static func open(gid: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir(gid))
	Game.mp_dir = dir(gid)

static func close() -> void:
	Game.mp_dir = ""

## the progress from the server; from this computer if the server has none
static func fetch(gid: String) -> bool:
	var r := await Net.ask("p_get", {"g": gid}, 30.0)
	var b := Marshalls.base64_to_raw(String(r.get("data", ""))) if String(r.get("data", "")) != "" else PackedByteArray()
	var txt := unpack(b)
	if txt != "":
		var f := FileAccess.open(file(gid) + ".tmp", FileAccess.WRITE)
		if f != null and f.store_string(txt):
			f.close()
			DirAccess.rename_absolute(file(gid) + ".tmp", file(gid))
			return true
	return not Game.read_save(0).is_empty()

static func pack(txt: String) -> PackedByteArray:
	var raw := txt.to_utf8_buffer()
	var out := PackedByteArray([1, 0, 0, 0, 0])
	out.encode_u32(1, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out

static func unpack(b: PackedByteArray) -> String:
	if b.size() < 6 or b[0] != 1:
		return ""
	var n := b.decode_u32(1)
	var raw := b.slice(5).decompress(n, FileAccess.COMPRESSION_ZSTD) if n < 80_000_000 else PackedByteArray()
	var txt := raw.get_string_from_utf8() if raw.size() == n else ""
	return txt if JSON.parse_string(txt) is Dictionary else ""

static func write(gid: String) -> void:
	var txt := JSON.stringify(Game.to_dict())
	var p := Settings.saves_dir + "/online/%s/%s/save_0.json" % [String(Net.me.get("id", "x")).validate_filename(), gid.validate_filename()]
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f != null and f.store_string(txt):
		f.close()
		DirAccess.rename_absolute(p + ".tmp", p)
	Net.ask("p_put", {"g": gid, "data": Marshalls.raw_to_base64(pack(txt))}, 30.0)
