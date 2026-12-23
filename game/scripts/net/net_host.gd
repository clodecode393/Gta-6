class_name NetHost
extends RefCounted
## „Мой сервер": the same program started a second time without a picture. It runs beside the game, keeps its data in the
## program data of the system and tells what it is doing in a small file there.

static func dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hostdir="):
			return a.substr(10)
	return NetServer.default_dir()

## {} if no server runs here
static func status() -> Dictionary:
	var p := dir() + "/status.json"
	if not FileAccess.file_exists(p):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary and int(Time.get_unix_time_from_system()) - int(d.get("t", 0)) < 15:
		return d
	return {}

static func start(public: bool, keep: bool) -> bool:
	if not status().is_empty() and not status().has("error"):
		return true
	DirAccess.make_dir_recursive_absolute(dir())
	DirAccess.remove_absolute(dir() + "/stop")
	DirAccess.remove_absolute(dir() + "/status.json")
	beat()
	var args := PackedStringArray(["--headless"])
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--log-file", dir() + "/server.log", "--", "--server", "--data=" + dir()])
	if public:
		args.append("--public")
	if not keep:
		args.append("--with-game")
	return OS.create_process(OS.get_executable_path(), args) > 0

static func stop() -> void:
	var f := FileAccess.open(dir() + "/stop", FileAccess.WRITE)
	if f:
		f.store_string("stop")

## a sign of life of the game: a server started „only while I play" goes out by itself when it stays away
static func beat() -> void:
	var f := FileAccess.open(dir() + "/game_alive", FileAccess.WRITE)
	if f:
		f.store_string(str(int(Time.get_unix_time_from_system())))
