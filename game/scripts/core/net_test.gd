extends "res://scripts/core/life_test.gd"
## Tests of the online service against a real server in a process of its own, over real encrypted connections:
## --autotest=net_acc   accounts, passwords, recovery, friends, messages, privacy
##            net_grp   groups, codes, invitations, roles, versions
##            net_keep  server goes down and comes back, damaged and old records, backups
##            net_play  two complete games in one shared world (this one starts the second itself)
##            net_load  many players at once: work of the server, traffic
##            net_bake  writes data/net_points.json

const NC := preload("res://scripts/net/net_client.gd")
const PW := "Мост-на-7-ветрах"
var dir := ""
var port := 0
var pids: Array = []
var addr := ""

func _ready() -> void:
	main = get_parent()
	mode = main.autotest
	await get_tree().process_frame
	if mode == "net_b":
		await _bot()
		return
	dir = OS.get_user_data_dir() + "/srv_%s_%d" % [mode, int(Time.get_unix_time_from_system())]
	port = 25000 + (mode.hash() % 900)
	Settings.data["show_fps"] = false
	await call("_" + mode)
	_kill()
	print("==== NET RESULTS ====")
	var fails := 0
	for r in results:
		if not r[1]:
			print("FAIL %s  %s" % [r[0], r[2]])
			fails += 1
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()

func _kill() -> void:
	for p: int in pids:
		if OS.is_process_running(p):
			OS.kill(p)
	pids = []

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _till(f: Callable, secs := 8.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return bool(f.call())

func _exe(args: Array) -> int:
	var a: Array = ["--headless"]
	if OS.has_feature("editor"):
		a.append_array(["--path", ProjectSettings.globalize_path("res://")])
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(a + args))
	pids.append(pid)
	return pid

func _serve(limits := {}) -> int:
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.remove_absolute(dir + "/status.json")
	var l := {"iterations": 3000, "register_hour": 500, "code_wait": 4, "login_wait": 4, "per_ip": 200}
	l.merge(limits, true)
	var f := FileAccess.open(dir + "/server.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Проверка", "limits": l}))
	f.close()
	var pid := _exe(["--log-file", dir + "/server.log", "--", "--server", "--data=" + dir, "--port=%d" % port])
	await _till(func() -> bool: return FileAccess.file_exists(dir + "/status.json"), 30.0)
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/status.json"))
	addr = String(s.get("self", ""))
	return pid

func _down(pid: int) -> bool:
	var f := FileAccess.open(dir + "/stop", FileAccess.WRITE)
	f.store_string("x")
	f.close()
	var ok := await _till(func() -> bool: return not OS.is_process_running(pid), 15.0)
	pids.erase(pid)
	return ok

## a game of its own as far as the server can tell: connection, login file, everything
func _client(tag: String, keep_file := false) -> Node:
	var c: Node = NC.new()
	c.name = "C_" + tag
	add_child(c)
	c._file = dir + "/client_%s.dat" % tag
	c.cfg = {"server": "", "id": "", "name": "", "token": "", "keep": true, "certs": {}, "sound": false, "stats": false, "toast": {}, "invite_mins": 60, "region": "any", "host": {}}
	c._token = ""
	if keep_file:
		var f := FileAccess.open_encrypted_with_pass(c._file, FileAccess.READ, c._pass())
		c.cfg.merge(JSON.parse_string(f.get_as_text()), true)
		c._token = c.cfg["token"]
		c.start()
	else:
		c.use_server(addr)
	await _till(func() -> bool: return c.state == c.ONLINE and not c.server.is_empty() and (not keep_file or not c.me.is_empty()))
	return c

func _err(r: Dictionary) -> String:
	return String(r.get("err", ""))

func _heard(c: Node, l: Array) -> void:
	c.event.connect(func(e: String, d: Dictionary) -> void: l.append([e, d]))

static func _got(l: Array, e: String) -> Dictionary:
	for q: Array in l:
		if q[0] == e:
			return q[1] if not (q[1] as Dictionary).is_empty() else {"_": 1}
	return {}

# ================================================================== accounts
func _net_acc() -> void:
	await _serve({"iterations": 50000})
	var a := await _client("a")
	_check("tls", a.state == a.ONLINE and addr.contains("#"), addr)
	# a server with another key is not trusted
	var x := await _client("x")
	x.stop()
	x.cfg["certs"] = {}
	x.cfg["server"] = addr.get_slice("#", 0) + "#00112233445566778899"
	x.start()
	await _till(func() -> bool: return x.why == "cert", 6.0)
	_check("wrong_server_refused", x.why == "cert" and x.state != x.ONLINE, x.why)
	x.queue_free()
	_check("no_login_no_data", _err(await a.ask("friends")) == "auth", "")
	_check("reg_empty", _err(await a.register("", PW, PW, true)) == "empty", "")
	_check("reg_differs", _err(await a.register("Алекс_7", PW, PW + "1", true)) == "pw_same" and NetProto.text("pw_same") == "Пароли не совпадают. Проверьте введённые данные", "")
	_check("reg_short", _err(await a.register("Алекс_7", "ab1", "ab1", true)) == "pw_short", "")
	_check("reg_weak", _err(await a.register("Алекс_7", "qwerty123", "qwerty123", true)) == "pw_weak", "")
	_check("reg_bad_name", _err(await a.register("a b", PW, PW, true)) == "name_short", "")
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = await a.register("Алекс_7", PW, PW, true)
	_check("register", r.has("me") and String(r["me"]["id"]).begins_with("SM-") and String(r["code"]).length() >= 20, "%s, %d ms" % [r.get("me", r).get("id", str(r)), Time.get_ticks_msec() - t0])
	var code := String(r["code"])
	var id := String(r["me"]["id"])
	var b := await _client("b")
	_check("reg_taken", _err(await b.register("алекс_7", PW, PW, true)) == "name_taken" and NetProto.text("name_taken") == "Этот никнейм уже используется. Выберите другой", "")
	r = await b.register("Bogdan", PW, PW, true)
	var idb := String(r["me"]["id"])
	_check("second", idb != id, "")
	# what lies on the disks: no password anywhere
	await _wait(2.5)
	var raw := ""
	for f in ["accounts/%s.json" % id, "server.log", "status.json", "server.json"]:
		raw += FileAccess.get_file_as_string(dir + "/" + f)
	raw += FileAccess.get_file_as_bytes(dir + "/client_a.dat").get_string_from_ascii()
	var rec := NetStore.parse(FileAccess.get_file_as_string(dir + "/accounts/%s.json" % id))
	_check("no_plain_password", not raw.contains(PW) and not raw.contains(PW.uri_encode()) and not raw.contains(code) and not raw.contains(String(a._token)), "")
	_check("salted_hash", int(rec["pw"]["n"]) == 50000 and str(rec["pw"]) != str(rec["rec"]), str(rec["pw"].keys()))
	# login, wrong password, attempts
	await a.logout()
	_check("logout", a.me.is_empty() and _err(await a.ask("friends")) == "auth", "")
	_check("login_empty", _err(await a.login("Алекс_7", "", true)) == "empty", "")
	r = await a.login("Алекс_7", "Не-тот-пароль-1", true)
	_check("login_wrong", _err(r) == "login" and int(r["d"]["left"]) == 5, str(r))
	r = await a.login("Нет_такого", "Не-тот-пароль-1", true)
	_check("login_unknown_same_answer", _err(r) == "login", "")
	for i in 5:
		r = await a.login("Алекс_7", "Не-тот-пароль-%d" % i, true)
	r = await a.login("Алекс_7", PW, true)
	_check("brute_force_locked", _err(r) == "locked", str(r))
	await _wait(4.3)
	r = await a.login("алекс_7", PW, true)
	_check("login", r.has("me") and String(r["me"]["id"]) == id, str(r).substr(0, 80))
	# quick login: the program is started again
	a.stop()
	a.queue_free()
	await _wait(0.2)
	a = await _client("a", true)
	_check("quick_login", String(a.me.get("id", "")) == id, "")
	# another device, sessions
	var a2 := await _client("a2")
	await a2.login("Алекс_7", PW, false)
	r = await a.ask("devices")
	_check("devices", (r["list"] as Array).size() == 2, str((r["list"] as Array).size()))
	a.friends["probe"] = 1
	r = await a.ask("drop_device", {"id": null})
	await _till(func() -> bool: return a2.me.is_empty(), 4.0)
	_check("drop_devices", (r["list"] as Array).size() == 1 and a2.me.is_empty() and not a.me.is_empty(), "")
	# recovery
	_check("reset_name_only", _err(await a2.reset("Алекс_7", "", PW + "x", PW + "x")) == "recovery", "")
	r = await a2.reset("Алекс_7", code.to_lower().replace("-", " "), PW + "Новый2", PW + "Новый2")
	_check("reset", r.has("me") and String(r["me"]["id"]) == id and String(r["code"]) != code, str(r).substr(0, 90))
	await _till(func() -> bool: return a.me.is_empty(), 4.0)
	_check("reset_throws_out", a.me.is_empty(), "")
	_check("old_password_dead", _err(await a.login("Алекс_7", PW, true)) == "login", "")
	_check("old_code_dead", _err(await a.reset("Алекс_7", code, PW, PW)) == "recovery", "")
	await a.login("Алекс_7", PW + "Новый2", true)
	_check("change_wrong_old", _err(await a.ask("password", {"old": "x", "pw": PW, "pw2": PW})) == "login", "")
	r = await a.ask("password", {"old": PW + "Новый2", "pw": PW, "pw2": PW})
	_check("change_password", _err(r) == "" and _err(await a2.login("Алекс_7", PW, true)) == "", str(r))
	a2.stop()
	# nickname
	r = await a.ask("rename", {"name": "Bogdan"})
	_check("rename_taken", _err(r) == "name_taken", "")
	r = await a.ask("rename", {"name": "Алекс_Новый"})
	_check("rename_keeps_id", String(r["me"]["name"]) == "Алекс_Новый" and String(r["me"]["id"]) == id, "")
	r = await a.ask("rename", {"name": "Алекс_3"})
	_check("rename_limit", _err(r) == "rename_wait" and int(r["d"]["wait"]) > 600000, str(r))
	# friends
	var ea := []
	var eb := []
	_heard(a, ea)
	_heard(b, eb)
	_check("add_unknown", _err(await a.ask("add", {"who": "SM-1"})) == "no_player", "")
	_check("add_self", _err(await a.ask("add", {"who": id})) == "self", "")
	r = await a.ask("add", {"who": idb.to_lower()})
	await _till(func() -> bool: return not _got(eb, "request").is_empty() and not (b.friends["in"] as Array).is_empty())
	_check("request_arrives", String(_got(eb, "request").get("name", "")) == "Алекс_Новый" and (b.friends["in"] as Array).size() == 1, str(r).substr(0, 80))
	_check("request_twice", _err(await a.ask("add", {"who": "Bogdan"})) == "req_already", "")
	b.take_friends(await b.ask("answer", {"id": id, "yes": true}))
	await _till(func() -> bool: return (a.friends["friends"] as Array).size() == 1)
	_check("both_friends", (a.friends["friends"] as Array).size() == 1 and (b.friends["friends"] as Array).size() == 1 and String(a.friends["friends"][0]["status"]) != "offline", str(a.friends["friends"]).substr(0, 200))
	_check("no_second_time", _err(await a.ask("add", {"who": idb})) == "friends_already", "")
	b.stop()
	await _till(func() -> bool: return not _got(ea, "friend_off").is_empty())
	_check("friend_offline_told", not _got(ea, "friend_off").is_empty() and String(a.friends["friends"][0]["status"]) == "offline", "")
	b.start()
	await _till(func() -> bool: return not _got(ea, "friend_on").is_empty())
	_check("friend_online_told", not _got(ea, "friend_on").is_empty(), "")
	await _till(func() -> bool: return not b.me.is_empty())
	# messages, filter, privacy, blocking
	r = await a.ask("dm", {"id": idb, "text": "Привет! Едем в порт?"})
	await _till(func() -> bool: return not _got(eb, "dm").is_empty())
	_check("dm", String(_got(eb, "dm").get("text", "")) == "Привет! Едем в порт?", str(r))
	r = await b.ask("dms", {"id": id})
	_check("dm_history", (r["l"] as Array).size() == 1, "")
	await a.ask("dm", {"id": idb, "text": "ты сука"})
	r = await b.ask("dms", {"id": id})
	_check("filter", not String(r["l"][-1]["text"]).contains("сука"), String(r["l"][-1]["text"]))
	var n := 0
	for i2 in 14:
		n += 1 if _err(await a.ask("dm", {"id": idb, "text": "спам %d" % i2})) == "slow" else 0
	_check("anti_spam", n >= 4, "%d refused" % n)
	await b.ask("set", {"priv": {"online": false, "profile": "none"}})
	r = await a.ask("profile", {"id": idb})
	_check("privacy", not r["p"].has("stats") and String(r["p"]["status"]) == "offline", str(r).substr(0, 120))
	await b.ask("set", {"priv": {"online": true, "profile": "all"}, "about": "Люблю море", "likes": ["sea", "drive"]})
	r = await a.ask("profile", {"id": idb})
	_check("profile", String(r["p"]["about"]) == "Люблю море" and int(r["p"]["stats"]["msgs"]) >= 0 and int(r["p"]["created"]) > 0, "")
	var ip_seen := str(await a.ask("profile", {"id": idb})) + str(await a.ask("friends"))
	_check("no_ip_shown", not ip_seen.contains("127.0.0.1"), "")
	b.take_friends(await b.ask("block", {"id": id}))
	await _till(func() -> bool: return (a.friends["friends"] as Array).is_empty())
	_check("block", (a.friends["friends"] as Array).is_empty() and _err(await a.ask("add", {"who": idb})) == "blocked" and _err(await a.ask("dm", {"id": idb, "text": "ау"})) in ["blocked", "slow"], "")
	_check("report", _err(await b.ask("report", {"id": id, "why": "спам"})) == "" and FileAccess.get_file_as_string(dir + "/reports.jsonl").contains("спам"), "")
	# nonsense does not hurt the server
	a._ws.send_text("{\"c\":\"friends\",\"i\":\"zz\",\"a\":[1,2]}")
	a._ws.send_text("not json at all")
	a._ws.send(PackedByteArray([1, 2, 3]), WebSocketPeer.WRITE_MODE_BINARY)
	await _wait(0.4)
	_check("survives_nonsense", _err(await b.ask("friends")) == "", "")

