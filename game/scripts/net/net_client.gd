extends Node
## `Net`: the player's side of the online service. Connects when the multiplayer menu is opened (never by itself in a
## single game), keeps the login, asks the server, repeats what a broken connection swallowed and brings the player back
## into the group. Everything here is about the account; the shared world itself is NetWorld.

signal event(name: String, d: Dictionary)     # something the server told us
signal changed                                 # connected, disconnected, logged in, logged out

enum {OFF, CERT, CONNECTING, ONLINE, WAITING}

## where the players of this game meet when nobody chose another server: one line in the repository, so that the address
## can change without a new version of the game
const DIRECTORY := "https://raw.githubusercontent.com/clodecode393/Gta-6/claude/gta-style-open-world-game-4cyqld/server/address.txt"

var state := OFF
var why := ""                  # the last reason why there is no connection (a code of NetProto.ERRORS)
var me := {}                   # the account that is logged in ({} = nobody)
var server := {}               # what the server said about itself
var friends := {"friends": [], "in": [], "out": [], "blocked": []}
var unread := {}               # player → unread messages
var notes: Array = []          # notifications of this run, the newest first
var new_notes := 0
var group := {}                # the group whose world we are in
var world: NetWorld = null
var ping := 0
var down := 0                  # bytes received and sent (network statistics)
var up := 0
var cfg := {"server": "", "id": "", "name": "", "token": "", "keep": true, "certs": {}, "sound": true, "stats": false, "toast": {}, "invite_mins": 1440, "region": "any", "host": {}}
var again := false             # coming back into a world after a lost connection
var _ws: WebSocketPeer
var _tcp: StreamPeerTCP
var _got := PackedByteArray()
var _t := 0.0
var _wait := 0.0
var _tries := 0
var _next := 1
var _open := {}                # request → [text, sent at, answer]
var _want := false
var _token := ""
var _ping_t := 0.0
var _seen_ms := 0
var _seen_t := 0.0
var _file := ""
var _beat := 0.0
var menu_open := false
var _away := false             # the connection broke while in a shared world, the place there is not taken again yet
var _in := false              # the server knows who we are on this connection (after a reconnection: once the token went through)
var _told := -100000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if OS.get_cmdline_user_args().has("--server"):
		return
	_file = Settings.config_dir + "/online.dat"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--netfile="):       # (several games of one PC with accounts of their own)
			_file = a.substr(10)
	var f := FileAccess.open_encrypted_with_pass(_file, FileAccess.READ, _pass()) if FileAccess.file_exists(_file) else null
	if f != null:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			cfg.merge(d, true)
	_token = String(cfg["token"])

## the file with the login only opens on this computer
func _pass() -> String:
	return "sanmirado-" + OS.get_unique_id()

func save_cfg() -> void:
	var d := cfg.duplicate()
	d["token"] = _token if bool(cfg["keep"]) else ""
	var f := FileAccess.open_encrypted_with_pass(_file + ".tmp", FileAccess.WRITE, _pass())
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(_file + ".tmp", _file)

func logged_in() -> bool:
	return state == ONLINE and _in and not me.is_empty()

func in_session() -> bool:
	return not group.is_empty()

# ------------------------------------------------------------------ connection
## "1.2.3.4:24690#fingerprint", "server.example.com" or "wss://…": [host, port, fingerprint, behind a TLS proxy]
static func parse(addr: String) -> Array:
	var s := addr.strip_edges()
	var web := s.begins_with("wss://")
	s = s.trim_prefix("wss://").trim_prefix("ws://").trim_suffix("/")
	var fp := ""
	if s.contains("#"):
		fp = s.get_slice("#", 1).strip_edges().to_lower()
		s = s.get_slice("#", 0)
	var port := 443 if web else NetProto.PORT
	if s.count(":") == 1:
		port = int(s.get_slice(":", 1))
		s = s.get_slice(":", 0)
	return [s, port, fp, web]

func use_server(addr: String) -> void:
	if addr.strip_edges() != String(cfg["server"]):
		cfg["server"] = addr.strip_edges()
		_token = ""                    # (an account of the other server)
		cfg["id"] = ""
		me = {}
		save_cfg()
	stop()
	start()

func start() -> void:
	if String(cfg["server"]) == "":
		return
	_want = true
	set_process(true)
	if state == OFF:
		_tries = 0
		_connect()

func stop() -> void:
	_want = false
	_close("")
	state = OFF
	changed.emit()

