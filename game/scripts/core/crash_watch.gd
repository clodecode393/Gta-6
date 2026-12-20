class_name CrashWatch
extends Node
## Crash diagnostics. While the game runs a marker file exists; a clean quit removes it, so if it is still
## there at the next start the previous session ended abruptly (crash, driver reset, killed). Every 15 s a
## one-line status (FPS, RAM, video memory, objects, cars, peds, mission, place, preset, renderer) is appended
## to logs/status.log, so the last lines before a crash show what the game was doing. Godot's own log with
## any engine error or crash backtrace is user://logs/godot.log.

const PERIOD := 15.0
const MAX_BYTES := 400000

static var crashed_last_time := false
var _t := 0.0
var _dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dir = log_dir()
	DirAccess.make_dir_recursive_absolute(_dir)
	var marker := _dir + "session_running"
	crashed_last_time = FileAccess.file_exists(marker)
	if crashed_last_time:
		_append("=== previous session did not end cleanly (crash or forced close) ===")
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
	_rotate()
	_append("=== start %s | %s | %s | preset %s renderer %s | %s %s" % [Time.get_datetime_string_from_system(), OS.get_name(),
		RenderingServer.get_video_adapter_name(), Settings.g("preset"), RenderingServer.get_current_rendering_method(),
		OS.get_processor_name(), "%d threads" % OS.get_processor_count()])

static func log_dir() -> String:
	return ProjectSettings.globalize_path("user://logs/")

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = PERIOD
	_append(status_line())

func status_line() -> String:
	var w := GameWorld.instance
	var where := "menu"
	var mission := "-"
	var cars := 0
	var peds := 0
	if w and is_instance_valid(w) and w.player:
		var p := w.player.global_position
		var di := WorldGen.district_at(p.x, p.z)
		var dn: String = str(WorldGen.DISTRICT_NAMES[di]) if di >= 0 and di < WorldGen.DISTRICT_NAMES.size() else "?"
		where = "%s (%d, %d)%s" % [dn, roundi(p.x), roundi(p.z),
			" in " + w.player.vehicle.model_id if w.player.vehicle else ""]
		if w.missions and w.missions.active:
			mission = String(w.missions.active.id)
		cars = get_tree().get_nodes_in_group("vehicles").size()
		peds = w.peds.peds.size() if w.peds else 0
	return "%s fps %d | ram %d MB | vram %d MB | objects %d nodes %d | cars %d peds %d | wanted %d | mission %s | %s" % [
		Time.get_time_string_from_system(), Engine.get_frames_per_second(),
		roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		cars, peds, Game.wanted, mission, where]

func _append(line: String) -> void:
	var path := _dir + "status.log"
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)

func _rotate() -> void:
	var path := _dir + "status.log"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f and f.get_length() > MAX_BYTES:
			f = null
			DirAccess.rename_absolute(path, _dir + "status_old.log")

## call on a clean quit
func clean_exit() -> void:
	_append("=== clean exit %s" % Time.get_datetime_string_from_system())
	DirAccess.remove_absolute(_dir + "session_running")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _dir != "":
			clean_exit()