# ================================================================== groups
func _pair(names: Array) -> Array:
	var out := []
	for n: String in names:
		var c := await _client(n)
		await c.register(n, PW, PW, true)
		out.append(c)
	return out

func _befriend(a: Node, b: Node) -> void:
	await a.ask("add", {"who": b.me["id"]})
	b.take_friends(await b.ask("answer", {"id": a.me["id"], "yes": true}))
	await a.refresh_friends()

func _net_grp() -> void:
	await _serve()
	var l := await _pair(["Anna", "Boris", "Clara", "Denis"])
	var a: Node = l[0]
	var b: Node = l[1]
	var c: Node = l[2]
	var d: Node = l[3]
	await _befriend(a, b)
	var eb := []
	_heard(b, eb)
	var ec := []
	_heard(c, ec)
	var r: Dictionary = await a.ask("g_create", {"name": "Ночные гонки", "desc": "Катаемся по набережной", "max": 2, "access": "open", "region": "eu", "mode": "race"})
	var g: Dictionary = r["g"]
	var gid := String(g["id"])
	_check("create", String(g["role"]) == "owner" and int(g["max"]) == 2 and String(g["owner_name"]) == "Anna", str(r).substr(0, 100))
	await _till(func() -> bool: return not _got(eb, "friend_group").is_empty(), 3.0)
	_check("friend_told_of_group", String(_got(eb, "friend_group").get("gname", "")) == "Ночные гонки", "")
	r = await b.ask("g_list", {"q": "ночные", "owner": "ann", "region": "eu", "mode": "race", "access": "open", "sort": "new", "same": true})
	var card: Dictionary = r["list"][0]
	_check("list_filters", int(r["n"]) == 1 and String(card["name"]) == "Ночные гонки" and card.has("desc") and card.has("created") and card["ver"].has("game"), "")
	_check("list_filters_out", int((await b.ask("g_list", {"region": "as"}))["n"]) == 0 and int((await b.ask("g_list", {"min": 1}))["n"]) == 0, "")
	# 1. joining an open group; full; the same version
	r = await a.enter(gid)
	r = await b.enter(gid)
	_check("join_open", _err(r) == "" and String(r["g"]["role"]) == "member" and r.has("world"), _err(r))
	_check("full", _err(await c.enter(gid)) == "full", "")
	r = await c.ask("g_list", {})
	_check("counts", int(r["list"][0]["in"]) == 2, "")
	_check("mine", ((await b.ask("g_mine"))["list"] as Array).size() == 1, "")
	# rights of a member
	var refused := []
	for q: Array in [["g_edit", {"g": gid, "name": "Моя"}], ["g_kick", {"g": gid, "id": a.me["id"]}], ["g_ban", {"g": gid, "id": a.me["id"]}], ["g_role", {"g": gid, "id": b.me["id"], "role": "owner"}],
			["g_owner", {"g": gid, "id": b.me["id"]}], ["g_close", {"g": gid}], ["g_code", {"g": gid}], ["g_restore", {"g": gid, "what": "new"}], ["g_save", {"g": gid}]]:
		refused.append(_err(await b.ask(q[0], q[1])))
	_check("member_has_no_owner_rights", refused.all(func(e: String) -> bool: return e == "rights"), str(refused))
	_check("stranger_neither", _err(await c.ask("g_edit", {"g": gid, "name": "x"})) == "rights", "")
	# roles
	r = await a.ask("g_role", {"g": gid, "id": b.me["id"], "role": "admin"})
	_check("role_given", (r["g"]["people"] as Array).any(func(p: Dictionary) -> bool: return p["id"] == b.me["id"] and p["role"] == "admin"), "")
	_check("admin_may_edit", _err(await b.ask("g_edit", {"g": gid, "desc": "Новое описание", "max": 4})) == "", "")
	_check("admin_may_not", _err(await b.ask("g_edit", {"g": gid, "access": "invite"})) == "rights" and _err(await b.ask("g_kick", {"g": gid, "id": a.me["id"]})) == "rights" and _err(await b.ask("g_role", {"g": gid, "id": b.me["id"], "role": "owner"})) == "rights", "")
	# 2. by code
	r = await a.ask("g_create", {"name": "Закрытый клуб", "max": 8, "access": "code"})
	var g2: Dictionary = r["g"]
	var code := String(g2["code"])
	_check("code_made", code.length() == 8, code)
	_check("code_needed", _err(await c.enter(String(g2["id"]))) == "need_code", "")
	r = await c.ask("g_by_code", {"code": "ZZZZ2222"})
	_check("code_wrong", _err(r) == "code" and int(r["d"]["left"]) == 4, str(r))
	r = await c.ask("g_by_code", {"code": code.to_lower()})
	_check("code_right", _err(r) == "" and String(r["g"]["id"]) == String(g2["id"]), str(r).substr(0, 80))
	_check("code_not_shown", not str(r).contains("\"" + code + "\"") or not (r["g"] as Dictionary).has("code"), "")
	_check("code_enter", _err(await c.enter(String(g2["id"]), code)) == "", "")
	await c.ask("g_exit")
	r = await a.ask("g_code", {"g": g2["id"]})
	_check("code_changed", String(r["g"]["code"]) != code and _err(await d.ask("g_by_code", {"code": code})) == "code", "")
	for i in 5:
		r = await d.ask("g_by_code", {"code": "AAAA%d" % (2222 + i)})
	_check("code_brute_force", _err(await d.ask("g_by_code", {"code": r.get("x", String((await a.ask("g_get", {"g": g2["id"]}))["g"]["code"]))})) == "code_wait", str(r))
	# 3. by invitation only
	r = await a.ask("g_create", {"name": "Только свои", "max": 4, "access": "invite"})
	var g3 := String(r["g"]["id"])
	r = await c.ask("g_list", {})
	_check("invite_group_hidden", (r["list"] as Array).all(func(q: Dictionary) -> bool: return String(q["id"]) != g3), "")
	_check("invite_needed", _err(await c.enter(g3)) == "need_invite" and _err(await c.ask("g_get", {"g": g3})) == "no_group", "")
	_check("only_owner_invites", _err(await b.ask("g_invite", {"g": g3, "id": c.me["id"]})) == "rights", "")
	r = await a.ask("g_invite", {"g": g3, "id": c.me["id"], "mins": 60})
	await _till(func() -> bool: return not _got(ec, "invite").is_empty(), 3.0)
	var inv := _got(ec, "invite")
	_check("invite_arrives", String(inv["gname"]) == "Только свои" and String(inv["who"]["name"]) == "Anna" and int(inv["card"]["max"]) == 4 and inv["card"]["ver"].has("game"), "")
	_check("invite_twice", _err(await a.ask("g_invite", {"g": g3, "id": c.me["id"]})) == "invited", "")
	_check("invite_accept", _err(await c.enter(g3)) == "", "")
	r = await c.ask("g_invites")
	_check("invite_history", String(r["in"][0]["state"]) == "yes", str(r).substr(0, 100))
	await a.ask("g_invite", {"g": g3, "id": d.me["id"], "mins": 60})
	await d.ask("g_reply", {"g": g3, "yes": false})
	_check("invite_declined", _err(await d.enter(g3)) == "need_invite", "")
	await a.ask("g_invite", {"g": g3, "id": d.me["id"], "mins": 60})
	await a.ask("g_uninvite", {"g": g3, "id": d.me["id"]})
	_check("invite_taken_back", _err(await d.enter(g3)) == "need_invite", "")
	# blocked player cannot invite
	await d.ask("block", {"id": a.me["id"]})
	_check("blocked_cannot_invite", _err(await a.ask("g_invite", {"g": g3, "id": d.me["id"]})) == "blocked", "")
	await d.ask("set", {"priv": {"invites": "none"}})
	_check("no_invites_setting", _err(await c.ask("g_invite", {"g": gid, "id": d.me["id"]})) == "rights" and _err(await b.ask("g_invite", {"g": gid, "id": d.me["id"]})) == "no_invites", "")
	# 4. another version: refused, told why, no way around it
	var o := await _client("Old")
	await o.register("OldTimer", PW, PW, true)
	await o.ask("hello", {"ver": {"game": "2.9", "net": NetProto.SESSION, "data": NetProto.data(), "mods": ""}})
	r = await o.enter(gid)
	_check("version_refused", _err(r) == "version" and String(r["d"]["mine"]) == "2.9" and String(r["d"]["theirs"]) == NetProto.version() and String(r["d"]["why"]) == "game", str(r))
	_check("version_text", NetProto.text("version") == "Невозможно подключиться к группе. У вас разные версии SanMirado. Для совместной игры установите одинаковую версию", "")
	r = await o.ask("g_enter", {"g": gid, "ver": NetProto.mine(), "version": NetProto.version()})
	_check("version_not_by_claim", _err(r) == "version", "")
	for q2: Array in [["net", {"game": NetProto.version(), "net": 99, "data": NetProto.data(), "mods": ""}], ["data", {"game": NetProto.version(), "net": NetProto.SESSION, "data": "other", "mods": ""}], ["mods", {"game": NetProto.version(), "net": NetProto.SESSION, "data": NetProto.data(), "mods": "supercars"}]]:
		await o.ask("hello", {"ver": q2[1]})
		_check("version_" + q2[0], String((await o.enter(gid)).get("d", {}).get("why", "")) == q2[0], "")
	_check("old_version_keeps_friends", _err(await o.ask("friends")) == "" and _err(await o.ask("add", {"who": "Boris"})) == "", "")
	# the owner comes with a new version: the group moves on, the others are told
	await b.ask("g_exit")
	await a.ask("g_exit")
	await a.ask("hello", {"ver": {"game": "9.9", "net": NetProto.SESSION, "data": NetProto.data(), "mods": ""}})
	r = await a.enter(gid)
	_check("owner_moves_group", _err(r) == "" and String(r["g"]["ver"]["game"]) == "9.9" and _err(await b.enter(gid)) == "version", _err(r))
	await a.ask("g_exit")
	await a.ask("hello", {"ver": NetProto.mine()})
	await a.enter(gid)
	# kick, ban, handing over
	await b.enter(gid)
	eb.clear()
	r = await a.ask("g_kick", {"g": gid, "id": b.me["id"]})
	await _till(func() -> bool: return not _got(eb, "out").is_empty(), 3.0)
	_check("kick", String(_got(eb, "out").get("why", "")) == "kicked" and (r["g"]["people"] as Array).size() == 1, "")
	_check("kicked_may_return", _err(await b.enter(gid)) == "", "")
	await a.ask("g_ban", {"g": gid, "id": b.me["id"], "on": true})
	_check("ban", _err(await b.enter(gid)) == "banned", "")
	await a.ask("g_ban", {"g": gid, "id": b.me["id"], "on": false})
	_check("unban", _err(await b.enter(gid)) == "", "")
	_check("owner_cannot_leave", _err(await a.ask("g_leave", {"g": gid})) == "owner_leave", "")
	r = await a.ask("g_owner", {"g": gid, "id": b.me["id"]})
	_check("hand_over", String(r["g"]["role"]) == "admin" and String(r["g"]["owner"]) == String(b.me["id"]) and _err(await a.ask("g_close", {"g": gid})) == "rights", "")
	await b.ask("g_fav", {"g": gid, "on": true})
	r = await b.ask("g_list", {"fav": true})
	_check("favourite", int(r["n"]) == 1 and bool(r["list"][0]["fav"]), "")
	r = await b.ask("recent")
	_check("recent_players", (r["list"] as Array).any(func(p: Dictionary) -> bool: return String(p["name"]) == "Anna"), "")
	# saves of the world
	await b.ask("w_fund", {"sum": 50000})
	await b.ask("g_save", {"g": gid, "name": "перед стройкой"})
	await b.ask("w_fund", {"sum": 7000})
	r = await b.ask("g_worlds", {"g": gid})
	_check("world_saves", (r["list"] as Array).any(func(q3: Dictionary) -> bool: return int(q3["fund"]) == 50000), str(r).substr(0, 200))
	var f := ""
	for q4: Dictionary in r["list"]:
		if int(q4["fund"]) == 50000:
			f = q4["f"]
	eb.clear()
	await b.ask("g_restore", {"g": gid, "what": f})
	await _till(func() -> bool: return not _got(eb, "world").is_empty(), 3.0)
	_check("world_restored", int(_got(eb, "world").get("fund", 0)) == 50000, str(_got(eb, "world")).substr(0, 80))
	await b.ask("g_restore", {"g": gid, "what": "../../accounts/x"})
	_check("no_path_tricks", _err(await b.ask("g_restore", {"g": gid, "what": "../../meta.json"})) == "bad", "")
	await b.ask("g_close", {"g": gid})
	_check("closed", _err(await a.ask("g_get", {"g": gid})) == "no_group" and _err(await a.enter(gid)) == "no_group", "")

