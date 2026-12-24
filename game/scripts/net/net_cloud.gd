class_name NetCloud
extends RefCounted
## Saved games of the single game kept with the account, for playing on at the computer and on the phone. The server
## counts a revision for every slot. Each device remembers the revision and the contents it last agreed on, so it can tell
## who has something new: only here - it goes up; only there - it comes down; both - nobody is overwritten, the player
## is asked. What gets replaced here is kept as a copy.

const SLOTS := 6

static var busy := false
static var list := {}                 # slot -> what the server has: {rev, t, day, money, play, ver, dev}
static var said := ""

static func on() -> bool:
	return Net.logged_in() and Net.state == Net.ONLINE and bool(Settings.g("cloud_saves"))

static func _book_path() -> String:
	return Settings.saves_dir + "/cloud.json"

## {account: {slot: [revision, checksum of the file as it was then]}}
static func book() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_book_path())) if FileAccess.file_exists(_book_path()) else {}
	return d if d is Dictionary else {}

static func _note(slot: int, rev: int, sum: String) -> void:
	var b := book()
	var u := String(Net.me.get("id", ""))
	if not b.has(u):
		b[u] = {}
	b[u][str(slot)] = [rev, sum]
	var f := FileAccess.open(_book_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(b))

static func path(slot: int) -> String:
	return Settings.saves_dir + "/save_%d.json" % slot

static func _sum(slot: int) -> String:
	return FileAccess.get_md5(path(slot)) if FileAccess.file_exists(path(slot)) else ""

static func about(d: Dictionary) -> Dictionary:
	return {"day": int(d.get("day", 1)), "money": int(d.get("money", 0)), "play": int(float((d.get("stats", {}) as Dictionary).get("play_time", 0.0))), "ver": Settings.game_version(),
		"dev": OS.get_name(), "at": String(d.get("saved_at", ""))}

static func read(slot: int) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(slot))) if FileAccess.file_exists(path(slot)) else {}
	return d if d is Dictionary else {}

## what is to be done with a slot: "" nothing, "up", "down", "ask", "newer" (made by a newer version of the game)
static func plan(slot: int) -> String:
	var there: Dictionary = list.get(str(slot), {})
	var mine := _sum(slot)
	var last: Array = (book().get(String(Net.me.get("id", "")), {}) as Dictionary).get(str(slot), [0, ""])
	var new_here := mine != "" and mine != String(last[1])
	var new_there := not there.is_empty() and int(there["rev"]) != int(last[0])
	if there.is_empty():
		return "up" if mine != "" else ""
	if String(there.get("md5", "")) == mine and mine != "":
		if new_here or new_there:
			_note(slot, int(there["rev"]), mine)
		return ""
	if new_there and Updater.newer(String(there.get("ver", "0")), Settings.game_version()):
		return "newer"
	if new_here and new_there:
		return "ask"
	if new_there or mine == "":
		return "down"
	return "up" if new_here else ""

static func look() -> bool:
	var r := await Net.ask("s_list")
	if r.has("err"):
		said = String(r["err"])
		return false
	list = r["list"]
	return true

## everything that is clear without asking; returns the slots the player has to decide about
static func sync() -> Array:
	if busy or not on():
		return []
	busy = true
	var ask := []
	if await look():
		for slot in SLOTS:
			match plan(slot):
				"up": await put(slot)
				"down": await take(slot)
				"ask": ask.append(slot)
	busy = false
	return ask

## the save of this device to the account; force: the player has decided that this one counts
static func put(slot: int, force := false) -> String:
	var txt := FileAccess.get_file_as_string(path(slot))
	var d := read(slot)
	if d.is_empty():
		return "empty"
	var sum := _sum(slot)
	var last: Array = (book().get(String(Net.me.get("id", "")), {}) as Dictionary).get(str(slot), [0, ""])
	var base := int((list.get(str(slot), {}) as Dictionary).get("rev", 0)) if force else int(last[0])
	var r := await Net.ask("s_put", {"slot": slot, "base": base, "md5": sum, "about": about(d), "data": Marshalls.raw_to_base64(NetProgress.pack(txt))}, 40.0)
	if r.has("err"):
		if String(r["err"]) == "conflict":
			list[str(slot)] = r["d"]
		return String(r["err"])
	list[str(slot)] = r["info"]
	_note(slot, int(r["info"]["rev"]), sum)
	return ""

## the save of the account to this device; what was here stays beside it as a copy
static func take(slot: int) -> String:
	var r := await Net.ask("s_get", {"slot": slot}, 40.0)
	if r.has("err"):
		return String(r["err"])
	var txt := NetProgress.unpack(Marshalls.base64_to_raw(String(r["data"])))
	if txt == "":
		return "bad"
	var p := path(slot)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null or not f.store_string(txt):
		return "bad"
	f.close()
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, Settings.saves_dir + "/before_cloud_%d.json" % slot)
	if DirAccess.rename_absolute(p + ".tmp", p) != OK:
		return "bad"
	list[str(slot)] = r["info"]
	_note(slot, int(r["info"]["rev"]), _sum(slot))
	return ""

## both stay: the one of this device moves to a free slot, the one of the account comes here
static func both(slot: int) -> String:
	for q in range(1, SLOTS):
		if q != slot and not FileAccess.file_exists(path(q)) and not list.has(str(q)):
			DirAccess.copy_absolute(path(slot), path(q))
			var e := await take(slot)
			if e == "":
				e = await put(q)
			return e
	return "full"

## after saving: up it goes if nobody else was faster (else it is sorted out in the menu)
static func saved(slot: int) -> void:
	if on() and Game.mp_dir == "" and not busy:
		busy = true
		if list.is_empty():
			await look()
		if plan(slot) == "up":
			await put(slot)
		busy = false
