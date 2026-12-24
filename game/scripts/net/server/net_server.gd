class_name NetServer
extends Node
## The online server of San Mirado: the same program started with `--headless -- --server`. It owns accounts, friends,
## groups, chat and the shared worlds (NetSession); the players' games only ask. Everything goes through one TLS port.
##   options: --port=24690  --data=<folder>  --public (open the port in the router by UPnP)  --plain (no TLS: behind a proxy
##            that adds it)  --name=<server name>
## <data>/server.json can change the limits; <data>/status.json tells the game on the same PC what the server is doing.

class Conn:
	var id := 0
	var tcp: StreamPeerTCP
	var tls: StreamPeerTLS
	var ws: WebSocketPeer
	var stage := 0             # 0 first bytes, 1 TLS, 2 websocket handshake, 3 talking
	var t0 := 0.0
	var quiet := 0.0
	var ip := ""
	var uid := ""
	var tok := ""              # hash of the token of this login
	var ver := {}
	var last := 0.0
	var tokens := 60.0         # requests it may still make now
	var frames := 60.0
	var bad := 0
	var sess: NetSession
	var busy := false

const LIMITS := {"conns": 300, "per_ip": 24, "register_hour": 6, "login_tries": 6, "login_wait": 900, "code_tries": 5, "code_wait": 600,
	"requests_hour": 30, "invites_hour": 60, "chat_10s": 8, "rename_days": 7, "groups": 12, "inside": 32, "iterations": 600000, "rate": 15}

var store := NetStore.new()
var limits := LIMITS.duplicate()
var port := NetProto.PORT
var plain := false
var with_game := false         # goes out by itself when the game that started it is gone
var server_name := "San Mirado"
var finger := ""               # fingerprint of the certificate: part of the address
var listener := TCPServer.new()
var conns := {}                # id → Conn
var online := {}               # uid → [Conn]
var sessions := {}             # gid → NetSession
var groups: NetGroups
var names := {}                # small letters → uid
var activity := {}             # uid → what the game says it is doing
var public_addr := ""
var upnp_state := ""
var stopping := false
var _next := 1
var _tls: TLSOptions
var _cert := ""
var _hits := {}                # "what:who" → [times]
var _hashing := 0
var _save_t := 0.0
var _stat_t := 0.0
var _replies := {}             # uid → {nonce: answer}
var _upnp: UPNP
var _upnp_thread: Thread
var _crypto := Crypto.new()
var _cmd := {}

func start(args: PackedStringArray) -> bool:
	var dir := default_dir()
	var public := false
	for a in args:
		if a.begins_with("--port="):
			port = int(a.split("=")[1])
		elif a.begins_with("--data="):
			dir = a.substr(7)
		elif a.begins_with("--name="):
			server_name = NetFilter.line(a.substr(7), 40)
		elif a == "--public":
			public = true
		elif a == "--plain":
			plain = true
		elif a == "--with-game":
			with_game = true
	Engine.max_fps = 60
	Engine.physics_ticks_per_second = 5
	if not store.open(dir):
		return _refuse(dir, "Не удалось открыть базу данных")
	var cf: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/server.json")) if FileAccess.file_exists(dir + "/server.json") else null
	if cf is Dictionary:
		for k in (cf as Dictionary).get("limits", {}):
			if limits.has(k):
				limits[k] = int(cf["limits"][k])
		server_name = NetFilter.line((cf as Dictionary).get("name", server_name), 40)
	if not plain:
		_load_key(dir)
	if listener.listen(port) != OK:
		return _refuse(dir, "Порт %d занят другой программой" % port)
	for id: String in store.tables["accounts"]:
		names[String(store.rec("accounts", id)["name"]).to_lower()] = id
	DirAccess.remove_absolute(dir + "/stop")
	_commands()
	if public:
		_upnp_thread = Thread.new()
		_upnp_thread.start(_open_router)
	_status()
	print("[server] «%s» listens on port %d, %d accounts, %d groups, database v%d%s" % [server_name, port, (store.tables["accounts"] as Dictionary).size(),
		(store.tables["groups"] as Dictionary).size(), NetStore.SCHEMA, "" if store.broken.is_empty() else ", BROKEN RECORDS: %s" % [store.broken]])
	print("[server] address: %s" % local_address())
	return true

## next to the program data of the system, not in the folder of the game: a new version of the game finds it again
static func default_dir() -> String:
	return OS.get_data_dir().path_join("SanMirado_Server")

func _refuse(dir: String, why: String) -> bool:
	print("[server] ", why)
	var f := FileAccess.open(dir + "/status.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"error": why, "t": NetStore.now()}))
	return false

func _load_key(dir: String) -> void:
	var key := CryptoKey.new()
	var cert := X509Certificate.new()
	if key.load(dir + "/server.key") != OK or cert.load(dir + "/server.crt") != OK:
		key = _crypto.generate_rsa(2048)
		cert = _crypto.generate_self_signed_certificate(key, "CN=%s,O=SanMirado,C=PL" % NetProto.CERT_NAME, "20240101000000", "20590101000000")
		key.save(dir + "/server.key")
		cert.save(dir + "/server.crt")
	_cert = FileAccess.get_file_as_string(dir + "/server.crt")
	finger = fingerprint(_cert)
	_tls = TLSOptions.server(key, cert)

static func fingerprint(pem: String) -> String:
	return pem.strip_edges().replace("\r", "").sha256_text().substr(0, 20)

func _open_router() -> void:
	var u := UPNP.new()
	if u.discover(3000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		_router.call_deferred(null, "", "no")
		return
	var ok := u.add_port_mapping(port, port, "SanMirado", "TCP") == UPNP.UPNP_RESULT_SUCCESS
	_router.call_deferred(u if ok else null, u.query_external_address() if ok else "", "ok" if ok else "no")

func _router(u: UPNP, addr: String, state: String) -> void:
	_upnp = u
	public_addr = addr
	upnp_state = state
	print("[server] router: ", "open, internet address %s" % addr if state == "ok" else "did not open the port (forward TCP %d by hand)" % port)
	_status()

func local_address() -> String:
	var ip := "127.0.0.1"
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32)):
			ip = a
			break
	return address(ip)

func address(ip: String) -> String:
	return "%s:%d%s" % [ip, port, "" if plain else "#" + finger]