func _connect() -> void:
	var a := parse(String(cfg["server"]))
	_t = 0.0
	if bool(a[3]):
		_dial("wss://%s:%d" % [a[0], a[1]], TLSOptions.client())
		return
	var key := "%s:%d" % [a[0], a[1]]
	var pem := String((cfg["certs"] as Dictionary).get(key, ""))
	if pem != "" and (String(a[2]) == "" or NetServer.fingerprint(pem) == String(a[2])):
		var crt := X509Certificate.new()
		if crt.load_from_string(pem) == OK:
			_dial("wss://" + key, TLSOptions.client(crt, NetProto.CERT_NAME))
			return
	state = CERT
	_got = PackedByteArray()
	_tcp = StreamPeerTCP.new()
	if _tcp.connect_to_host(a[0] if String(a[0]).is_valid_ip_address() else IP.resolve_hostname(a[0]), a[1]) != OK:
		_failed("net")
	changed.emit()

func _dial(url: String, tls: TLSOptions) -> void:
	state = CONNECTING
	_in = false
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 21
	_ws.outbound_buffer_size = 1 << 21
	_ws.max_queued_packets = 1024
	if _ws.connect_to_url(url, tls) != OK:
		_failed("net")
	changed.emit()

func _close(code: String) -> void:
	if _ws != null:
		_ws.close()
		_ws.poll()
	_ws = null
	if _tcp != null:
		_tcp.disconnect_from_host()
	_tcp = null
	if code != "":
		why = code

func _failed(code: String) -> void:
	var was := state
	_close(code)
	state = WAITING
	_tries += 1
	_wait = minf(20.0, [0.5, 1.0, 2.0, 4.0, 8.0, 12.0, 20.0][mini(_tries - 1, 6)]) + randf() * 0.5
	_away = in_session()
	if was == ONLINE:
		if Time.get_ticks_msec() - _told > 60000:
			_told = Time.get_ticks_msec()
			_note("net", {})
		if world != null:
			world.lost()
	changed.emit()

func _process(delta: float) -> void:
	_t += delta
	_beat += delta
	if _beat > 20.0:
		_beat = 0.0
		if bool((cfg["host"] as Dictionary).get("mine", false)):
			NetHost.beat()
	match state:
		WAITING:
			_wait -= delta
			if _wait <= 0.0 and _want:
				_connect()
		CERT:
			_tcp.poll()
			match _tcp.get_status():
				StreamPeerTCP.STATUS_CONNECTED:
					if _got.is_empty() and _t < 900.0:
						_tcp.put_data("CERT".to_utf8_buffer())
						_got.append(0)
						_t = 1000.0
					var n := _tcp.get_available_bytes()
					if n > 0:
						_got.append_array(_tcp.get_data(n)[1])
						if _got.slice(1).get_string_from_ascii().contains("-----END CERTIFICATE-----"):
							_cert_here(_got.slice(1).get_string_from_ascii())
							return
				StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE:
					_failed("net")
					return
			if (_t > 8.0 and _t < 900.0) or _t > 1008.0:
				_failed("net")
		CONNECTING:
			_ws.poll()
			if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				_ws.set_no_delay(true)
				state = ONLINE
				_seen_t = 0.0
				_seen_ms = Time.get_ticks_msec()
				_hello()
			elif _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or _t > 12.0:
				_failed("net")
		ONLINE:
			_ws.poll()
			# by the clock on the wall (the time of the game runs slower than that at a low frame rate); what came during a
			# long frame is read below and sets it back
			var ms := Time.get_ticks_msec()
			_seen_t += minf((ms - _seen_ms) / 1000.0, 5.0)
			_seen_ms = ms
			while _ws != null and _ws.get_available_packet_count() > 0:
				var p := _ws.get_packet()
				down += p.size()
				_seen_t = 0.0
				if _ws.was_string_packet():
					_text(p.get_string_from_utf8())
				elif p.size() >= 9 and p[0] == NetProto.P_PING:
					ping = (Time.get_ticks_msec() & 0x7fffffff) - p.decode_u32(1)
					if world != null:
						world.clock(p.decode_u32(5), ping)
				elif world != null:
					world.packet(p)
			if _ws == null:
				return
			_ping_t += delta
			if _ping_t > (2.0 if world != null else 8.0):
				_ping_t = 0.0
				var b := StreamPeerBuffer.new()
				b.put_u8(NetProto.P_PING)
				b.put_u32(Time.get_ticks_msec() & 0x7fffffff)
				if world != null:
					send_raw(b.data_array)
				else:
					ask("ping")
			if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or _seen_t > 20.0:
				_failed("net")

