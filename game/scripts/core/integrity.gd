class_name Integrity
extends RefCounted
## Are the files of the game all there and as they were packed? files.json beside the game holds their sizes and SHA-256.
## Nothing is repaired or bypassed: the player is told which file it is about.

const BLOCKED := "SanMirado не удалось запустить. Защитная программа заблокировала один из файлов. Проверьте уведомления антивируса или обратитесь к разработчикам игры."

static func dir() -> String:
	return "" if OS.has_feature("editor") or Device.real() else OS.get_executable_path().get_base_dir() + "/"

static func list(from := "") -> Dictionary:
	var p := (from if from != "" else dir()) + "files.json"
	if p == "files.json" or not FileAccess.file_exists(p):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d["files"] if d is Dictionary and (d as Dictionary).get("files") is Dictionary else {}

## [[file, what: "missing" / "locked" / "changed"]…]; full: the contents too, not only the size
static func check(full: bool, from := "") -> Array:
	var bad := []
	var base := from if from != "" else dir()
	var l := list(base)
	for f: String in l:
		var p := base + f
		if not FileAccess.file_exists(p):
			bad.append([f, "missing"])
			continue
		var h := FileAccess.open(p, FileAccess.READ)
		if h == null:
			bad.append([f, "locked"])
			continue
		var n := h.get_length()
		h.close()
		if n != int(l[f]["size"]):
			bad.append([f, "changed"])
		elif full and FileAccess.get_sha256(p) != String(l[f]["sha256"]):
			bad.append([f, "changed"])
	return bad

static func words(bad: Array) -> Array:
	var out := []
	if bad.any(func(b: Array) -> bool: return b[1] != "changed"):
		out.append(BLOCKED)
	for b: Array in bad:
		out.append({"missing": "Нет файла: %s", "locked": "Файл не открывается: %s", "changed": "Файл повреждён или изменён: %s"}[b[1]] % b[0])
	out.append("Скачайте игру заново с официальной страницы. Сохранения при этом останутся на месте.")
	return out