func _status() -> void:
	var f := FileAccess.open(store.dir + "/status.json.tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"pid": OS.get_process_id(), "t": NetStore.now(), "port": port, "name": server_name, "local": local_address(), "self": address("127.0.0.1"),
		"public": address(public_addr) if public_addr != "" else "", "upnp": upnp_state, "online": online.size(), "accounts": (store.tables["accounts"] as Dictionary).size(),
		"groups": (store.tables["groups"] as Dictionary).size(), "inside": sessions.values().reduce(func(s: int, q: NetSession) -> int: return s + q.players.size(), 0),
		"broken": store.broken.size(), "version": NetProto.version(), "mem": OS.get_static_memory_usage()}))
	f.close()
	DirAccess.rename_absolute(store.dir + "/status.json.tmp", store.dir + "/status.json")

func stop() -> void:
	if stopping:
		return
	stopping = true
	push_all("bye", {"why": "stopping"})
	for q: NetSession in sessions.values():
		q.save()
	store.flush()
	for i in 6:      # (the last words go out)
		for c: Conn in conns.values():
			if c.ws:
				c.ws.poll()
		await get_tree().create_timer(0.05).timeout
	for c2: Conn in conns.values():
		if c2.ws:
			c2.ws.close(1001, "stopping")
			c2.ws.poll()
	if _upnp != null:
		_upnp.delete_port_mapping(port, "TCP")
	if _upnp_thread != null and _upnp_thread.is_started():
		_upnp_thread.wait_to_finish()
	listener.stop()
	DirAccess.remove_absolute(store.dir + "/status.json")
	print("[server] stopped, everything saved")
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop()

# ------------------------------------------------------------------ connections
func _process(delta: float) -> void:
	if stopping or not listener.is_listening():
		return
	var now := Time.get_ticks_msec() / 1000.0
	while listener.is_connection_available():
		var t := listener.take_connection()
		var ip := t.get_connected_host()
		var same := 0
		for q: Conn in conns.values():
			same += 1 if q.ip == ip else 0
		if conns.size() >= int(limits["conns"]) or same >= int(limits["per_ip"]):
			t.disconnect_from_host()
			continue
		t.set_no_delay(true)
		var c := Conn.new()
		c.id = _next
		_next += 1
		c.tcp = t
		c.ip = ip
		c.t0 = now
		c.last = now
		conns[c.id] = c
		if plain:
			_start_ws(c, t)
	for c2: Conn in conns.values():
		_serve(c2, now, delta)
	for s: NetSession in sessions.values():
		s.tick(delta)
		if s.players.is_empty() and s.empty_t > 100.0:
			s.save()
			sessions.erase(s.gid)
	_save_t += delta
	if _save_t > 2.0:
		_save_t = 0.0
		store.flush()
		if FileAccess.file_exists(store.dir + "/stop"):
			DirAccess.remove_absolute(store.dir + "/stop")
			stop()
	_stat_t += delta
	if _stat_t > 5.0:
		_stat_t = 0.0
		if with_game and NetStore.now() - int(FileAccess.get_file_as_string(store.dir + "/game_alive")) > 180:
			print("[server] the game is gone")
			stop()
		_status()

func _start_ws(c: Conn, s: StreamPeer) -> void:
	c.ws = WebSocketPeer.new()
	c.ws.inbound_buffer_size = 1 << 21
	c.ws.outbound_buffer_size = 1 << 21
	c.ws.max_queued_packets = 512
	c.ws.accept_stream(s)
	c.stage = 2

func _serve(c: Conn, now: float, delta: float) -> void:
	if c.stage < 3 and now - c.t0 > 12.0:
		_drop(c)
		return
	match c.stage:
		0:
			c.tcp.poll()
			if c.tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_drop(c)
				return
			var n := c.tcp.get_available_bytes()
			if n == 4:
				# (a game that does not know this server yet asks for its certificate, in the open: it compares it with the
				# fingerprint in the address. A TLS greeting is never just four bytes long)
				c.quiet += delta
				if c.quiet > 0.2 and c.tcp.get_utf8_string(4) == "CERT":
					c.tcp.put_data(_cert.to_utf8_buffer())
					c.stage = 9
					c.t0 = now - 10.0
			elif n > 4:
				c.tls = StreamPeerTLS.new()
				if c.tls.accept_stream(c.tcp, _tls) != OK:
					_drop(c)
					return
				c.stage = 1
		1:
			c.tls.poll()
			match c.tls.get_status():
				StreamPeerTLS.STATUS_CONNECTED:
					_start_ws(c, c.tls)
				StreamPeerTLS.STATUS_ERROR, StreamPeerTLS.STATUS_DISCONNECTED, StreamPeerTLS.STATUS_ERROR_HOSTNAME_MISMATCH:
					_drop(c)
		2:
			c.ws.poll()
			if c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				c.stage = 3
				c.last = now
			elif c.ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_drop(c)
		3:
			c.ws.poll()
			c.tokens = minf(4.0 * int(limits["rate"]), c.tokens + delta * int(limits["rate"]))
			c.frames = minf(80.0, c.frames + delta * 40.0)
			while c.ws.get_available_packet_count() > 0:
				var p := c.ws.get_packet()
				c.last = now
				if c.ws.was_string_packet():
					_request(c, p.get_string_from_utf8())
				elif c.sess != null and c.frames >= 1.0:
					c.frames -= 1.0
					c.sess.packet(c, p)
				if c.bad > 40:
					break
			if c.bad > 40 or now - c.last > _patience(c) or c.ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_drop(c)
		9:
			c.tcp.poll()
			if now - c.t0 > 11.0:
				_drop(c)

## how long a game may be silent: one that is building its city hangs for a while on a slow computer
func _patience(c: Conn) -> float:
	if c.uid == "":
		return 30.0
	return 20.0 if c.sess != null and c.sess.players.has(c.uid) and bool(c.sess.players[c.uid]["ready"]) else 150.0

func _drop(c: Conn) -> void:
	conns.erase(c.id)
	if c.sess != null:
		c.sess.lost(c)
		c.sess = null
	_offline(c)
	if c.ws != null:
		c.ws.close()
		c.ws.poll()
	elif c.tcp != null:
		c.tcp.disconnect_from_host()