func _cert_here(pem: String) -> void:
	var a := parse(String(cfg["server"]))
	var key := "%s:%d" % [a[0], a[1]]
	pem = pem.strip_edges() + "\n"
	if String(a[2]) != "" and NetServer.fingerprint(pem) != String(a[2]):
		_want = false
		_failed("cert")
		return
	var old := String((cfg["certs"] as Dictionary).get(key, ""))
	if String(a[2]) == "" and old != "" and old != pem:
		_want = false                      # (known before with another key: not the same server)
		_failed("cert")
		return
	cfg["certs"][key] = pem
	save_cfg()
	_tcp.disconnect_from_host()
	_tcp = null
	_connect()

func send_raw(b: PackedByteArray) -> void:
	if state == ONLINE and _ws != null:
		up += b.size()
		_ws.send(b, WebSocketPeer.WRITE_MODE_BINARY)

## asks the server and waits for the answer: {…} or {"err": code, "d": {…}}. What is not answered because the connection
## broke is asked again after the reconnection (with the same number, so that it is not done twice).
func ask(cmd: String, a := {}, secs := 15.0) -> Dictionary:
	if state != ONLINE and not (_want and cmd not in ["ping"]):
		return {"err": "net", "d": {}}
	if state == ONLINE and me.is_empty() and _token == "" and not cmd in ["hello", "token", "login", "register", "reset", "ping"]:
		return {"err": "auth", "d": {}}
	var i := _next
	_next += 1
	var q := {"i": i, "c": cmd, "a": a}
	if not cmd in ["ping", "hello", "token"]:
		q["n"] = "%x%x" % [randi(), randi()]
	var o := [JSON.stringify(q), false, null, cmd]
	_open[i] = o
	if state == ONLINE and (_in or cmd in ["hello", "token", "login", "register", "reset", "ping"]) and not (_away and cmd.begins_with("w_")):
		_put(o)
	var t := 0.0
	while o[2] == null and t < secs:
		await get_tree().process_frame
		t += minf(get_process_delta_time() / maxf(Engine.time_scale, 0.01), 0.3)      # (a frame that hung while loading does not count)
		if not _want:
			break
	_open.erase(i)
	return o[2] if o[2] is Dictionary else {"err": "timeout" if state == ONLINE else "net", "d": {}}

func _put(o: Array) -> void:
	o[1] = true
	up += String(o[0]).length()
	_ws.send_text(o[0])

func _text(txt: String) -> void:
	var d: Variant = JSON.parse_string(txt)
	if not d is Dictionary:
		return
	NetStore.whole(d)
	if (d as Dictionary).has("i"):
		var o: Variant = _open.get(int(d["i"]))
		if o != null:
			o[2] = d
	elif (d as Dictionary).has("e"):
		_event(String(d["e"]), d.get("d", {}))

func _hello() -> void:
	changed.emit()
	server = await ask("hello", {"ver": NetProto.mine()})
	if server.has("err"):
		return
	_tries = 0
	why = ""
	if int(server["account"]) < NetProto.ACCOUNT:
		why = "old_server"
	if _token != "" and String(cfg["id"]) != "":
		var r := await ask("token", {"id": cfg["id"], "token": _token})
		if r.has("me"):
			await _logged(r)
			if in_session():
				_return()
		elif String(r.get("err", "")) == "token":
			_token = ""
			me = {}
			save_cfg()
			why = "token"
			for o: Array in _open.values():
				if o[2] == null and not o[1]:
					o[2] = {"err": "auth", "d": {}}
	changed.emit()

func _logged(r: Dictionary) -> void:
	me = r["me"]
	_in = true
	cfg["id"] = me["id"]
	cfg["name"] = me["name"]
	if r.has("token"):
		_token = String(r["token"])
	save_cfg()
	# what was asked while there was no connection
	for o: Array in _open.values():
		if o[2] == null and not String(o[3]) in ["ping", "hello", "token"] and not (_away and String(o[3]).begins_with("w_")):
			_put(o)
	for n: Dictionary in me.get("notes", []):
		_note(String(n["k"]), n["d"])
	ask("me")                 # (the notes are read)
	ask("activity", {"k": "solo" if Game.playing else "menu"})
	await refresh_friends()
	var q := await ask("dms")
	if q.has("new"):
		unread = q["new"]
	changed.emit()

