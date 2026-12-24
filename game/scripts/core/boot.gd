extends Node
## The very first script of the game. An update of the contents lies beside the game as a file of its own (update/…); it is
## put on top here, before anything else has been read. The files of the installation are never changed: taking an update
## back means leaving it out. No other class of the game may be named in this script (it would be read too early).

var own := ""             # the version of the installation itself
var base := ""            # what an update has to fit: engine settings and this script (data/base.json, made when packing)
var pack := ""            # the version of the update in use
var note := ""            # "back": an update did not get as far as the menu twice and was left out

static func number(v: String) -> int:
	var p := v.split(".")
	return (int(p[0]) if p.size() > 0 else 0) * 1000000 + (int(p[1]) if p.size() > 1 else 0) * 1000 + (int(p[2]) if p.size() > 2 else 0)

static func read(p: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else {}
	return d if d is Dictionary else {}

static func write(p: String, d: Dictionary) -> bool:
	var f := FileAccess.open(p, FileAccess.WRITE)
	return f != null and f.store_string(JSON.stringify(d))

## where updates lie: beside the game, or with the data of the player when that folder may not be written to
static func places() -> Array:
	return [OS.get_executable_path().get_base_dir() + "/update/", "user://update/"]

func _init() -> void:
	own = String(ProjectSettings.get_setting("application/config/version", "0"))
	base = String(read("res://data/base.json").get("id", ""))
	if OS.has_feature("editor") or OS.has_feature("mobile"):
		return
	for d: String in places():
		if pack == "" and FileAccess.file_exists(d + "state.json"):
			_use(d)
		_sweep(d)

func _use(d: String) -> void:
	var s := read(d + "state.json")
	var f := d + String(s.get("file", "")).get_file()
	if number(String(s.get("v", "0"))) <= number(own) or String(s.get("base", "-")) != base or not FileAccess.file_exists(f):
		DirAccess.remove_absolute(d + "state.json")      # (a newer installation, or half an update)
		return
	if int(s.get("tries", 0)) >= 2:
		note = "back"
		DirAccess.remove_absolute(d + "state.json")
		return
	s["tries"] = int(s.get("tries", 0)) + 1
	write(d + "state.json", s)
	var h := FileAccess.open(f, FileAccess.READ)
	if h == null or h.get_length() != int(s.get("size", 0)) or not ProjectSettings.load_resource_pack(f, true):
		note = "back"
		DirAccess.remove_absolute(d + "state.json")
		return
	pack = String(s["v"])
	ProjectSettings.set_setting("application/config/version", pack)

## files of updates that are not in use any more
func _sweep(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	var keep := String(read(d + "state.json").get("file", ""))
	for f in DirAccess.get_files_at(d):
		if f != keep and f != "state.json":
			DirAccess.remove_absolute(d + f)