func _offline(c: Conn) -> void:
	if c.uid == "":
		return
	var uid := c.uid
	c.uid = ""
	var l: Array = online.get(uid, [])
	l.erase(c)
	if l.is_empty():
		online.erase(uid)
		activity.erase(uid)
		var a := acc(uid)
		if not a.is_empty():
			a["seen"] = NetStore.now()
			store.touch("accounts", uid)
			_tell_friends(uid, "friend_off")

func send(c: Conn, d: Dictionary) -> void:
	if c.ws != null and c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		c.ws.send_text(JSON.stringify(d))

func push(uid: String, e: String, d := {}) -> bool:
	for c: Conn in online.get(uid, []):
		send(c, {"e": e, "d": d})
	return online.has(uid)

func push_all(e: String, d := {}) -> void:
	for c: Conn in conns.values():
		send(c, {"e": e, "d": d})

func _request(c: Conn, txt: String) -> void:
	var q: Variant = JSON.parse_string(txt)
	if not q is Dictionary or not (q as Dictionary).has("c") or txt.length() > 1500000:
		c.bad += 5
		return
	var i := int((q as Dictionary).get("i", 0))
	var cmd := String(q["c"])
	if c.tokens < 1.0:
		c.bad += 1
		send(c, {"i": i, "err": "slow"})
		return
	c.tokens -= 1.0
	if not _cmd.has(cmd):
		c.bad += 1
		send(c, {"i": i, "err": "old_server"})
		return
	if c.uid == "" and not cmd in ["hello", "register", "login", "token", "reset", "ping"]:
		send(c, {"i": i, "err": "auth"})
		return
	var a: Dictionary = _typed(NetStore.whole(q["a"])) if q.get("a") is Dictionary else {}
	# a request repeated after a lost connection is not carried out twice: it gets the same answer again
	var nonce := String(q.get("n", ""))
	if nonce != "" and c.uid != "":
		var seen: Dictionary = _replies.get_or_add(c.uid, {})
		if seen.has(nonce):
			var old: Dictionary = (seen[nonce] as Dictionary).duplicate()
			old["i"] = i
			send(c, old)
			return
	var r: Dictionary = await (_cmd[cmd] as Callable).call(c, a)
	if nonce != "" and c.uid != "":
		var s2: Dictionary = _replies.get_or_add(c.uid, {})
		s2[nonce] = r
		while s2.size() > 60:
			s2.erase(s2.keys()[0])
	r["i"] = i
	send(c, r)

const YES_NO := ["again", "ban", "fav", "free", "keep", "mine", "on", "same", "stop", "yes"]
const NUMBERS := ["dmg", "r", "x", "y", "z", "from", "min", "mins", "n", "sum", "max", "t"]

## a request is written by somebody else's program: what should be a number or a yes is made one or left out
static func _typed(a: Dictionary) -> Dictionary:
	for k: Variant in a.keys():
		var v: Variant = a[k]
		if v == null:
			a.erase(k)
		elif k in YES_NO:
			a[k] = v if v is bool else (v is int or v is float) and v != 0
		elif k in NUMBERS:
			if v is int or v is float:
				a[k] = clampf(v, -1e9, 1e9) if v is float else clampi(v, -1_000_000_000, 1_000_000_000)
			else:
				a.erase(k)
	return a

static func err(code: String, d := {}) -> Dictionary:
	return {"err": code, "d": d}

## has `who` done `what` fewer than n times in the last `secs`? (and counts this time)
func allow(what: String, who: String, n: int, secs: int, count := true) -> bool:
	var k := what + ":" + who
	var now := NetStore.now()
	var l: Array = _hits.get_or_add(k, [])
	while not l.is_empty() and now - int(l[0]) >= secs:
		l.pop_front()
	if l.size() >= n:
		return false
	if count:
		l.append(now)
	if _hits.size() > 20000:
		_hits.clear()
	return true

# ------------------------------------------------------------------ accounts
static func new_account() -> Dictionary:
	return {"id": "", "name": "", "pw": {}, "rec": {}, "created": 0, "seen": 0, "named": 0, "old": [], "status": "online", "about": "", "likes": [],
		"avatar": {"n": 0, "a": "ff5c8c", "b": "2b2f4a"},
		"priv": {"online": true, "activity": true, "profile": "all", "requests": true, "invites": "all", "dm": "friends", "auto": false},
		"friends": [], "req_in": [], "req_out": [], "blocked": [], "fav": [], "recent": [], "invites": [], "invited": [], "notes": [], "sess": [],
		"stats": {"sessions": 0, "secs": 0, "km": 0, "made": 0, "msgs": 0, "wins": 0, "races": 0, "built": 0, "tasks": 0}, "ach": {}, "tokens": []}

func acc(uid: String) -> Dictionary:
	return store.rec("accounts", uid)

func save_acc(uid: String) -> void:
	store.touch("accounts", uid)

## PBKDF2 (HMAC-SHA-256) with a salt of its own for every password, on another thread: nobody waits for it
static func _derive(pw: PackedByteArray, salt: PackedByteArray, n: int, out: Array) -> void:
	var cr := Crypto.new()
	var s := salt.duplicate()
	s.append_array(PackedByteArray([0, 0, 0, 1]))
	var u := cr.hmac_digest(HashingContext.HASH_SHA256, pw, s)
	var a := u.decode_s64(0)
	var b := u.decode_s64(8)
	var c := u.decode_s64(16)
	var d := u.decode_s64(24)
	for i in n - 1:
		u = cr.hmac_digest(HashingContext.HASH_SHA256, pw, u)
		a ^= u.decode_s64(0)
		b ^= u.decode_s64(8)
		c ^= u.decode_s64(16)
		d ^= u.decode_s64(24)
	u.encode_s64(0, a)
	u.encode_s64(8, b)
	u.encode_s64(16, c)
	u.encode_s64(24, d)
	out.append(u)

func _hash(pw: String, salt: PackedByteArray, n: int) -> PackedByteArray:
	_hashing += 1
	var out := []
	var id := WorkerThreadPool.add_task(_derive.bind(pw.to_utf8_buffer(), salt, n, out))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	_hashing -= 1
	return out[0]

func _secret(pw: String) -> Dictionary:
	var salt := _crypto.generate_random_bytes(16)
	var n := int(limits["iterations"])
	return {"salt": salt.hex_encode(), "n": n, "h": (await _hash(pw, salt, n)).hex_encode()}