# ------------------------------------------------------------------ account
static func device() -> String:
	return "%s • %s" % [OS.get_name(), "ПК" if not Device.mobile() else ("Планшет" if Device.tablet() else "Телефон")]

func register(n: String, pw: String, pw2: String, keep: bool) -> Dictionary:
	cfg["keep"] = keep
	var r := await ask("register", {"name": n, "pw": pw, "pw2": pw2, "keep": keep, "dev": device()}, 30.0)
	if r.has("me"):
		await _logged(r)
	return r

func login(n: String, pw: String, keep: bool) -> Dictionary:
	cfg["keep"] = keep
	var r := await ask("login", {"name": n, "pw": pw, "keep": keep, "dev": device()}, 30.0)
	if r.has("me"):
		await _logged(r)
	return r

func reset(n: String, code: String, pw: String, pw2: String) -> Dictionary:
	var r := await ask("reset", {"name": n, "code": code, "pw": pw, "pw2": pw2, "keep": bool(cfg["keep"]), "dev": device()}, 30.0)
	if r.has("me"):
		await _logged(r)
	return r

func logout() -> void:
	await ask("logout")
	_in = false
	_token = ""
	me = {}
	cfg["id"] = ""
	friends = {"friends": [], "in": [], "out": [], "blocked": []}
	unread = {}
	notes = []
	save_cfg()
	changed.emit()

func refresh_friends() -> void:
	var r := await ask("friends")
	if r.has("friends"):
		friends = r
		changed.emit()

func take_friends(r: Dictionary) -> void:
	if r.has("friends"):
		friends = r
		changed.emit()

# ------------------------------------------------------------------ what the server tells
const TOASTS := {"friend_on": "Друг вошёл в игру", "friend_off": "Друг вышел из игры", "friend_group": "Друг создал группу", "invite": "Приглашения в группы", "request": "Заявки в друзья",
	"accepted": "Заявка принята", "g_joined": "Новый участник группы", "g_changed": "Настройки группы изменены", "dm": "Личные сообщения", "net": "Состояние сервера"}

func _event(e: String, d: Dictionary) -> void:
	match e:
		"friend_on", "friend_off", "friend_state":
			for i in (friends["friends"] as Array).size():
				if String(friends["friends"][i]["id"]) == String(d["id"]):
					friends["friends"][i] = d
			if e != "friend_state":
				_note(e, d)
		"friends_changed":
			refresh_friends()
		"request", "accepted":
			refresh_friends()
			_note(e, d)
		"invite":
			_note(e, d)
			if bool((me.get("priv", {}) as Dictionary).get("auto", false)) and bool(d["who"].get("friend", false)) and not in_session() and not Game.playing:
				get_tree().call_group("main", "net_enter", String(d["g"]), "")
		"dm":
			unread[d["from"]] = int(unread.get(d["from"], 0)) + 1
			_note(e, d)
		"friend_group", "invite_no", "g_joined", "g_changed", "g_role", "g_kicked", "g_closed", "g_version", "ach":
			_note(e, d)
			if e == "g_role" and in_session() and String(group["id"]) == String(d["g"]):
				_reload_group()
		"out":
			_thrown_out(String(d["why"]))
		"bye":
			why = String(d["why"])
			if why == "token":
				_in = false
				_token = ""
				me = {}
				save_cfg()
				if in_session():
					_thrown_out("token")
			_note("net", {"why": why})
	if world != null:
		world.event(e, d)
	event.emit(e, d)
	changed.emit()

func _reload_group() -> void:
	var r := await ask("g_get", {"g": group["id"]})
	if r.has("g") and in_session():
		group = r["g"]
		changed.emit()