# ================================================================== the data outlives everything
func _net_keep() -> void:
	var pid := await _serve()
	var l := await _pair(["Ivan", "Julia"])
	var a: Node = l[0]
	var b: Node = l[1]
	await _befriend(a, b)
	var r: Dictionary = await a.ask("g_create", {"name": "Вечная группа", "access": "code", "max": 8})
	var gid := String(r["g"]["id"])
	await a.ask("g_fav", {"g": gid})
	await a.ask("set", {"about": "Не теряйся", "avatar": {"n": 5, "a": "ff0000", "b": "0000ff"}})
	await a.enter(gid)
	await a.ask("w_fund", {"sum": 120000})
	var blob := NetProgress.pack(JSON.stringify({"money": 4321, "x": "я".repeat(3000)}))
	await a.ask("p_put", {"g": gid, "data": Marshalls.raw_to_base64(blob)})
	# the server disappears in the middle of everything (killed, not stopped)
	await _wait(6.0)
	OS.kill(pid)
	pids.erase(pid)
	await _till(func() -> bool: return a.state != a.ONLINE, 10.0)
	_check("loss_noticed", a.state != a.ONLINE and String(a.me["name"]) == "Ivan" and (a.friends["friends"] as Array).size() == 1, "")
	var late := []
	var ask := func() -> void: late.append(await a.ask("friends", {}, 40.0))
	ask.call()
	await _wait(0.5)
	pid = await _serve()
	await _till(func() -> bool: return a.state == a.ONLINE and a.logged_in() and not late.is_empty(), 45.0)
	_check("back_by_itself", a.logged_in() and not late.is_empty() and _err(late[0]) == "", str(late).substr(0, 80))
	await _till(func() -> bool: return b.logged_in(), 30.0)
	r = await a.ask("friends")
	_check("friends_kept", (r["friends"] as Array).size() == 1 and String(r["friends"][0]["name"]) == "Julia", "")
	r = await a.ask("g_mine")
	_check("groups_kept", String(r["list"][0]["name"]) == "Вечная группа" and bool(r["list"][0]["fav"]), "")
	r = await a.ask("p_get", {"g": gid})
	_check("progress_kept", NetProgress.unpack(Marshalls.base64_to_raw(r["data"])).contains("4321"), "")
	r = await a.enter(gid)
	_check("world_kept", int(r["world"]["fund"]) == 120000, str(r.get("world", r)).substr(0, 80))
	# clean stop; one damaged file, one empty file; the records of the first server version
	_check("stops_clean", await _down(pid), "")
	var ida := String(a.me["id"])
	var idb := String(b.me["id"])
	var pa := dir + "/accounts/%s.json" % ida
	var f := FileAccess.open(pa, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var rec := NetStore.parse(FileAccess.get_file_as_string(dir + "/accounts/%s.json" % idb))
	rec["v"] = 1
	rec["friends"] = {ida: true}
	for k: String in ["recent", "ach", "sess", "invited"]:
		rec.erase(k)
	rec["priv"].erase("dm")
	var st := NetStore.new()
	st._write(dir + "/accounts/%s.json" % idb, rec)
	var meta := NetStore._read(dir + "/meta.json")
	meta["schema"] = 1
	st._write(dir + "/meta.json", meta)
	pid = await _serve()
	await _till(func() -> bool: return a.logged_in() and b.logged_in(), 45.0)
	_check("damaged_account_restored", String(a.me.get("about", "")) == "Не теряйся", str(a.me).substr(0, 60))
	r = await b.ask("friends")
	print("  b: ", str(r).substr(0, 200), " ", b.state, b.why)
	_check("old_database_upgraded", (r["friends"] as Array).size() == 1 and _err(await b.ask("recent")) == "" and String(b.me["priv"]["dm"]) == "friends", str(r).substr(0, 90))
	_check("backup_before_upgrade", DirAccess.get_files_at(dir + "/backups").size() >= 1 and str(DirAccess.get_files_at(dir + "/backups")).contains("before_v"), str(DirAccess.get_files_at(dir + "/backups")))
	_check("profile_after_upgrade", String(a.me["avatar"]["a"]) == "ff0000" and int((await a.ask("profile", {}))["p"]["created"]) > 0, "")
	# no server at all: the menu says so, nothing is written over
	await _down(pid)
	await _till(func() -> bool: return a.state != a.ONLINE, 10.0)
	var e := _err(await a.ask("friends", {}, 1.0))
	_check("offline_error", e == "net" and String(a.me["name"]) == "Ivan", e)
	a.save_cfg()
	var c := await _client("Ivan", false)
	_check("no_data_lost_offline", NetStore.parse(FileAccess.get_file_as_string(pa)).get("about", "") == "Не теряйся", "")
	c.stop()

# ================================================================== two complete games in one world
func _cmd(what: String, a := []) -> Variant:
	DirAccess.remove_absolute(dir + "/b_out.json")
	var f := FileAccess.open(dir + "/b_in.tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify([what, a]))
	f.close()
	DirAccess.rename_absolute(dir + "/b_in.tmp", dir + "/b_in.json")
	if not await _till(func() -> bool: return FileAccess.file_exists(dir + "/b_out.json"), 60.0):
		print("  (b did not answer: ", what, ")")
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(dir + "/b_out.json"))

## the second game: does what the first one tells it
func _bot() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--botdir="):
			dir = a.substr(9)
	var idle := Time.get_ticks_msec()
	while true:
		await get_tree().process_frame
		if not FileAccess.file_exists(dir + "/b_in.json"):
			if Time.get_ticks_msec() - idle > 60000:      # (whoever gave the orders is gone)
				get_tree().quit()
			continue
		var q: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/b_in.json"))
		DirAccess.remove_absolute(dir + "/b_in.json")
		var r: Variant = await _do(String(q[0]), q[1])
		idle = Time.get_ticks_msec()
		var f := FileAccess.open(dir + "/b_out.tmp", FileAccess.WRITE)
		f.store_string(JSON.stringify(r))
		f.close()
		DirAccess.rename_absolute(dir + "/b_out.tmp", dir + "/b_out.json")
		if q[0] == "quit":
			await main.quit_game()

func _do(c: String, a: Array) -> Variant:
	w = main.world
	pl = w.player if w != null else null
	var n: NetWorld = Net.world
	match c:
		"login":
			Net.use_server(a[0])
			await _till(func() -> bool: return Net.state == Net.ONLINE, 20.0)
			var r := await Net.register(a[1], PW, PW, true)
			return r if r.has("err") else {"id": Net.me["id"]}
		"enter":
			NetProgress.open(a[0])
			Game.reset_new_game({"body": "f", "skin": "e8b896", "hair": "long", "hair_color": "3d2412"}, {"shirt_color": "2255dd", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
			Game.money = 200000
			NetProgress.close()
			var r2 := await Net.enter(a[0])
			if r2.has("err"):
				return r2
			NetProgress.open(a[0])
			main._net_start(r2)
			await _till(func() -> bool: return Net.world != null and Net.world.ready_done, 120.0)
			return {"ok": Net.world != null}
		"tp":
			w.teleport(Vector3(a[0], a[1], a[2]), float(a[3]))
			await _wait(0.5)
			return {}
		"where":
			var o := {}
			for p: NetPuppet in n.puppets.values():
				if not p.st.is_empty():
					o[p.pname] = {"p": [p.global_position.x, p.global_position.y, p.global_position.z], "anim": p.body.current, "car": p.car, "seat": p.seat, "vis": p.visible, "lost": p.lost, "shirt": p.body.look.get("shirt", Color.BLACK).to_html(false)}
			return {"me": [pl.global_position.x, pl.global_position.y, pl.global_position.z], "o": o, "hp": Game.health, "my_car": n.my_car, "cars": n.cars.keys(), "objs": n.objs.size(), "nodes": n.build.nodes.size(), "fund": n.fund, "h": Game.time_hours, "sky": w.sky.weather,
				"chat": n.hud.texts(), "money": Game.money, "ride": n.ride != null, "ping": Net.ping, "paused": get_tree().paused}
		"walk":
			pl.yaw = float(a[0])
			Input.action_press("move_forward")
			await _wait(float(a[1]))
			Input.action_release("move_forward")
			return {}
		"near_car":      # into the shared vehicle next to me, by the same key the player has
			var v := pl.nearest_vehicle()
			if v == null:
				return {"err": "none"}
			pl.try_enter_vehicle()
			await _till(func() -> bool: return n.ride != null or n.my_car != "", 5.0)
			return {"ride": n.ride != null, "my": n.my_car, "seat": n.ride.seat if n.ride != null else 0}
		"out":
			if n.ride != null:
				n.leave_seat()
			elif pl.vehicle != null:
				pl.exit_vehicle(true)
			await _wait(0.8)
			return {}
		"drive":
			Input.action_press("move_forward")
			await _wait(float(a[0]))
			Input.action_release("move_forward")
			return {}
		"ask":
			return await Net.ask(a[0], a[1])
		"chat":
			return await Net.ask("w_chat", {"text": a[0]})
		"car":
			var vv := n.car_node(String(a[0]))
			if vv == null:
				return {}
			var dr: NetPuppet = n.puppets.values()[0]
			var sz: Vector3 = vv.data["size"]
			return {"m": vv.model_id, "kind": vv.kind, "p": [vv.global_position.x, vv.global_position.y, vv.global_position.z], "net": vv.net_driven, "seat": dr.seat, "size": [sz.x, sz.y, sz.z], "c1": vv.color1.to_html(false)}
		"cut":           # the cable is pulled
			Net._ws = null
			Net._failed("net")
			Net._wait = float(a[0])
			return {}
		"menu":
			await main.return_to_menu()
			return {"mp": Game.mp_dir, "money": Game.money, "in": Net.in_session()}
		"again":
			await main.net_enter(a[0])
			await _till(func() -> bool: return Net.world != null and Net.world.ready_done, 120.0)
			return {"money": Game.money, "ok": Net.world != null}
	return {}

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _net_play() -> void:
	var srv := await _serve()
	# a save of the single game that must stay as it is
	Game.reset_new_game({"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = false
	Game.money = 77777
	Game.save_game(1)
	var single := FileAccess.get_md5(Settings.saves_dir + "/save_1.json")
	var single0 := FileAccess.get_md5(Settings.saves_dir + "/save_0.json")
	var home := OS.get_environment("XDG_DATA_HOME")
	OS.set_environment("XDG_DATA_HOME", dir + "/home_b")
	var bpid := _exe(["--", "--autotest=net_b", "--botdir=" + dir])
	OS.set_environment("XDG_DATA_HOME", home)
	Net._file = dir + "/net_a.dat"
	Net.use_server(addr)
	await _till(func() -> bool: return Net.state == Net.ONLINE, 15.0)
	await Net.register("Host_A", PW, PW, true)
	var r: Variant = await _cmd("login", [addr, "Guest_B"])
	_check("two_programs", r != null and r.has("id") and Net.logged_in(), str(r))
	var idb := String(r["id"])
	await _befriend_b(idb)
	r = await Net.ask("g_create", {"name": "Общий город", "max": 4, "opts": {"pvp": false}})
	var gid := String(r["g"]["id"])
	r = await Net.enter(gid)
	NetProgress.open(gid)
	Game.money = 300000
	var started := {"ok": false}
	(func() -> void:
		await main._net_start(r)
		started["ok"] = true).call()
	var rb: Variant = await _cmd("enter", [gid])
	await _till(func() -> bool: return Net.world != null and Net.world.ready_done and started["ok"], 120.0)
	_check("both_in_world", rb != null and rb.get("ok", false) and Net.world != null, str(rb))
	w = main.world
	pl = w.player
	var n: NetWorld = Net.world
	await _till(func() -> bool: return n.puppets.size() == 1, 10.0)
	_check("see_each_other", n.puppets.size() == 1, "")
	var p: NetPuppet = n.puppets.get(idb)
	var at := w.gen.nearest_road_point(pl.global_position)[2] as Vector3
	w.teleport(at + Vector3(3, 0.5, 0), 0.0)
	await _cmd("tp", [at.x - 3.0, at.y + 0.5, at.z, 0.0])
	await _wait(1.0)
	var wb: Dictionary = await _cmd("where")
	_check("positions", p.global_position.distance_to(_v(wb["me"])) < 0.6 and p.visible, "%s / %s" % [p.global_position, wb["me"]])
	_check("clothes", p.body.look["shirt"].to_html(false) == "2255dd" and String(wb["o"]["Host_A"]["shirt"]) == "b3261e", str(wb["o"]))
	# he walks: he glides, does not jump, and his legs move
	var seen := {"max": 0.0, "last": p.global_position, "walk": false, "n": 0, "path": 0.0}
	var watch := func(d: Dictionary) -> void:
		for i in 1000:
			await get_tree().physics_frame
			if d.has("stop"):
				return
			var s := p.global_position.distance_to(d["last"])
			d["max"] = maxf(d["max"], s)
			d["path"] += s
			d["last"] = p.global_position
			d["walk"] = d["walk"] or p.body.current in ["walk", "run", "sprint"]
	watch.call(seen)
	await _cmd("walk", [0.0, 2.5])
	seen["stop"] = true
	_check("walking_smooth", seen["walk"] and seen["path"] > 4.0 and seen["max"] < 0.45, str(seen))
	await _wait(0.5)
	wb = await _cmd("where")
	_check("where_he_stopped", p.global_position.distance_to(_v(wb["me"])) < 0.3, "")
	_check("clock_and_weather_same", absf(float(wb["h"]) - Game.time_hours) < 0.05 and String(wb["sky"]) == w.sky.weather, "%s %s / %s %s" % [wb["h"], wb["sky"], Game.time_hours, w.sky.weather])
	_check("on_the_map", n.markers().any(func(m: Array) -> bool: return m[3] == "Guest_B"), "")
	# chat
	await Net.ask("w_chat", {"text": "Садись ко мне"})
	await _cmd("chat", ["Иду!"])
	await _wait(0.4)
	wb = await _cmd("where")
	_check("chat", str(wb["chat"]).contains("Host_A: Садись ко мне") and str(n.hud.texts()).contains("Guest_B: Иду!"), str(wb["chat"]))
	# a car: I take one, he sees it, sits down next to me, we drive
	var e := w.gen.nearest_road_point(at)
	var ed: Dictionary = w.gen.edges[e[0]]
	var dirv := (w.gen.nodes[ed["b"]] - w.gen.nodes[ed["a"]]).normalized()
	var yaw := atan2(-dirv.x, -dirv.z)
	var v := w.spawner.spawn("mirado", at + Vector3(0, 0.6, 0), yaw, Vehicle.Mode.PARKED, Color(1, 0, 0), Color(1, 1, 1))
	v.set_meta("free", true)
	w.traffic.set_process(false) if w.traffic.has_method("set_process") else null
	w.teleport(at + Basis(Vector3.UP, yaw) * Vector3(-2.2, 0.4, 0), yaw)
	await _wait(0.6)
	pl.enter_vehicle(v)
	await _till(func() -> bool: return n.my_car != "", 5.0)
	_check("car_shared", n.my_car != "", "")
	var side := at + Basis(Vector3.UP, yaw) * Vector3(2.4, 0.4, 0)
	await _cmd("tp", [side.x, side.y, side.z, yaw])
	await _wait(1.0)
	wb = await _cmd("where")
	_check("car_seen", n.my_car in wb["cars"] and String(wb["o"]["Host_A"]["car"]) == n.my_car and int(wb["o"]["Host_A"]["seat"]) == 0, str(wb["o"]))
	var rs: Variant = await _cmd("near_car")
	_check("passenger", rs != null and rs.get("ride", false) and int(rs["seat"]) == 1, str(rs))
	await _wait(0.5)
	var v0 := v.global_position
	for i2 in 240:
		Input.action_press("move_forward", 0.7)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var gone := v.global_position.distance_to(v0)
	await _wait(0.6)
	wb = await _cmd("where")
	var off := _v(wb["o"]["Host_A"]["p"]).distance_to(v.global_position) if wb["o"].has("Host_A") else 99.0
	_check("ride_together", gone > 12.0 and _v(wb["me"]).distance_to(v.global_position) < 6.0 and p.seat == 1, "drove %.0f m, he is %.1f m from the car, sees me %.1f" % [gone, _v(wb["me"]).distance_to(v.global_position), off])
	# the wheel changes hands
	while v.linear_velocity.length() > 0.5:
		Input.action_press("jump")
		await get_tree().physics_frame
	Input.action_release("jump")
	await _cmd("out")
	wb = await _cmd("where")
	_check("got_out", not wb["ride"] and p.seat == -1, str(wb["ride"]))
	var car := n.my_car
	pl.exit_vehicle(true)
	await _wait(1.0)
	_check("car_stays", n.my_car == "" and n.car_node(car) == v and String(n.cars[car]["drv"]) == "", "")
	var d := v.global_transform * Vector3(-1.9, 0.3, 0)
	await _cmd("tp", [d.x, d.y, d.z, 0.0])
	rs = await _cmd("near_car")
	_check("he_drives_my_car", rs != null and String(rs["my"]) == car, str(rs))
	var c0 := v.global_position
	await _cmd("drive", [3.0])
	await _wait(0.4)
	wb = await _cmd("where")
	_check("car_moves_here", v.global_position.distance_to(c0) > 8.0 and v.global_position.distance_to(_v(wb["me"])) < 6.0 and v.net_driven, "%.1f m, %.1f apart" % [v.global_position.distance_to(c0), v.global_position.distance_to(_v(wb["me"]))])
	_check("wheel_taken", String((await Net.ask("w_drive", {"id": car})).get("err", "")) in ["taken", "far"], "")
	# the connection of B breaks: his place is kept, he comes back, once
	await _cmd("cut", [2.0])
	await _till(func() -> bool: return p.lost, 5.0)
	_check("loss_shown", p.lost, "")
	await _till(func() -> bool: return not p.lost, 15.0)
	await _wait(1.0)
	r = await Net.ask("w_list")
	wb = await _cmd("where")
	_check("reconnected_once", (r["players"] as Array).size() == 2 and n.puppets.size() == 1 and String(wb["my_car"]) == car, "%d players, car %s" % [(r["players"] as Array).size(), wb["my_car"]])
	await _cmd("out")
	# building with the purse of the group
	await Net.ask("w_fund", {"sum": 200000})
	n.build.start("ramp")
	await _wait(0.3)
	r = await n.build.put_here()
	_check("built", not r.has("err"), str(r))
	r = await Net.ask("w_place", {"k": "cafe", "x": pl.global_position.x + 14.0, "y": pl.global_position.y, "z": pl.global_position.z, "r": 0.0})
	_check("shop", not r.has("err"), str(r))
	r = await Net.ask("w_upgrade", {"id": r.get("id", "")})
	n.build.stop()
	await _wait(0.8)
	wb = await _cmd("where")
	_check("he_sees_buildings", int(wb["objs"]) == 2 and int(wb["fund"]) == n.fund and n.fund < 200000, "%s, fund %d" % [wb["objs"], n.fund])
	_check("member_no_business", String((await _cmd("ask", ["w_place", {"k": "cafe", "x": pl.global_position.x - 14.0, "y": pl.global_position.y, "z": pl.global_position.z}])).get("err", "")) == "rights", "")
	# fists are ignored where the group does not want fights, and work where it does
	await _cmd("tp", [pl.global_position.x + 1.0, pl.global_position.y + 0.3, pl.global_position.z, 0.0])
	await _wait(0.6)
	var hp0 := float((await _cmd("where"))["hp"])
	p.net_hit(30.0, "pistol")
	await _wait(0.8)
	wb = await _cmd("where")
	_check("no_fights", float(wb["hp"]) >= hp0, str(wb["hp"]))
	await Net.ask("g_edit", {"g": gid, "opts": {"pvp": true}})
	await _wait(0.4)
	p.net_hit(30.0, "pistol")
	await _wait(0.8)
	wb = await _cmd("where")
	_check("fight", float(wb["hp"]) < hp0 - 20.0, str(wb["hp"]))
	# a shared world does not stand still when one opens the map
	w.hud.open_map()
	await _wait(0.2)
	_check("no_pause", not get_tree().paused, "")
	w.hud._close_overlay()
	# the first task of the group; a race
	_check("tasks", n.tasks.size() == 3, str(n.tasks))
	w.hud.set_waypoint(pl.global_position + Vector3(400, 0, 0), "x")
	r = await n.start_race()
	await _wait(0.5)
	_check("race_called", not n.race.is_empty() and (n.race["in"] as Array).size() == 2, str(r) + str(n.race))
	await Net.ask("w_race", {"stop": true})
	# measured: what this costs
	Net.down = 0
	Net.up = 0
	var cpu0 := _cpu(srv)
	var t0 := Time.get_ticks_msec()
	await _cmd("walk", [1.0, 5.0])
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	print("  [measure] 2 players: down %.1f KB/s, up %.1f KB/s, ping %d ms, server %.1f%% of a core, %d MB" % [Net.down / 1024.0 / dt, Net.up / 1024.0 / dt, Net.ping, (_cpu(srv) - cpu0) / dt, _mb(srv)])
	_check("traffic", Net.down / dt < 12000.0 and Net.up / dt < 12000.0, "")
	# he goes to the menu and comes back with his own progress; the single game's saves are untouched
	wb = await _cmd("where")
	var bm: Dictionary = await _cmd("menu")
	await _till(func() -> bool: return n.puppets.is_empty(), 8.0)
	_check("left_world", n.puppets.is_empty() and String(bm["mp"]) == "" and not bm["in"], str(bm))
	bm = await _cmd("again", [gid])
	_check("progress_returns", bm.get("ok", false) and int(bm["money"]) == int(wb["money"]), "%s / %s" % [bm, wb["money"]])
	_check("single_save_untouched", FileAccess.get_md5(Settings.saves_dir + "/save_1.json") == single and FileAccess.get_md5(Settings.saves_dir + "/save_0.json") == single0, "%s %s" % [Settings.saves_dir, DirAccess.get_files_at(Settings.saves_dir)])
	# the owner closes the game; the world goes on without them and is there when they return
	var fund := n.fund
	var money := Game.money
	await main.return_to_menu()
	_check("menu", not Net.in_session() and Game.mp_dir == "" and is_instance_valid(main.menu), "")
	wb = await _cmd("where")
	_check("others_play_on", wb["o"].is_empty() and int(wb["fund"]) >= fund, "")
	await main.net_enter(gid)
	await _till(func() -> bool: return Net.world != null and Net.world.ready_done, 120.0)
	n = Net.world
	_check("owner_returns", n != null and n.fund >= fund and n.objs.size() == 2 and Game.money == money and String(Net.group["role"]) == "owner", "fund %d, %d built, $%d" % [n.fund, n.objs.size(), Game.money])
	await _till(func() -> bool: return n.puppets.size() == 1 and not (n.puppets[idb] as NetPuppet).st.is_empty(), 10.0)
	_check("friend_still_there", n.puppets.size() == 1, "")
	# B is thrown out
	await Net.ask("g_kick", {"g": gid, "id": idb})
	await _till(func() -> bool: return n.puppets.is_empty(), 5.0)
	_check("kicked_out", n.puppets.is_empty(), "")
	await _cmd("quit")
	_check("b_quits", await _till(func() -> bool: return not OS.is_process_running(bpid), 15.0), "")
	await main.return_to_menu()

func _befriend_b(idb: String) -> void:
	await Net.ask("add", {"who": idb})
	await _cmd("ask", ["answer", {"id": Net.me["id"], "yes": true}])
	await Net.refresh_friends()

## processor time in hundredths of a second, memory in MB (Linux)
func _cpu(pid: int) -> float:
	var pf := FileAccess.open("/proc/%d/stat" % pid, FileAccess.READ)
	var s := pf.get_line().split(") ") if pf != null else PackedStringArray()
	return float(s[1].split(" ")[11]) + float(s[1].split(" ")[12]) if s.size() > 1 else 0.0

func _mb(pid: int) -> int:
	var pf := FileAccess.open("/proc/%d/status" % pid, FileAccess.READ)
	for i in 60:
		var l := pf.get_line() if pf != null else ""
		if l.begins_with("VmRSS"):
			return int(l.replace("VmRSS:", "").strip_edges()) / 1024
	return 0

# ================================================================== a full house
func _net_load() -> void:
	var srv := await _serve({"groups": 50})
	for count: int in [8, 32]:
		var l := []
		for i in count:
			var c := await _client("p%d_%d" % [count, i])
			await c.register("Player_%d_%d" % [count, i], PW, PW, true)
			l.append(c)
		var r: Dictionary = await l[0].ask("g_create", {"name": "Толпа %d" % count, "max": count})
		var bad := 0
		for c2: Node in l:
			var e: Dictionary = await c2.enter(String(r["g"]["id"]))
			bad += 1 if e.has("err") else 0
			await c2.ask("w_ready", {"look": {}})
			c2.down = 0
			c2.up = 0
		var cpu0 := _cpu(srv)
		var t0 := Time.get_ticks_msec()
		var next := 0.0
		while Time.get_ticks_msec() - t0 < 8000:
			var t := (Time.get_ticks_msec() - t0) / 1000.0
			if t >= next:
				next += 1.0 / NetProto.HZ
				for i3 in l.size():
					var b := StreamPeerBuffer.new()
					b.put_u8(NetProto.P_STATE)
					b.put_u32(int(t * 1000.0))
					var an := t * 0.5 + i3
					NetProto.pack(b, {"flags": 0, "pos": Vector3(cos(an) * 40.0 + 100.0, 5.0, sin(an) * 40.0), "yaw": an, "anim": 2, "aspd": 1.0, "gun": 0, "hp": 100})
					l[i3].send_raw(b.data_array)
			await get_tree().process_frame
		var dt := (Time.get_ticks_msec() - t0) / 1000.0
		_check("load_%d" % count, bad == 0 and l.all(func(q: Node) -> bool: return q.state == q.ONLINE and q.down > 0), "%d refused" % bad)
		print("  [measure] %d players moving: server %.1f%% of a core, %d MB, each player down %.1f KB/s, up %.1f KB/s" % [count, (_cpu(srv) - cpu0) / dt, _mb(srv), l[0].down / 1024.0 / dt, l[0].up / 1024.0 / dt])
		for c3: Node in l:
			c3.stop()
			c3.queue_free()
		await _wait(0.5)

# ================================================================== a game that sends nonsense
func _odd(rng: RandomNumberGenerator, keep: Array, deep := 0) -> Variant:
	match rng.randi() % (12 if deep < 2 else 9):
		0: return null
		1: return rng.randi_range(-5, 5)
		2: return 1e300 * (1.0 if rng.randi() % 2 else -1.0)
		3: return ""
		4: return "x".repeat(rng.randi_range(1, 3000))
		5: return true
		6: return "../../server"
		7, 8: return keep[rng.randi() % keep.size()]
		9:
			return range(rng.randi() % 5).map(func(_i: int) -> Variant: return _odd(rng, keep, deep + 1))
		_:
			var d := {}
			for k: String in ["id", "x", "p", "0"]:
				d[k] = _odd(rng, keep, deep + 1)
			return d

func _net_fuzz() -> void:
	var srv := await _serve({"rate": 100000})
	var p := await _pair(["Bad", "Good"])
	var bad: Node = p[0]
	var good: Node = p[1]
	await _befriend(bad, good)
	var r: Dictionary = await bad.ask("g_create", {"name": "Фарш", "max": 8})
	var gid := String(r["g"]["id"])
	r = await bad.enter(gid)
	await bad.ask("w_ready", {})
	var ns := NetServer.new()
	ns._commands()
	var cmds: Array = ns._cmd.keys()
	ns.free()
	_check("list_of_commands", cmds.size() > 60, str(cmds.size()))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7
	var keep := [gid, String(bad.me["id"]), String(good.me["id"]), "cone", "cafe", "all", "friends"]
	var ks: Array = NetServer.YES_NO + NetServer.NUMBERS + ["about", "access", "avatar", "by", "c1", "c2", "code", "data", "desc", "dev", "g", "gone", "gun", "id", "k", "likes", "look", "m", "mode",
		"name", "old", "opts", "own", "owner", "p", "priv", "pw", "pw2", "q", "region", "role", "sort", "status", "text", "token", "up", "ver", "what", "who", "why"]
	var sent := 0
	for turn in 14:
		for c: String in cmds:
			if c in ["logout", "s_drop", "bye"] or c.contains("close") or c.contains("leave") and turn < 13:
				continue
			var a := {}
			for k: String in ks:
				if rng.randi() % 3 > 0:
					a[k] = _odd(rng, keep)
			bad._put([JSON.stringify({"i": 100000 + sent, "c": c, "a": a}), false, null, c])
			sent += 1
			if sent % 12 == 0:
				await get_tree().process_frame
	for i in 400:          # and packets that are no packets
		var b := PackedByteArray()
		for j in rng.randi() % 90:
			b.append(rng.randi() % 256)
		bad.send_raw(b)
		if i % 10 == 0:
			await get_tree().process_frame
	await _wait(3.0)
	r = await good.ask("ping")
	_check("server_lives", OS.is_process_running(srv) and not r.has("err"), str(r))
	var log := FileAccess.get_file_as_string(dir + "/server.log")
	var es := {}
	var ls := log.split("\n")
	for i2 in ls.size():
		if ls[i2].contains("SCRIPT ERROR") and i2 + 1 < ls.size():
			es[ls[i2 + 1].strip_edges() + " " + ls[i2].substr(0, 130)] = 1
	for e: String in es:
		print("LINE ", e)
	_check("no_errors_inside", es.is_empty(), "%d places, %d requests" % [es.size(), sent])
	r = await good.ask("g_list", {})
	_check("others_not_disturbed", not r.has("err"), str(r).substr(0, 80))
	good.stop()
	await _down(srv)
	srv = await _serve()
	var g2 := await _client("Good", true)
	_check("base_is_whole", g2.logged_in() and int(JSON.parse_string(FileAccess.get_file_as_string(dir + "/status.json"))["broken"]) == 0, "")

# ================================================================== places for the tasks
func _net_bake() -> void:
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	var out := []
	for x in range(-6500, 6500, 170):
		for z in range(-6500, 6500, 170):
			var p := Vector3(x, 0, z)
			var q := w.gen.nearest_road_point(p)
			if int(q[0]) < 0 or Vector2(q[2].x - x, q[2].z - z).length() > 85.0:
				continue
			var at: Vector3 = q[2]
			if absf(w.gen.height_at(at.x, at.z) - at.y) > 1.2 or out.any(func(o: Array) -> bool: return Vector2(o[0] - at.x, o[2] - at.z).length() < 140.0):
				continue
			if w.gen.route(Vector3(-1500, 5, 300), at).size() < 2:
				continue
			out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)])
	var f := FileAccess.open("res://data/net_points.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	_check("baked", out.size() > 60, "%d points" % out.size())

# ================================================================== „my server" of the menu
func _net_host() -> void:
	Net._file = OS.get_user_data_dir() + "/net_host.dat"
	Net.cfg["host"] = {}
	NetServer.default_dir()
	var e: String = await Net.host(false, false)
	_check("one_button", e == "" and not NetHost.status().is_empty(), e)
	await _till(func() -> bool: return Net.state == Net.ONLINE and not Net.server.is_empty(), 15.0)
	_check("connected_to_it", Net.state == Net.ONLINE, Net.why)
	var r: Dictionary = await Net.register("Хозяин", PW, PW, true)
	_check("strong_hash_works", r.has("me"), str(r).substr(0, 60))
	var pid := int(NetHost.status()["pid"])
	pids.append(pid)
	_check("second_start_no_second_server", await Net.host(false, false) == "" and int(NetHost.status()["pid"]) == pid, "")
	Net.goodbye()
	_check("goes_out_with_the_game", await _till(func() -> bool: return NetHost.status().is_empty(), 15.0), "")
	Net.stop()
	# the next start of the game: the account is still there
	e = await Net.host(false, true)
	await _till(func() -> bool: return Net.logged_in(), 15.0)
	_check("account_after_restart", Net.logged_in() and String(Net.me["name"]) == "Хозяин", e)
	Net.goodbye()
	await _wait(5.0)
	_check("keeps_running_if_asked", not NetHost.status().is_empty(), "")
	Net.host_stop()
	_check("stop_button", await _till(func() -> bool: return NetHost.status().is_empty(), 15.0), "")
	Net.stop()
	# a port somebody else has
	var other := TCPServer.new()
	other.listen(NetProto.PORT)
	e = await Net.host(false, false)
	_check("port_taken_is_said", e.contains(str(NetProto.PORT)), e)
	other.stop()

# ================================================================== every kind of vehicle
func _net_cars() -> void:
	await _serve()
	var home := OS.get_environment("XDG_DATA_HOME")
	OS.set_environment("XDG_DATA_HOME", dir + "/home_b")
	_exe(["--", "--autotest=net_b", "--botdir=" + dir])
	OS.set_environment("XDG_DATA_HOME", home)
	Game.reset_new_game({"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Net._file = dir + "/net_a.dat"
	Net.use_server(addr)
	await _till(func() -> bool: return Net.state == Net.ONLINE, 15.0)
	await Net.register("Host_A", PW, PW, true)
	await _cmd("login", [addr, "Guest_B"])
	var r: Dictionary = await Net.ask("g_create", {"name": "Гараж", "max": 4})
	var gid := String(r["g"]["id"])
	r = await Net.enter(gid)
	NetProgress.open(gid)
	var done := {"ok": false}
	(func() -> void:
		await main._net_start(r)
		done["ok"] = true).call()
	await _cmd("enter", [gid])
	await _till(func() -> bool: return done["ok"] and Net.world != null and Net.world.ready_done, 150.0)
	w = main.world
	pl = w.player
	var n: NetWorld = Net.world
	var at := w.gen.nearest_road_point(pl.global_position)[2] as Vector3
	var d := AutoBrand.new_design("hyper")
	d["id"] = "own_test"
	d["name"] = "Комета"
	d["shape"] = {}
	d = AutoBrand.fix(d)
	_check("half_a_design_is_filled_up", not VehicleCatalog.all().is_empty() and AutoBrand.spec(AutoBrand.fix({"body": "sedan"})).has("kind"), "")
	AutoBrand.register(d)
	var l := []
	for kind: String in ["bike", "heli", "plane", "boat"]:
		for id: String in VehicleCatalog.base_ids():
			if String(VehicleCatalog.all()[id]["kind"]) == kind:
				l.append(id)
				break
	l.append_array(["bus", "firetruck"].filter(func(q: String) -> bool: return VehicleCatalog.all().has(q)))
	l.append("own_test")          # (the last one: it is blown up)
	for m: String in l:
		var p := at + Vector3(0, 1.0, 0)
		w.teleport(p + Vector3(4, 0, 0), 0.0)
		await _cmd("tp", [p.x + 8.0, p.y, p.z, 0.0])
		var v := w.spawner.spawn(m, p, 0.0, Vehicle.Mode.PARKED, Color(0, 0.6, 0.2), Color(1, 1, 1))
		await _wait(0.4)
		pl.enter_vehicle(v)
		await _till(func() -> bool: return n.my_car != "", 5.0)
		await _wait(1.0)
		var s: Dictionary = await _cmd("car", [n.my_car])
		var ok: bool = s.has("m") and (String(s["m"]) == m or m == "own_test" and String(s["m"]).ends_with("own_test")) and _v(s["p"]).distance_to(v.global_position) < 0.8 and bool(s["net"])
		_check("vehicle_" + m, ok and String(s["kind"]) == v.kind and int(s["seat"]) == 0, str(s))
		if m == "own_test":
			_check("own_design_looks_same", s.get("size") != null and _v(s["size"]).distance_to(v.data["size"]) < 0.02 and String(s["c1"]) == v.color1.to_html(false), str(s))
		# blown up: gone for everybody
		pl.exit_vehicle(true)
		await _wait(0.6)
		var id2 := String(v.get_meta("net_id", ""))
		if m == "own_test":
			v.damage(99999.0, "test")
			await _wait(1.2)
			s = await _cmd("car", [id2])
			_check("wreck_gone", not n.cars.has(id2) and not s.has("m") and is_instance_valid(v) and v.health <= 0.0, str(s))
		v.queue_free()
		await _wait(0.3)
	await _cmd("quit")

# ================================================================== pictures
func _net_shots() -> void:
	await _serve()
	Net._file = dir + "/net_a.dat"
	Net.cfg["host"] = {}
	main.show_menu()
	await _wait(1.0)
	await _shot("00_menu")
	var m: NetMenu = main.open_multiplayer()
	await _wait(1.5)
	await _shot("01_server")
	Net.use_server(addr)
	await _till(func() -> bool: return Net.state == Net.ONLINE, 15.0)
	m.open("find")
	await _wait(0.5)
	await _shot("02_login")
	m._p_auth("register")
	await _shot("03_register")
	m._p_auth("reset")
	await _shot("04_reset")
	var r: Dictionary = await Net.register("Максим", PW, PW, true)
	m._p_code(String(r["code"]))
	await _shot("05_code")
	var l := await _pair(["Anna", "Boris", "Clara"])
	await _befriend(Net, l[0])
	await _befriend(l[1], Net) if false else await l[1].ask("add", {"who": "Максим"})
	for i in 5:
		await l[i % 3].ask("g_create", {"name": ["Ночные гонки", "Строители", "Морской клуб", "Только Европа", "Кооператив"][i], "desc": ["Катаемся по набережной каждый вечер", "Большая стройка у порта", "", "Говорим по-польски и по-русски", "Общий бизнес на шестерых"][i],
			"mode": NetProto.MODES[i], "region": NetProto.REGIONS[i], "access": "code" if i == 2 else "open", "max": NetProto.SIZES[i], "avatar": {"n": i + 1, "a": NetMenu.COLORS[i], "b": "20304a"}})
	r = await Net.ask("g_create", {"name": "Город друзей", "desc": "Своя компания", "access": "code", "max": 8, "avatar": {"n": 3, "a": "ffd23f", "b": "5a1f6b"}})
	var gid := String(r["g"]["id"])
	await l[0].enter(gid, String(r["g"]["code"]))
	await l[0].ask("dm", {"id": Net.me["id"], "text": "Я уже в городе, приезжай на набережную!"})
	r = await l[0].ask("g_list", {})
	await l[0].ask("g_invite", {"g": (await l[0].ask("g_mine"))["list"][-1]["id"], "id": Net.me["id"], "mins": 120})
	for p: String in ["find", "new", "mine", "friends", "invites", "recent", "me", "prefs"]:
		m.open(p)
		await _wait(1.0)
		await _shot("1%s" % p)
		if p in ["me", "new", "prefs"]:
			(m.body.get_parent() as ScrollContainer).scroll_vertical = 700
			await _shot("1%s_2" % p)
	m.open("group", gid)
	await _wait(1.0)
	await _shot("20_group")
	m._p_version({"mine": "4.0", "theirs": "3.9", "why": "game"})
	await _shot("21_version")
	m._p_dm(Net.friends["friends"][0])
	await _wait(0.6)
	await _shot("22_dm")
	m.close()
	await l[0].ask("g_exit")
	var home := OS.get_environment("XDG_DATA_HOME")
	OS.set_environment("XDG_DATA_HOME", dir + "/home_b")
	_exe(["--", "--autotest=net_b", "--botdir=" + dir])
	OS.set_environment("XDG_DATA_HOME", home)
	r = await _cmd("login", [addr, "Guest_B"])
	await Net.ask("g_edit", {"g": gid, "access": "open"})
	Game.reset_new_game({"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	r = await Net.enter(gid)
	NetProgress.open(gid)
	Game.money = 3000000
	var done := {"ok": false}
	(func() -> void:
		await main._net_start(r)
		done["ok"] = true).call()
	await _cmd("enter", [gid])
	await _till(func() -> bool: return done["ok"] and Net.world != null and Net.world.ready_done, 200.0)
	w = main.world
	pl = w.player
	var n: NetWorld = Net.world
	var at := w.gen.nearest_road_point(pl.global_position)[2] as Vector3
	w.teleport(at + Vector3(0, 0.5, 0), 0.0)
	await _cmd("tp", [at.x + 0.8, at.y + 0.5, at.z - 4.0, 2.6])
	await Net.ask("w_chat", {"text": "Привет! Садись, поехали"})
	await _cmd("chat", ["Секунду"])
	pl.yaw = 0.0
	await _wait(3.0)
	await _shot("30_friend")
	var v := w.spawner.spawn("mirado", at + Vector3(-3, 0.6, -8), 0.6, Vehicle.Mode.PARKED, Color(1, 0.75, 0), Color(1, 1, 1))
	await _wait(0.5)
	pl.enter_vehicle(v)
	await _till(func() -> bool: return n.my_car != "")
	var s := v.global_transform * Vector3(2.4, 0.4, 0)
	await _cmd("tp", [s.x, s.y, s.z, 0.0])
	await _wait(0.5)
	await _cmd("near_car")
	await _wait(2.0)
	await _shot("31_together")
	pl.exit_vehicle(true)
	await _cmd("out")
	await _wait(1.0)
	n.hud.open_group()
	await _wait(1.0)
	await _shot("32_session")
	w.hud._close_overlay()
	await Net.ask("w_fund", {"sum": 900000})
	var open_at := Vector3.ZERO
	for x in range(-3000, 3000, 60):
		for z in range(-3000, 3000, 60):
			var hs := []
			for q: Vector2 in [Vector2(-30, 0), Vector2(30, 0), Vector2(0, 0), Vector2(0, -40), Vector2(25, -40), Vector2(-25, -40)]:
				hs.append(w.gen.height_at(x + q.x, z + q.y))
			if open_at == Vector3.ZERO and float(hs.min()) > 1.0 and float(hs.max()) - float(hs.min()) < 0.4 and Vector2(w.gen.nearest_road_point(Vector3(x, 0, z))[2].x - x, w.gen.nearest_road_point(Vector3(x, 0, z))[2].z - z).length() > 60.0:
				open_at = Vector3(x, float(hs[2]), z)
	print("open ground ", open_at)
	w.teleport(open_at + Vector3(0, 0.5, 0), 0.0)
	await _wait(2.0)
	var here := pl.global_position
	var k := 0
	for b: String in ["cafe", "garage", "club", "tent", "bigramp", "ramp", "lamp", "bench", "flag", "fire", "crate", "wall", "barrier", "cone", "platform"]:
		if NetProto.BUILD.has(b):
			var o := here + Vector3(-22 + (k % 5) * 11, 0, -14 - (k / 5) * 13)
			r = await Net.ask("w_place", {"k": b, "x": o.x, "y": w.gen.height_at(o.x, o.z), "z": o.z, "r": PI if b in ["cafe", "garage", "club"] else 0.3})
			if r.has("err"):
				print(b, r)
			k += 1
	pl.pitch = -0.25
	await _wait(2.0)
	await _shot("33_built")
	w.teleport(here + Vector3(-11, 0.5, -3), 0.0)
	n.build.start("cafe")
	await _wait(1.5)
	await _shot("34_place")
	n.build.stop()
	await _cmd("quit")

# ================================================================== saved games with the account: computer and phone
func _save_as(d: String, slot: int, day: int, money: int) -> void:
	Settings.saves_dir = d
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open(d + "/save_%d.json" % slot, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "day": day, "money": money, "stats": {"play_time": day * 3600.0}, "saved_at": "2026-12-24 10:00"}))
	f.close()

func _day(d: String, slot: int) -> int:
	Settings.saves_dir = d
	return int(NetCloud.read(slot).get("day", 0))

func _net_cloud() -> void:
	await _serve({"iterations": 20000})
	var keep := Settings.saves_dir
	var pc := dir + "/pc"
	var ph := dir + "/phone"
	for d in [pc, ph]:
		DirAccess.make_dir_recursive_absolute(d)
	Net._file = dir + "/client_main.dat"
	Net.use_server(addr)
	await _till(func() -> bool: return Net.state == Net.ONLINE and not Net.server.is_empty())
	var r: Dictionary = await Net.register("Cloudy", PW, PW, true)
	_check("in", r.has("me") and NetCloud.on(), _err(r))
	_save_as(pc, 1, 5, 1000)
	var ask := await NetCloud.sync()
	_check("goes_up", ask.is_empty() and int(NetCloud.list["1"]["rev"]) == 1 and int(NetCloud.list["1"]["day"]) == 5, str(NetCloud.list))
	Settings.saves_dir = ph
	ask = await NetCloud.sync()
	_check("comes_down", ask.is_empty() and _day(ph, 1) == 5, str(_day(ph, 1)))
	_check("nothing_to_do", NetCloud.plan(1) == "", NetCloud.plan(1))
	# played on the phone, then on the computer
	_save_as(ph, 1, 8, 5000)
	await NetCloud.sync()
	Settings.saves_dir = pc
	ask = await NetCloud.sync()
	_check("on_at_the_computer", ask.is_empty() and _day(pc, 1) == 8 and FileAccess.file_exists(pc + "/before_cloud_1.json"), str(_day(pc, 1)))
	# played on both: nobody is overwritten
	_save_as(pc, 1, 20, 9000)
	await NetCloud.sync()
	_save_as(ph, 1, 11, 7000)
	ask = await NetCloud.sync()
	_check("asks", ask == [1] and _day(ph, 1) == 11 and int(NetCloud.list["1"]["day"]) == 20, "%s %d" % [ask, _day(ph, 1)])
	_check("server_refuses", await NetCloud.put(1) == "conflict" and int(NetCloud.list["1"]["day"]) == 20, "")
	_check("both", await NetCloud.both(1) == "" and _day(ph, 1) == 20 and _day(ph, 2) == 11, "%d %d" % [_day(ph, 1), _day(ph, 2)])
	_save_as(ph, 1, 21, 1)
	Settings.saves_dir = pc
	_save_as(pc, 1, 25, 2)
	await NetCloud.sync()
	Settings.saves_dir = ph
	ask = await NetCloud.sync()
	_check("this_device_wins", ask == [1] and await NetCloud.put(1, true) == "" and int(NetCloud.list["1"]["day"]) == 21, "")
	Settings.saves_dir = pc
	ask = await NetCloud.sync()
	_check("then_the_other_follows", ask.is_empty() and _day(pc, 1) == 21 and _day(pc, 2) == 11, "%s %d" % [ask, _day(pc, 1)])
	# a save of a newer version is not touched by an older game
	NetCloud.list["1"]["rev"] = 99
	NetCloud.list["1"]["ver"] = "99.0"
	NetCloud.list["1"]["md5"] = "x"
	_check("newer_game", NetCloud.plan(1) == "newer", NetCloud.plan(1))
	# another account on the same computer starts from its own book
	await Net.logout()
	r = await Net.register("Other", PW, PW, true)
	NetCloud.list = {}
	Settings.saves_dir = dir + "/fresh"
	DirAccess.make_dir_recursive_absolute(Settings.saves_dir)
	ask = await NetCloud.sync()
	_check("accounts_apart", NetCloud.list.is_empty() and Game.latest_slot() < 0, str(NetCloud.list))
	_check("odd_requests", _err(await Net.ask("s_put", {"slot": "a", "base": [], "data": 5})) == "bad" and _err(await Net.ask("s_get", {"slot": 3})) == "empty", "")
	Settings.saves_dir = keep
	Net.stop()