func _matches(pw: String, s: Dictionary) -> bool:
	if pw == "":          # (an empty key is an error of the crypto library in every single step: the log alone took half a minute)
		return false
	if s.is_empty():
		await _hash(pw, PackedByteArray([1, 2, 3, 4]), int(limits["iterations"]))      # (no such name takes just as long)
		return false
	var h := await _hash(pw, String(s["salt"]).hex_decode(), int(s["n"]))
	return _crypto.constant_time_compare(h, String(s["h"]).hex_decode())

## the code that gives a forgotten password back: 20 letters and digits without look-alikes, shown once
func _recovery_code() -> String:
	const L := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in 20:
		out += L[_crypto.generate_random_bytes(1)[0] % 32]
		if i % 5 == 4 and i < 19:
			out += "-"
	return out

static func _bare(code: String) -> String:
	return code.to_upper().replace("-", "").replace(" ", "")

func _new_id(t: String, prefix: String) -> String:
	for i in 1000:
		var id := prefix + str(100000 + (_crypto.generate_random_bytes(4).decode_u32(0) % (900000 if i < 200 else 9000000)))
		if not store.has(t, id):
			return id
	return prefix + str(NetStore.now())

func _name_free(n: String, uid := "") -> bool:
	var owner := String(names.get(n.to_lower(), ""))
	if owner != "" and owner != uid:
		return false
	# a name somebody gave up is kept for them for two weeks: nobody can pretend to be them
	for id: String in store.tables["accounts"]:
		if id != uid:
			for o: Dictionary in acc(id)["old"]:
				if String(o["name"]).to_lower() == n.to_lower() and NetStore.now() - int(o["t"]) < 14 * 86400:
					return false
	return true

func _login(c: Conn, uid: String, remember: bool, dev: String) -> Dictionary:
	var tok := _crypto.generate_random_bytes(32).hex_encode()
	var a := acc(uid)
	var l: Array = a["tokens"]
	l.append({"h": tok.sha256_text(), "dev": NetFilter.line(dev, 40), "t": NetStore.now(), "last": NetStore.now(), "keep": remember, "id": _next * 1000 + randi() % 1000})
	while l.size() > 12:
		l.pop_front()
	save_acc(uid)
	if not conns.has(c.id):
		return {}                 # (gone while the password was being checked)
	c.tok = tok.sha256_text()
	_attach(c, uid)
	var r := {"token": tok, "me": me_of(uid)}
	return r

func _attach(c: Conn, uid: String) -> void:
	if c.uid != "" and c.uid != uid:
		_offline(c)
	var was := online.has(uid)
	c.uid = uid
	var l: Array = online.get_or_add(uid, [])
	if not l.has(c):
		l.append(c)
	acc(uid)["seen"] = NetStore.now()
	save_acc(uid)
	if not was:
		_tell_friends(uid, "friend_on")

func _tell_friends(uid: String, e: String, extra := {}) -> void:
	var a := acc(uid)
	if e in ["friend_on", "friend_off", "friend_state"] and (not bool(a["priv"]["online"]) or String(a["status"]) == "hidden"):
		return
	for f: String in a["friends"]:
		if online.has(f):
			var d := card(uid, f)
			d.merge(extra)
			push(f, e, d)

func status_of(uid: String) -> String:
	if not online.has(uid):
		return "offline"
	var a := acc(uid)
	var s := String(a["status"])
	if s in ["away", "dnd"]:
		return s
	if in_session(uid) != null:
		return "group"
	return "game" if String((activity.get(uid, {}) as Dictionary).get("k", "")) == "solo" else "online"

func in_session(uid: String) -> NetSession:
	for s: NetSession in sessions.values():
		if s.players.has(uid):
			return s
	return null

## what `viewer` may know about somebody
func card(uid: String, viewer: String) -> Dictionary:
	var a := acc(uid)
	if a.is_empty():
		return {"id": uid, "name": "—", "avatar": {}, "status": "offline"}
	var fr: bool = viewer in (a["friends"] as Array) or viewer == uid
	var d := {"id": uid, "name": a["name"], "avatar": a["avatar"], "status": "offline", "friend": viewer != uid and fr}
	var p: Dictionary = a["priv"]
	if viewer == uid or (bool(p["online"]) and String(a["status"]) != "hidden" and not viewer in (a["blocked"] as Array)):
		d["status"] = status_of(uid)
		if fr:
			for c: Conn in online.get(uid, []):
				d["ver"] = c.ver.get("game", "")
			d["seen"] = a["seen"]
			if bool(p["activity"]):
				var s := in_session(uid)
				if s != null:
					d["act"] = "group"
					d["gname"] = store.rec("groups", s.gid)["name"]
				else:
					d["act"] = (activity.get(uid, {}) as Dictionary).get("k", "")
	return d

func me_of(uid: String) -> Dictionary:
	var a := acc(uid)
	var d := {}
	for k: String in ["id", "name", "avatar", "created", "status", "about", "likes", "priv", "blocked", "fav", "stats", "ach", "sess", "named"]:
		d[k] = a[k]
	d["notes"] = a["notes"].duplicate()
	d["wait"] = maxi(0, int(a["named"]) + int(limits["rename_days"]) * 86400 - NetStore.now()) if int(a["named"]) > 0 else 0
	return d

func note(uid: String, k: String, d: Dictionary) -> void:
	if not push(uid, k, d) and not acc(uid).is_empty():
		var l: Array = acc(uid)["notes"]      # (for the next login)
		l.append({"k": k, "d": d, "t": NetStore.now()})
		while l.size() > 40:
			l.pop_front()
		save_acc(uid)

func stat(uid: String, k: String, n: int) -> void:
	var a := acc(uid)
	if a.is_empty():
		return
	a["stats"][k] = int(a["stats"].get(k, 0)) + n
	save_acc(uid)
	check_ach(uid)

func check_ach(uid: String) -> void:
	var a := acc(uid)
	for id: String in NetProto.ACH:
		var q: Array = NetProto.ACH[id]
		var have := (a["friends"] as Array).size() if String(q[2]) == "friends" else int(a["stats"].get(q[2], 0))
		if not a["ach"].has(id) and have >= int(q[3]):
			a["ach"][id] = NetStore.now()
			save_acc(uid)
			note(uid, "ach", {"id": id})