func note_text(k: String, d: Dictionary) -> Array:
	var n := String((d.get("who", d) as Dictionary).get("name", "")) if d.get("who", d) is Dictionary else String(d.get("who", ""))
	match k:
		"friend_on": return [n, "Друг вошёл в игру"]
		"friend_off": return [n, "Друг вышел из игры"]
		"friend_group": return [n, tr("Создал группу «%s»") % d.get("gname", "")]
		"request": return [n, "Хочет добавить вас в друзья"]
		"accepted": return [n, "Теперь вы друзья"]
		"invite": return [n, tr("Приглашает в группу «%s»") % d.get("gname", "")]
		"invite_no": return [n, tr("Не придёт в группу «%s»") % d.get("gname", "")]
		"dm": return [n, String(d.get("text", ""))]
		"g_joined": return [d["name"], tr("%s теперь в группе") % d.get("who", "")]
		"g_changed": return [d["name"], tr("%s меняет настройки группы") % d.get("by", "")]
		"g_role": return [d["name"], "%s: %s" % [d.get("who", ""), tr(String(NetProto.ROLE_NAMES.get(d.get("role", ""), "")))]]
		"g_kicked": return [d["name"], "Вас удалили из группы"]
		"g_closed": return [d["name"], "Группа закрыта владельцем"]
		"g_version": return [d["name"], tr("Группа перешла на версию %s") % d.get("ver", "")]
		"ach": return ["Достижение", tr(String((NetProto.ACH.get(d.get("id", ""), ["", ""]) as Array)[0]))]
	return ["Мультиплеер", NetProto.text(String(d.get("why", "net")))]

func _note(k: String, d: Dictionary) -> void:
	notes.push_front({"k": k, "d": d, "t": int(Time.get_unix_time_from_system())})
	notes = notes.slice(0, 60)
	new_notes += 1
	if not bool((cfg["toast"] as Dictionary).get(k, true)):
		return
	var t := note_text(k, d)
	NetToast.show_one(self, String(t[0]), String(t[1]), d.get("who", d) if (d.get("who", d) is Dictionary and (d.get("who", d) as Dictionary).has("avatar")) else {})
	if bool(cfg["sound"]):
		Audio.play("ui_click", -4.0, 1.4)

# ------------------------------------------------------------------ into a shared world
## the server lets us into a group: {} or the reason why not
func enter(gid: String, code := "") -> Dictionary:
	var a := {"g": gid}
	if code != "":
		a["code"] = code
	_away = false
	var r := await ask("g_enter", a)
	if r.has("err"):
		return r
	group = r["g"]
	return r

func leave_world() -> void:
	if not in_session():
		return
	_away = false
	group = {}
	world = null
	await ask("g_exit")
	ask("activity", {"k": "menu"})
	changed.emit()

## the connection is back: the same place in the same world
func _return() -> void:
	var r := await ask("g_enter", {"g": group["id"], "again": true})
	# what was said and done in the shared world without a connection: only now does the server know where we are
	if state == ONLINE:
		_away = false
		for o: Array in _open.values():
			if o[2] == null and String(o[3]).begins_with("w_"):
				_put(o)
	if r.has("err"):
		_thrown_out(String(r["err"]))
	elif world != null:
		world.back(r)

func _thrown_out(code: String) -> void:
	if not in_session():
		return
	if world != null:
		world.save_progress()
	group = {}
	world = null
	why = code
	get_tree().call_group("main", "net_thrown_out", code)
	changed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if world != null:
			world.save_progress()
		goodbye()

func goodbye() -> void:
	if bool((cfg["host"] as Dictionary).get("mine", false)) and not bool((cfg["host"] as Dictionary).get("keep", false)):
		NetHost.stop()
	if _ws != null:
		_ws.poll()
		_ws.close()
		_ws.poll()

# ------------------------------------------------------------------ a server of one's own, the common address
## starts the server on this computer and connects to it: "" or what went wrong
func host(public: bool, keep: bool) -> String:
	if not NetHost.start(public, keep):
		return "Не удалось запустить сервер"
	for i in 300:
		await get_tree().create_timer(0.1).timeout
		var s := NetHost.status()
		if s.has("error"):
			return String(s["error"])
		if s.has("self"):
			cfg["host"] = {"mine": true, "public": public, "keep": keep}
			use_server(String(s["self"]))
			save_cfg()
			return ""
	return "Сервер не ответил"

func host_stop() -> void:
	cfg["host"] = {}
	save_cfg()
	NetHost.stop()

## the address the game's author has published, "" if there is none
func directory() -> String:
	var q := HTTPRequest.new()
	q.timeout = 8.0
	add_child(q)
	if q.request(DIRECTORY) != OK:
		q.queue_free()
		return ""
	var r: Array = await q.request_completed
	q.queue_free()
	if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
		for l in (r[3] as PackedByteArray).get_string_from_utf8().split("\n"):
			if l.strip_edges() != "" and not l.begins_with("#"):
				return l.strip_edges().substr(0, 120)
	return ""