func _commands() -> void:
	groups = NetGroups.new(self)
	_cmd = {"hello": _c_hello, "ping": _c_ping, "register": _c_register, "login": _c_login, "token": _c_token, "logout": _c_logout, "reset": _c_reset,
		"password": _c_password, "recovery": _c_recovery, "devices": _c_devices, "drop_device": _c_drop_device, "me": _c_me, "profile": _c_profile,
		"set": _c_set, "rename": _c_rename, "activity": _c_activity,
		"friends": _c_friends, "find": _c_find, "add": _c_add, "answer": _c_answer, "unfriend": _c_unfriend, "block": _c_block, "report": _c_report,
		"recent": _c_recent, "dm": _c_dm, "dms": _c_dms,
		"s_list": _c_s_list, "s_put": _c_s_put, "s_get": _c_s_get}
	_cmd.merge(groups.commands())
	for k: String in NetSession.COMMANDS:
		_cmd[k] = func(c: Conn, a: Dictionary) -> Dictionary: return c.sess.call("_" + k, c.uid, a) if c.sess != null else err("not_in")

# ------------------------------------------------------------------ saved games of the single game, kept with the account
func _cloud(uid: String) -> Dictionary:
	var a := acc(uid)
	if not a.get("cloud") is Dictionary:
		a["cloud"] = {}
	return a["cloud"]

func _c_s_list(c: Conn, _a: Dictionary) -> Dictionary:
	return {"list": _cloud(c.uid).duplicate(true)}

## base: the revision this device last saw. Somebody else wrote since then? Nothing is overwritten.
func _c_s_put(c: Conn, a: Dictionary) -> Dictionary:
	var slot := str(clampi(int(a.get("slot", 0)) if a.get("slot") is int else 0, 0, 5))
	var l := _cloud(c.uid)
	var have := int((l.get(slot, {}) as Dictionary).get("rev", 0))
	if have != (int(a["base"]) if a.get("base") is int else 0):
		return err("conflict", (l.get(slot, {}) as Dictionary).duplicate())
	var b := Marshalls.base64_to_raw(str(a.get("data", "")))
	if b.size() < 20 or b.size() > 1000000 or not allow("cloud", c.uid, 60, 600):
		return err("bad")
	if not store.put_blob("cloud_" + slot, c.uid, b):
		return err("busy")
	var q: Dictionary = a["about"] if a.get("about") is Dictionary else {}
	var d := {"rev": have + 1, "t": NetStore.now(), "md5": str(a.get("md5", "")).substr(0, 40)}
	for k: String in ["day", "money", "play"]:
		d[k] = int(q[k]) if q.get(k) is int else 0
	for k: String in ["ver", "dev", "at"]:
		d[k] = str(q.get(k, "")).substr(0, 30)
	l[slot] = d
	save_acc(c.uid)
	return {"info": d.duplicate()}

func _c_s_get(c: Conn, a: Dictionary) -> Dictionary:
	var slot := str(clampi(int(a.get("slot", 0)) if a.get("slot") is int else 0, 0, 5))
	var l := _cloud(c.uid)
	if not l.has(slot):
		return err("empty")
	return {"info": (l[slot] as Dictionary).duplicate(), "data": Marshalls.raw_to_base64(store.get_blob("cloud_" + slot, c.uid))}

func _c_hello(c: Conn, a: Dictionary) -> Dictionary:
	c.ver = {}
	for k in ["game", "net", "data", "mods"]:          # (it is stored with the group: nothing else gets in, nothing long)
		var v: Variant = a["ver"].get(k) if a.get("ver") is Dictionary else null
		if v is String or v is int:
			c.ver[k] = v if v is int else String(v).substr(0, 60)
	return {"server": server_name, "account": NetProto.ACCOUNT, "ver": NetProto.mine(), "schema": NetStore.SCHEMA, "t": NetStore.now(), "online": online.size()}

func _c_ping(_c: Conn, a: Dictionary) -> Dictionary:
	return {"t": a.get("t", 0)}

func _c_register(c: Conn, a: Dictionary) -> Dictionary:
	var n := str(a.get("name", "")).strip_edges()
	var pw := str(a.get("pw", ""))
	var e := NetProto.name_error(n)
	if e == "" and pw != str(a.get("pw2", "")):
		e = "pw_same"
	if e == "":
		e = NetProto.password_error(pw, n)
	if e == "" and not _name_free(n):
		e = "name_taken"
	if e != "":
		return err(e)
	if not allow("register", c.ip, int(limits["register_hour"]), 3600):
		return err("slow")
	if _hashing > 12:
		return err("busy")
	var id := _new_id("accounts", "SM-")
	var r := new_account()
	names[n.to_lower()] = id      # (taken from now on: two registrations of the same name at the same moment)
	r["id"] = id
	r["name"] = n
	r["created"] = NetStore.now()
	r["avatar"] = {"n": randi() % NetAvatar.SHAPES, "a": Color.from_hsv(randf(), 0.65, 0.95).to_html(false), "b": Color.from_hsv(randf(), 0.6, 0.35).to_html(false)}
	r["pw"] = await _secret(pw)
	var code := _recovery_code()
	r["rec"] = await _secret(_bare(code))
	store.put("accounts", id, r)
	store.flush()                 # (an account that was promised is on the disk)
	var out := _login(c, id, bool(a.get("keep", false)), str(a.get("dev", "")))
	out["code"] = code
	return out

func _c_login(c: Conn, a: Dictionary) -> Dictionary:
	var n := str(a.get("name", "")).strip_edges()
	var pw := str(a.get("pw", ""))
	if n == "" or pw == "":
		return err("empty")
	var uid := String(names.get(n.to_lower(), ""))
	var who := uid if uid != "" else n.to_lower().substr(0, 20)
	var tries := int(limits["login_tries"])
	if not allow("login", who + "@" + c.ip, tries, int(limits["login_wait"]), false) or not allow("login", who, tries * 5, int(limits["login_wait"]), false) \
			or not allow("login_ip", c.ip, tries * 10, int(limits["login_wait"]), false):
		return err("locked", {"wait": int(limits["login_wait"])})
	if _hashing > 12:
		return err("busy")
	allow("login", who + "@" + c.ip, 9999, int(limits["login_wait"]))      # (counted before the check: many at once do not slip through)
	allow("login", who, 9999, int(limits["login_wait"]))
	allow("login_ip", c.ip, 9999, int(limits["login_wait"]))
	var ok := await _matches(pw, acc(uid).get("pw", {}))
	if not ok:
		var left := tries - (_hits.get("login:" + who + "@" + c.ip, []) as Array).size()
		return err("login", {"left": maxi(left, 0)})
	_hits.erase("login:" + who + "@" + c.ip)
	if int(acc(uid)["pw"]["n"]) < int(limits["iterations"]):
		acc(uid)["pw"] = await _secret(pw)      # (an older, weaker hash is made anew)
	return _login(c, uid, bool(a.get("keep", false)), str(a.get("dev", "")))

func _c_token(c: Conn, a: Dictionary) -> Dictionary:
	var h := str(a.get("token", "")).sha256_text()
	var uid := str(a.get("id", ""))
	if not allow("token_ip", c.ip, 200, 600):
		return err("slow")
	for t: Dictionary in acc(uid).get("tokens", []):
		if String(t["h"]) == h and NetStore.now() - int(t["last"]) < (90 * 86400 if bool(t["keep"]) else 86400):
			t["last"] = NetStore.now()
			c.tok = h
			_attach(c, uid)
			return {"me": me_of(uid)}
	return err("token")

func _c_logout(c: Conn, _a: Dictionary) -> Dictionary:
	_forget(c.uid, c.tok)
	if c.sess != null:
		c.sess.leave(c.uid)
	_offline(c)
	store.flush()
	return {}

func _forget(uid: String, h: String) -> void:
	var a := acc(uid)
	a["tokens"] = (a["tokens"] as Array).filter(func(t: Dictionary) -> bool: return String(t["h"]) != h)
	save_acc(uid)

## a forgotten password: only with the recovery code that was shown at the registration, never by the name alone
func _c_reset(c: Conn, a: Dictionary) -> Dictionary:
	var n := str(a.get("name", "")).strip_edges()
	var pw := str(a.get("pw", ""))
	if pw != str(a.get("pw2", "")):
		return err("pw_same")
	var e := NetProto.password_error(pw, n)
	if e != "":
		return err(e)
	var uid := String(names.get(n.to_lower(), ""))
	if not allow("reset", n.to_lower().substr(0, 20), 5, 3600) or not allow("reset_ip", c.ip, 15, 3600):
		return err("locked", {"wait": 3600})
	if not await _matches(_bare(str(a.get("code", ""))), acc(uid).get("rec", {})):
		return err("recovery")
	var r := acc(uid)
	r["pw"] = await _secret(pw)
	var code := _recovery_code()
	r["rec"] = await _secret(_bare(code))
	r["tokens"] = []              # (whoever was in with the old password is out)
	_kick_logins(uid, "", c)
	var out := _login(c, uid, bool(a.get("keep", false)), str(a.get("dev", "")))
	out["code"] = code
	store.flush()
	return out

func _kick_logins(uid: String, except: String, me: Conn) -> void:
	for q: Conn in (online.get(uid, []) as Array).duplicate():
		if q != me and q.tok != except:
			send(q, {"e": "bye", "d": {"why": "token"}})
			if q.sess != null:
				q.sess.leave(uid)
			_offline(q)

func _c_password(c: Conn, a: Dictionary) -> Dictionary:
	if not allow("password", c.uid, 5, 900):
		return err("locked", {"wait": 900})
	if str(a.get("pw", "")) != str(a.get("pw2", "")):
		return err("pw_same")
	var r := acc(c.uid)
	var e := NetProto.password_error(str(a.get("pw", "")), String(r["name"]))
	if e != "":
		return err(e)
	if not await _matches(str(a.get("old", "")), r["pw"]):
		return err("login")
	r["pw"] = await _secret(str(a["pw"]))
	r["tokens"] = (r["tokens"] as Array).filter(func(t: Dictionary) -> bool: return String(t["h"]) == c.tok)
	_kick_logins(c.uid, c.tok, c)
	store.touch("accounts", c.uid)
	store.flush()
	return {}

## a new recovery code (the old one is lost or was seen by somebody)
func _c_recovery(c: Conn, a: Dictionary) -> Dictionary:
	if not allow("password", c.uid, 5, 900):
		return err("locked", {"wait": 900})
	if not await _matches(str(a.get("pw", "")), acc(c.uid)["pw"]):
		return err("login")
	var code := _recovery_code()
	acc(c.uid)["rec"] = await _secret(_bare(code))
	save_acc(c.uid)
	return {"code": code}

func _c_devices(c: Conn, _a: Dictionary) -> Dictionary:
	var out := []
	for t: Dictionary in acc(c.uid)["tokens"]:
		out.append({"id": t["id"], "dev": t["dev"], "t": t["t"], "last": t["last"], "this": String(t["h"]) == c.tok})
	return {"list": out}

func _c_drop_device(c: Conn, a: Dictionary) -> Dictionary:
	var r := acc(c.uid)
	for t: Dictionary in (r["tokens"] as Array).duplicate():
		if String(t["h"]) != c.tok and (a.get("id") == null or str(a["id"]) == str(t["id"])):
			(r["tokens"] as Array).erase(t)
			for q: Conn in (online.get(c.uid, []) as Array).duplicate():
				if q.tok == String(t["h"]):
					send(q, {"e": "bye", "d": {"why": "token"}})
					if q.sess != null:
						q.sess.leave(c.uid)
					_offline(q)
	save_acc(c.uid)
	return _c_devices(c, {})

func _c_me(c: Conn, _a: Dictionary) -> Dictionary:
	var m := me_of(c.uid)
	acc(c.uid)["notes"] = []      # (read)
	save_acc(c.uid)
	return {"me": m}

func _c_profile(c: Conn, a: Dictionary) -> Dictionary:
	var uid := str(a.get("id", c.uid))
	var r := acc(uid)
	if r.is_empty():
		return err("no_player")
	var d := card(uid, c.uid)
	var see := String(r["priv"]["profile"])
	if uid == c.uid or (see == "all" or (see == "friends" and bool(d["friend"]))) and not c.uid in (r["blocked"] as Array):
		d["full"] = true
		for k: String in ["created", "about", "likes", "stats", "ach"]:
			d[k] = r[k]
		d["friends"] = (r["friends"] as Array).size()
		d["groups"] = []
		for g: Dictionary in (store.tables["groups"] as Dictionary).values():
			if String(g["by"]) == uid and (String(g["access"]) != "invite" or uid == c.uid):
				d["groups"].append({"id": g["id"], "name": g["name"]})
	d["blocked"] = uid in (acc(c.uid)["blocked"] as Array)
	return {"p": d}

func _c_set(c: Conn, a: Dictionary) -> Dictionary:
	var r := acc(c.uid)
	if a.get("status") is String and String(a["status"]) in NetProto.STATUSES:
		var was := String(r["status"])
		if String(a["status"]) == "hidden" and was != "hidden":
			_tell_friends(c.uid, "friend_off")
		r["status"] = a["status"]
		if String(a["status"]) != "hidden":
			_tell_friends(c.uid, "friend_on" if was == "hidden" else "friend_state")
	if a.has("about"):
		r["about"] = NetFilter.line(a["about"], 160)
	if a.get("likes") is Array:
		r["likes"] = (a["likes"] as Array).filter(func(k: Variant) -> bool: return NetProto.LIKES.has(str(k))).slice(0, 4)
	if a.get("avatar") is Dictionary:
		r["avatar"] = clean_avatar(a["avatar"])
	if a.get("priv") is Dictionary:
		var p: Dictionary = r["priv"]
		for k: String in p:
			if a["priv"].has(k) and typeof(a["priv"][k]) == typeof(p[k]):
				if p[k] is String and not String(a["priv"][k]) in ["all", "friends", "none"]:
					continue
				p[k] = a["priv"][k]
	save_acc(c.uid)
	return {"me": me_of(c.uid)}

static func clean_avatar(v: Dictionary) -> Dictionary:
	return {"n": clampi(v["n"] if v.get("n") is int else 0, 0, NetAvatar.SHAPES - 1), "a": Color.from_string(str(v.get("a", "")), Color.WHITE).to_html(false),
		"b": Color.from_string(str(v.get("b", "")), Color.BLACK).to_html(false)}

func _c_rename(c: Conn, a: Dictionary) -> Dictionary:
	var r := acc(c.uid)
	var n := str(a.get("name", "")).strip_edges()
	var e := NetProto.name_error(n)
	if e == "" and not _name_free(n, c.uid):
		e = "name_taken"
	var wait := int(me_of(c.uid)["wait"])
	if e == "" and wait > 0:
		return err("rename_wait", {"wait": wait})
	if e != "":
		return err(e)
	var old := String(r["name"])
	if n == old:
		return {"me": me_of(c.uid)}
	names.erase(old.to_lower())
	names[n.to_lower()] = c.uid
	if n.to_lower() != old.to_lower():
		(r["old"] as Array).append({"name": old, "t": NetStore.now()})
	r["name"] = n
	r["named"] = NetStore.now()
	save_acc(c.uid)
	store.flush()
	_tell_friends(c.uid, "friend_state")
	return {"me": me_of(c.uid)}

func _c_activity(c: Conn, a: Dictionary) -> Dictionary:
	activity[c.uid] = {"k": str(a.get("k", "")).substr(0, 12)}
	_tell_friends(c.uid, "friend_state")
	return {}

# ------------------------------------------------------------------ friends
func _c_friends(c: Conn, _a: Dictionary) -> Dictionary:
	var r := acc(c.uid)
	var out := {"friends": [], "in": [], "out": [], "blocked": []}
	for f: String in r["friends"]:
		out["friends"].append(card(f, c.uid))
	for q: Dictionary in r["req_in"]:
		var d := card(String(q["id"]), c.uid)
		d["t"] = q["t"]
		out["in"].append(d)
	for o: String in r["req_out"]:
		out["out"].append(card(o, c.uid))
	for b: String in r["blocked"]:
		out["blocked"].append(card(b, c.uid))
	return out

func by_name_or_id(v: String) -> String:
	var q := v.strip_edges()
	if store.has("accounts", q.to_upper()):
		return q.to_upper()
	if q.is_valid_int() and store.has("accounts", "SM-" + q):
		return "SM-" + q
	return String(names.get(q.to_lower(), ""))

func _c_find(c: Conn, a: Dictionary) -> Dictionary:
	var q := str(a.get("q", "")).strip_edges().to_lower()
	var out := []
	if q.length() < 2:
		return {"list": out}
	var exact := by_name_or_id(q)
	if exact != "" and exact != c.uid:
		out.append(card(exact, c.uid))
	for n: String in names:
		if out.size() >= 20:
			break
		var id := String(names[n])
		if n.contains(q) and id != exact and id != c.uid and store.has("accounts", id) and String(acc(id)["priv"]["profile"]) == "all":
			out.append(card(id, c.uid))
	return {"list": out}

func _c_add(c: Conn, a: Dictionary) -> Dictionary:
	var uid := by_name_or_id(str(a.get("who", "")))
	if uid == "" or not store.has("accounts", uid):
		return err("no_player")
	if uid == c.uid:
		return err("self")
	var me := acc(c.uid)
	var he := acc(uid)
	if uid in (me["friends"] as Array):
		return err("friends_already")
	if c.uid in (he["blocked"] as Array):
		return err("blocked")
	for q: Dictionary in me["req_in"]:
		if String(q["id"]) == uid:                  # (both want it)
			return _c_answer(c, {"id": uid, "yes": true})
	if uid in (me["req_out"] as Array):
		return err("req_already")
	if not bool(he["priv"]["requests"]):
		return err("no_requests")
	if not allow("request", c.uid, int(limits["requests_hour"]), 3600) or (he["req_in"] as Array).size() > 200:
		return err("slow")
	(me["blocked"] as Array).erase(uid)
	(me["req_out"] as Array).append(uid)
	(he["req_in"] as Array).append({"id": c.uid, "t": NetStore.now()})
	save_acc(c.uid)
	save_acc(uid)
	note(uid, "request", card(c.uid, uid))
	return {"who": card(uid, c.uid)}

func _c_answer(c: Conn, a: Dictionary) -> Dictionary:
	var uid := str(a.get("id", ""))
	var me := acc(c.uid)
	var had := false
	for q: Dictionary in (me["req_in"] as Array).duplicate():
		if String(q["id"]) == uid:
			had = true
			(me["req_in"] as Array).erase(q)
	if not had or not store.has("accounts", uid):
		return err("no_player")
	var he := acc(uid)
	(he["req_out"] as Array).erase(c.uid)
	if bool(a.get("yes", false)):
		_befriend(c.uid, uid)
		note(uid, "accepted", card(c.uid, uid))
	save_acc(c.uid)
	save_acc(uid)
	return _c_friends(c, {})

func _befriend(x: String, y: String) -> void:
	for q: Array in [[x, y], [y, x]]:
		var a := acc(q[0])
		if not q[1] in (a["friends"] as Array):
			(a["friends"] as Array).append(q[1])
		(a["req_out"] as Array).erase(q[1])
		a["req_in"] = (a["req_in"] as Array).filter(func(r: Dictionary) -> bool: return String(r["id"]) != String(q[1]))
		save_acc(q[0])
		check_ach(q[0])

func _c_unfriend(c: Conn, a: Dictionary) -> Dictionary:
	var uid := str(a.get("id", ""))
	(acc(c.uid)["friends"] as Array).erase(uid)
	(acc(c.uid)["req_out"] as Array).erase(uid)
	if store.has("accounts", uid):
		(acc(uid)["friends"] as Array).erase(c.uid)
		acc(uid)["req_in"] = (acc(uid)["req_in"] as Array).filter(func(r: Dictionary) -> bool: return String(r["id"]) != c.uid)
		save_acc(uid)
		push(uid, "friends_changed")
	save_acc(c.uid)
	return _c_friends(c, {})

func _c_block(c: Conn, a: Dictionary) -> Dictionary:
	var uid := str(a.get("id", ""))
	if not store.has("accounts", uid) or uid == c.uid:
		return err("no_player")
	var me := acc(c.uid)
	(me["blocked"] as Array).erase(uid)
	if bool(a.get("on", true)):
		(me["blocked"] as Array).append(uid)
		me["req_in"] = (me["req_in"] as Array).filter(func(r: Dictionary) -> bool: return String(r["id"]) != uid)
		me["invites"] = (me["invites"] as Array).filter(func(r: Dictionary) -> bool: return String(r["from"]) != uid)
		_c_unfriend(c, {"id": uid})
	save_acc(c.uid)
	return _c_friends(c, {})

## complaints are kept for whoever runs the server: <data>/reports.jsonl
func _c_report(c: Conn, a: Dictionary) -> Dictionary:
	if not store.has("accounts", str(a.get("id", ""))):
		return err("no_player")
	if not allow("report", c.uid, 10, 3600):
		return err("slow")
	var p := store.dir + "/reports.jsonl"
	var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify({"t": NetStore.now(), "from": c.uid, "about": a["id"], "name": acc(str(a["id"]))["name"], "why": NetFilter.line(a.get("why", ""), 200), "text": str(a.get("text", "")).substr(0, 300)}))
	return {}

func met(x: String, y: String, gid: String) -> void:
	for q: Array in [[x, y], [y, x]]:
		var a := acc(q[0])
		if a.is_empty():
			continue
		a["recent"] = (a["recent"] as Array).filter(func(r: Dictionary) -> bool: return String(r["id"]) != String(q[1]))
		(a["recent"] as Array).push_front({"id": q[1], "t": NetStore.now(), "g": store.rec("groups", gid).get("name", "")})
		a["recent"] = (a["recent"] as Array).slice(0, 50)
		save_acc(q[0])

func _c_recent(c: Conn, _a: Dictionary) -> Dictionary:
	var out := []
	for r: Dictionary in acc(c.uid)["recent"]:
		if store.has("accounts", String(r["id"])) and not String(r["id"]) in (acc(c.uid)["blocked"] as Array):
			var d := card(String(r["id"]), c.uid)
			d["t"] = r["t"]
			d["gname"] = r["g"]
			out.append(d)
	return {"list": out}

# ------------------------------------------------------------------ private messages
static func dm_id(x: String, y: String) -> String:
	return x + "_" + y if x < y else y + "_" + x

func _c_dm(c: Conn, a: Dictionary) -> Dictionary:
	var uid := str(a.get("id", ""))
	var txt := NetFilter.line(a.get("text", ""), 300)
	if not store.has("accounts", uid) or txt == "":
		return err("no_player")
	var he := acc(uid)
	if c.uid in (he["blocked"] as Array) or uid in (acc(c.uid)["blocked"] as Array):
		return err("blocked")
	var who := String(he["priv"]["dm"])
	if who == "none" or (who == "friends" and not c.uid in (he["friends"] as Array)):
		return err("no_dm")
	if not allow("chat", c.uid, int(limits["chat_10s"]), 10):
		return err("slow")
	var id := dm_id(c.uid, uid)
	var d := store.rec("dms", id)
	if d.is_empty():
		d = {"l": [], "new": {}}
	var m := {"from": c.uid, "text": txt, "t": NetStore.now()}
	(d["l"] as Array).append(m)
	d["l"] = (d["l"] as Array).slice(-80)
	d["new"][uid] = int(d["new"].get(uid, 0)) + 1
	store.put("dms", id, d)
	stat(c.uid, "msgs", 1)
	var msg := m.duplicate()
	msg["who"] = card(c.uid, uid)
	push(uid, "dm", msg)
	return {"m": m}

## without id: who wrote and how much is unread; with id: the messages with one player
func _c_dms(c: Conn, a: Dictionary) -> Dictionary:
	if a.has("id"):
		var d := store.rec("dms", dm_id(c.uid, str(a["id"])))
		if d.is_empty():
			return {"l": []}
		if int(d["new"].get(c.uid, 0)) > 0:
			d["new"].erase(c.uid)
			store.touch("dms", dm_id(c.uid, str(a["id"])))
		return {"l": d["l"]}
	var out := {}
	for f: String in acc(c.uid)["friends"]:
		var q := store.rec("dms", dm_id(c.uid, f))
		if not q.is_empty() and int(q["new"].get(c.uid, 0)) > 0:
			out[f] = int(q["new"][c.uid])
	return {"new": out}
