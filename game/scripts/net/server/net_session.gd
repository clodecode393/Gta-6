class_name NetSession
extends RefCounted
## One shared world while somebody is in it. The server decides who is at the wheel of which car, what stands in the
## world, what is in the common purse, what the clock says, who won; it checks where the players say they are and passes
## it on to those who are near. The driving itself is worked out by the game of whoever drives.

const COMMANDS := ["w_ready", "w_chat", "w_drive", "w_undrive", "w_sit", "w_unsit", "w_look", "w_place", "w_remove", "w_upgrade", "w_fund", "w_race", "w_hit", "w_died", "w_wreck", "w_list"]
const GRACE := 90.0           # a lost connection keeps its place this long
const CARS_MAX := 80
const SKIES := ["clear", "clear", "clear", "cloudy", "cloudy", "rain", "fog", "storm"]

var s: NetServer
var gid := ""
var g: Dictionary
var w: Dictionary             # what is saved: see new_world()
var players := {}             # uid → {slot, conn, lost, t0, ready, raw, st, look, km, …}
var race := {}
var empty_t := 0.0
var _t := 0.0
var _send_t := 0.0
var _slow_t := 0.0
var _clock_t := 0.0
var _save_t := 0.0
var _money_t := 0.0
var _n := 0
var _dirty := false

static func new_world() -> Dictionary:
	return {"h": 9.0, "day": 1, "sky": "clear", "sky_h": 3.0, "fund": 0, "objs": {}, "cars": {}, "next": 1, "tasks": [], "done": 0, "km": 0.0, "earned": 0, "secs": 0, "saved": 0}

func _init(server: NetServer, id: String) -> void:
	s = server
	gid = id
	g = s.store.rec("groups", id)
	w = s.store.rec("worlds", id)
	if w.is_empty():
		w = new_world()
		s.store.put("worlds", id, w)
	elif int(w["secs"]) > 0:
		keep(s, gid, "авто")
	for v: Dictionary in (w["cars"] as Dictionary).values():
		v["drv"] = ""
		v["seats"] = {}

static func ms() -> int:
	return Time.get_ticks_msec() & 0x7fffffff

# ------------------------------------------------------------------ in and out
func enter(c: NetServer.Conn, again: bool) -> Dictionary:
	var uid := c.uid
	empty_t = 0.0
	var back := players.has(uid)
	if back:
		var old: NetServer.Conn = players[uid]["conn"]
		if old != null and old != c:
			old.sess = null
			s.send(old, {"e": "out", "d": {"why": "elsewhere"}})
		if not again:
			_free_seats(uid)        # (the game was started anew: nobody sits in the car any more)
			players[uid]["ready"] = false
			players[uid]["raw"] = PackedByteArray()
	else:
		var used := players.values().map(func(p: Dictionary) -> int: return p["slot"])
		var slot := 0
		while slot in used:
			slot += 1
		players[uid] = {"slot": slot, "t0": NetStore.now(), "ready": false, "raw": PackedByteArray(), "st": {}, "look": {}, "km": 0.0, "at": 0, "odd": 0, "jump": 0, "hurt": [0, 0.0]}
		for o: String in players:
			if o != uid:
				s.met(uid, o, gid)
		s.stat(uid, "sessions", 1)
	players[uid]["conn"] = c
	players[uid]["lost"] = 0.0
	c.sess = self
	if back:
		_all("p_back", {"id": uid}, uid)
	return {"slot": players[uid]["slot"], "ms": ms(), "world": public(), "players": list(uid), "again": back and again, "race": race_public()}

func public() -> Dictionary:
	return {"h": w["h"], "day": w["day"], "sky": w["sky"], "fund": w["fund"], "objs": w["objs"], "cars": w["cars"], "tasks": w["tasks"], "done": w["done"], "opts": g["opts"], "mode": g["mode"], "earned": w["earned"]}

func list(viewer: String) -> Array:
	var out := []
	for uid: String in players:
		var d := s.card(uid, viewer)
		var p: Dictionary = players[uid]
		d["slot"] = p["slot"]
		d["look"] = p["look"]
		d["lost"] = p["conn"] == null
		d["role"] = (g["members"] as Dictionary).get(uid, {}).get("role", "member")
		d["status"] = "group"
		out.append(d)
	return out

## the game has built its world and stands in it
func _w_ready(uid: String, a: Dictionary) -> Dictionary:
	players[uid]["ready"] = true
	players[uid]["look"] = _clean_look(a.get("look"))
	var d := {}
	for q: Dictionary in list(""):
		if String(q["id"]) == uid:
			d = q
	_all("p_in", d, uid)
	return {"players": list(uid), "world": public(), "ms": ms()}

func _w_look(uid: String, a: Dictionary) -> Dictionary:
	players[uid]["look"] = _clean_look(a.get("look"))
	_all("p_look", {"id": uid, "look": players[uid]["look"]}, uid)
	return {}

static func _clean_look(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in ["body", "hair", "skin", "hair_color", "shirt", "pants", "shoes", "hat", "hat_color", "sleeves", "legs", "height"]:
			if (v as Dictionary).has(k):
				out[k] = str(v[k]).substr(0, 16) if v[k] is String else (clampf(float(v[k]), 0.0, 5.0) if v[k] is int or v[k] is float else bool(v[k]))
	return out

func _w_list(uid: String, _a: Dictionary) -> Dictionary:
	return {"players": list(uid)}

## the connection broke: the place is kept for a while
func lost(c: NetServer.Conn) -> void:
	if players.has(c.uid) and players[c.uid]["conn"] == c:
		players[c.uid]["conn"] = null
		players[c.uid]["lost"] = 0.0
		_all("p_lost", {"id": c.uid})

func leave(uid: String, why := "") -> void:
	if not players.has(uid):
		return
	var p: Dictionary = players[uid]
	_free_seats(uid)
	if p["conn"] != null:
		(p["conn"] as NetServer.Conn).sess = null
		if why != "":
			s.send(p["conn"], {"e": "out", "d": {"why": why}})
	players.erase(uid)
	var secs := NetStore.now() - int(p["t0"])
	if (g["members"] as Dictionary).has(uid):
		g["members"][uid]["secs"] = int(g["members"][uid].get("secs", 0)) + secs
		g["members"][uid]["last"] = NetStore.now()
	g["played"] = int(g["played"]) + secs
	w["secs"] = int(w["secs"]) + secs
	s.store.touch("groups", gid)
	var a := s.acc(uid)
	if not a.is_empty():
		(a["sess"] as Array).push_front({"g": gid, "gname": g["name"], "t": p["t0"], "secs": secs, "km": snappedf(float(p["km"]), 0.1)})
		a["sess"] = (a["sess"] as Array).slice(0, 30)
		s.stat(uid, "secs", secs)
	if (race.get("in", {}) as Dictionary).has(uid):
		(race["in"] as Dictionary).erase(uid)
	_dirty = true
	_all("p_out", {"id": uid, "name": a.get("name", "")})
	if players.is_empty():
		save()

func throw_out(uid: String, why: String) -> void:
	leave(uid, why)

func opts_changed() -> void:
	_all("opts", {"opts": g["opts"], "mode": g["mode"], "name": g["name"]})

## after a save was loaded: everybody gets the whole world again
func reload() -> void:
	w = s.store.rec("worlds", gid)
	for v: Dictionary in (w["cars"] as Dictionary).values():
		v["drv"] = ""
		v["seats"] = {}
	race = {}
	_all("world", public())

func _all(e: String, d: Dictionary, except := "") -> void:
	var txt := JSON.stringify({"e": e, "d": d})
	for uid: String in players:
		var c: NetServer.Conn = players[uid]["conn"]
		if uid != except and c != null and c.ws != null and c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			c.ws.send_text(txt)

# ------------------------------------------------------------------ the clockwork
func tick(delta: float) -> void:
	_t += delta
	if players.is_empty():
		empty_t += delta
		return
	for uid: String in players.keys():
		if players[uid]["conn"] == null:
			players[uid]["lost"] = float(players[uid]["lost"]) + delta
			if float(players[uid]["lost"]) > GRACE:
				leave(uid)
	var dh := delta * 24.0 / Game.DAY_LENGTH_SEC
	w["h"] = float(w["h"]) + dh
	if float(w["h"]) >= 24.0:
		w["h"] = float(w["h"]) - 24.0
		w["day"] = int(w["day"]) + 1
	w["sky_h"] = float(w["sky_h"]) - dh
	if float(w["sky_h"]) <= 0.0:
		w["sky_h"] = randf_range(2.0, 5.0)
		w["sky"] = SKIES[randi() % SKIES.size()]
		_clock_t = 99.0
	_clock_t += delta
	if _clock_t > 8.0:
		_clock_t = 0.0
		_all("clock", {"h": w["h"], "day": w["day"], "sky": w["sky"]})
	_send_t += delta
	if _send_t >= 1.0 / NetProto.HZ:
		_send_t = fmod(_send_t, 1.0 / NetProto.HZ)
		_send()
	_race_tick(delta)
	_slow_t += delta
	if _slow_t >= 1.0:
		_tasks(_slow_t)
		_slow_t = 0.0
	_money_t += delta
	if _money_t >= 60.0:
		_money_t = 0.0
		_income()
	_save_t += delta
	if _save_t > (3.0 if _dirty else 20.0):
		_save_t = 0.0
		save()

func save() -> void:
	_dirty = false
	w["saved"] = NetStore.now()
	s.store.touch("worlds", gid)

func _send() -> void:
	_n += 1
	var far_too := _n % int(NetProto.HZ) == 0
	var t := ms()
	for uid: String in players:
		var me: Dictionary = players[uid]
		var c: NetServer.Conn = me["conn"]
		if c == null or c.ws == null or not bool(me["ready"]) or c.ws.get_current_outbound_buffered_amount() > 200000:
			continue
		var b := StreamPeerBuffer.new()
		b.put_u8(NetProto.P_WORLD)
		b.put_u32(t)
		b.put_u8(0)
		var n := 0
		var here: Vector3 = (me["st"] as Dictionary).get("pos", Vector3.ZERO)
		for o: String in players:
			var p: Dictionary = players[o]
			if o == uid or (p["raw"] as PackedByteArray).is_empty():
				continue
			var st: Dictionary = p["st"]
			var near := here.distance_squared_to(st["pos"]) < pow(NetProto.NEAR * (4.0 if (st["pos"] as Vector3).y > 80.0 else 1.0), 2.0)
			# (whoever stands still or is far away is mentioned once a second)
			if not far_too and (not near or int(p["same"]) > 6):
				continue
			b.put_u8(int(p["slot"]))
			b.put_u8((p["raw"] as PackedByteArray).size())
			b.put_data(p["raw"])
			n += 1
		if n > 0:
			var out := b.data_array
			out[5] = n
			c.ws.send(out, WebSocketPeer.WRITE_MODE_BINARY)

# ------------------------------------------------------------------ packets of the players
func packet(c: NetServer.Conn, p: PackedByteArray) -> void:
	if p.size() < 5 or p.size() > 120 or not players.has(c.uid):
		c.bad += 1
		return
	match p[0]:
		NetProto.P_PING:
			var b := StreamPeerBuffer.new()
			b.put_u8(NetProto.P_PING)
			b.put_data(p.slice(1, 5))
			b.put_u32(ms())
			c.ws.send(b.data_array, WebSocketPeer.WRITE_MODE_BINARY)
		NetProto.P_STATE:
			_state(c, p)
		NetProto.P_FX:
			_fx(c, p)
		_:
			c.bad += 1

func _state(c: NetServer.Conn, p: PackedByteArray) -> void:
	var uid := c.uid
	var pl: Dictionary = players[uid]
	var b := StreamPeerBuffer.new()
	b.data_array = p.slice(5)
	var st := NetProto.unpack(b)
	if not NetProto.sane(st) or not bool(pl["ready"]):
		c.bad += 1
		return
	var t := ms()
	var fl := int(st["flags"])
	var old: Dictionary = pl["st"]
	if not old.is_empty():
		var d := (old["pos"] as Vector3).distance_to(st["pos"])
		var dt := maxf((t - int(pl["at"])) / 1000.0, 0.03)
		if d > 40.0 and d / dt > 420.0 and not fl & NetProto.F_JUMPED:
			# faster than anything in the game: not believed, unless it goes on from there
			pl["odd"] = int(pl["odd"]) + 1
			if int(pl["odd"]) < 8:
				return
		elif fl & NetProto.F_JUMPED:
			if bool(g["opts"]["pvp"]) and t - int(pl["jump"]) < 3000 and d > 60.0:
				return                 # (no hopping about in a fight)
			pl["jump"] = t
		elif fl & NetProto.F_DRIVE:
			pl["km"] = float(pl["km"]) + d * 0.001
			w["km"] = float(w["km"]) + d * 0.001
			pl["km_new"] = float(pl.get("km_new", 0.0)) + d * 0.001
			if float(pl["km_new"]) >= 1.0:
				s.stat(uid, "km", int(pl["km_new"]))
				pl["km_new"] = fmod(float(pl["km_new"]), 1.0)
		pl["odd"] = 0
	if fl & (NetProto.F_DRIVE | NetProto.F_SIT):
		var v: Dictionary = (w["cars"] as Dictionary).get(str(st["vid"]), {})
		var mine: bool = not v.is_empty() and (String(v["drv"]) == uid if fl & NetProto.F_DRIVE else uid in (v["seats"] as Dictionary).values())
		if not mine:
			return                     # (somebody else's car: only the one the server gave it to moves it)
		if fl & NetProto.F_DRIVE:
			v["p"] = [snappedf(st["pos"].x, 0.01), snappedf(st["pos"].y, 0.01), snappedf(st["pos"].z, 0.01)]
			var q: Quaternion = st["q"]
			v["q"] = [snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)]
	var raw := p.slice(5)
	pl["same"] = int(pl.get("same", 0)) + 1 if raw == pl["raw"] else 0
	pl["raw"] = raw
	pl["st"] = st
	pl["at"] = t

## a shot, a blow, an explosion: seen and heard by the others
func _fx(c: NetServer.Conn, p: PackedByteArray) -> void:
	if p.size() != 14:
		c.bad += 1
		return
	var b := StreamPeerBuffer.new()
	b.data_array = p.slice(2)
	var at := Vector3(b.get_float(), b.get_float(), b.get_float())
	var here: Vector3 = (players[c.uid]["st"] as Dictionary).get("pos", Vector3.INF)
	if not at.is_finite() or here.distance_to(at) > 800.0:
		return
	var out := p.duplicate()
	out.insert(1, int(players[c.uid]["slot"]))
	for uid: String in players:
		var q: NetServer.Conn = players[uid]["conn"]
		if uid != c.uid and q != null and bool(players[uid]["ready"]) and here.distance_to((players[uid]["st"] as Dictionary).get("pos", Vector3.INF)) < 500.0:
			q.ws.send(out, WebSocketPeer.WRITE_MODE_BINARY)

# ------------------------------------------------------------------ chat
func _w_chat(uid: String, a: Dictionary) -> Dictionary:
	var txt := NetFilter.line(a.get("text", ""), 200)
	if txt == "":
		return NetServer.err("empty")
	if not NetProto.may(_role(uid), "chat"):
		return NetServer.err("rights")
	if not s.allow("chat", uid, int(s.limits["chat_10s"]), 10):
		return NetServer.err("slow")
	s.stat(uid, "msgs", 1)
	var d := {"id": uid, "name": s.acc(uid)["name"], "avatar": s.acc(uid)["avatar"], "text": txt, "t": NetStore.now()}
	for o: String in players:
		if players[o]["conn"] != null and not uid in (s.acc(o)["blocked"] as Array):
			s.send(players[o]["conn"], {"e": "chat", "d": d})
	return {}

func _role(uid: String) -> String:
	return String((g["members"] as Dictionary).get(uid, {}).get("role", "watcher"))

func _pos(uid: String) -> Vector3:
	return (players[uid]["st"] as Dictionary).get("pos", Vector3.INF)

# ------------------------------------------------------------------ vehicles
func _free_seats(uid: String) -> void:
	for id: String in w["cars"]:
		var v: Dictionary = w["cars"][id]
		if String(v["drv"]) == uid:
			v["drv"] = ""
			v["t"] = NetStore.now()
			_all("car", {"id": id, "drv": "", "p": v["p"], "q": v["q"]})
		for n in (v["seats"] as Dictionary).keys():
			if String(v["seats"][n]) == uid:
				(v["seats"] as Dictionary).erase(n)
				_all("car", {"id": id, "seats": v["seats"]})

## to the wheel: of a shared vehicle (id), or of one that so far only this player's game knows (it becomes a shared one)
func _w_drive(uid: String, a: Dictionary) -> Dictionary:
	if not NetProto.may(_role(uid), "drive"):
		return NetServer.err("rights")
	var cars: Dictionary = w["cars"]
	var id := str(a.get("id", ""))
	if id != "":
		if not cars.has(id):
			return NetServer.err("bad")
		var v: Dictionary = cars[id]
		if String(v["drv"]) != "" and String(v["drv"]) != uid:
			return NetServer.err("taken")
		if _pos(uid).distance_to(Vector3(v["p"][0], v["p"][1], v["p"][2])) > 30.0:
			return NetServer.err("far")
		_free_seats(uid)
		v["drv"] = uid
		v["t"] = NetStore.now()
		_all("car", {"id": id, "drv": uid}, uid)
		return {"id": id}
	var m := str(a.get("m", ""))
	var p: Variant = a.get("p")
	var q: Variant = a.get("q")
	if m == "" or m.length() > 60 or not p is Array or (p as Array).size() != 3 or not q is Array or (q as Array).size() != 4 \
			or not ((p as Array) + (q as Array)).all(func(n: Variant) -> bool: return (n is int or n is float) and absf(n) < 100000.0):
		return NetServer.err("bad")
	var up: Dictionary = a["up"] if a.get("up") is Dictionary else {}
	var own: Dictionary = a["own"] if a.get("own") is Dictionary else {}
	if JSON.stringify(up).length() > 4000 or JSON.stringify(own).length() > 12000 or not s.allow("cars", uid, 40, 60):
		return NetServer.err("slow")
	_free_seats(uid)
	while cars.size() >= CARS_MAX:
		var oldest := ""
		for k: String in cars:
			if String(cars[k]["drv"]) == "" and (cars[k]["seats"] as Dictionary).is_empty() and (oldest == "" or int(cars[k]["t"]) < int(cars[oldest]["t"])):
				oldest = k
		if oldest == "":
			return NetServer.err("limit")
		_drop_car(oldest)
	id = str(int(w["next"]))
	w["next"] = int(w["next"]) + 1
	cars[id] = {"m": m, "c1": str(a.get("c1", "ffffff")).substr(0, 8), "c2": str(a.get("c2", "ffffff")).substr(0, 8), "up": up, "own": own, "by": uid, "drv": uid,
		"seats": {}, "p": p, "q": q, "t": NetStore.now(), "n": clampi(int(a.get("n", 4)), 1, 60), "mine": bool(a.get("mine", false))}
	var d: Dictionary = (cars[id] as Dictionary).duplicate()
	d["id"] = id
	_all("car_new", d, uid)
	return {"id": id}

func _drop_car(id: String, boom := false) -> void:
	(w["cars"] as Dictionary).erase(id)
	_all("car_gone", {"id": id, "boom": boom})

func _w_undrive(uid: String, a: Dictionary) -> Dictionary:
	_free_seats(uid)
	var id := str(a.get("gone", ""))      # (its driver put it into the garage)
	if id != "" and (w["cars"] as Dictionary).has(id) and String(w["cars"][id]["by"]) == uid:
		_drop_car(id)
	return {}

func _w_wreck(uid: String, a: Dictionary) -> Dictionary:
	var id := str(a.get("id", ""))
	if (w["cars"] as Dictionary).has(id) and (String(w["cars"][id]["drv"]) in [uid, ""]):
		_drop_car(id, true)
	return {}

func _w_sit(uid: String, a: Dictionary) -> Dictionary:
	var id := str(a.get("id", ""))
	if not (w["cars"] as Dictionary).has(id):
		return NetServer.err("bad")
	var v: Dictionary = w["cars"][id]
	var vp: Vector3 = _pos(String(v["drv"])) if String(v["drv"]) != "" and players.has(String(v["drv"])) else Vector3(v["p"][0], v["p"][1], v["p"][2])
	if _pos(uid).distance_to(vp) > 30.0:
		return NetServer.err("far")
	_free_seats(uid)
	for n in range(1, int(v["n"])):
		if not (v["seats"] as Dictionary).has(str(n)):
			v["seats"][str(n)] = uid
			_all("car", {"id": id, "seats": v["seats"]})
			return {"id": id, "seat": n}
	return NetServer.err("taken")

func _w_unsit(uid: String, _a: Dictionary) -> Dictionary:
	_free_seats(uid)
	return {}

# ------------------------------------------------------------------ what stands in the shared world
func _w_place(uid: String, a: Dictionary) -> Dictionary:
	var k := str(a.get("k", ""))
	if not NetProto.BUILD.has(k):
		return NetServer.err("bad")
	var biz := (NetProto.BUILD[k] as Array).size() > 3
	if not bool(g["opts"]["build"]) or not NetProto.may(_role(uid), "biz" if biz else "build") or (biz and not bool(g["opts"]["biz"])):
		return NetServer.err("rights")
	var p := Vector3(float(a.get("x", 0)), float(a.get("y", 0)), float(a.get("z", 0)))
	if not p.is_finite() or _pos(uid).distance_to(p) > 40.0:
		return NetServer.err("far")
	if (w["objs"] as Dictionary).size() >= NetProto.BUILD_MAX or not s.allow("build", uid, 60, 60):
		return NetServer.err("limit")
	var cost := int((NetProto.BUILD[k] as Array)[1])
	if int(w["fund"]) < cost:
		return NetServer.err("money", {"need": cost, "have": w["fund"]})
	for o: Dictionary in (w["objs"] as Dictionary).values():
		if Vector3(o["p"][0], o["p"][1], o["p"][2]).distance_to(p) < 0.3 + (3.0 if biz else 0.0):
			return NetServer.err("taken")
	_fund(-cost)
	var id := str(int(w["next"]))
	w["next"] = int(w["next"]) + 1
	w["objs"][id] = {"k": k, "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "r": snappedf(float(a.get("r", 0)), 0.001), "by": uid, "l": 1, "t": NetStore.now()}
	var d: Dictionary = (w["objs"][id] as Dictionary).duplicate()
	d["id"] = id
	_all("obj", d)
	_dirty = true
	s.stat(uid, "built", 1)
	return {"id": id}

func _w_remove(uid: String, a: Dictionary) -> Dictionary:
	var id := str(a.get("id", ""))
	if not (w["objs"] as Dictionary).has(id):
		return NetServer.err("bad")
	var o: Dictionary = w["objs"][id]
	if String(o["by"]) != uid and not NetProto.may(_role(uid), "world"):
		return NetServer.err("rights")
	(w["objs"] as Dictionary).erase(id)
	_fund(int(float((NetProto.BUILD[o["k"]] as Array)[1]) * 0.5))
	_all("obj_gone", {"id": id})
	return {}

func _w_upgrade(uid: String, a: Dictionary) -> Dictionary:
	var id := str(a.get("id", ""))
	if not NetProto.may(_role(uid), "biz") or not bool(g["opts"]["biz"]):
		return NetServer.err("rights")
	var o: Dictionary = (w["objs"] as Dictionary).get(id, {})
	if o.is_empty() or (NetProto.BUILD[o["k"]] as Array).size() < 4:
		return NetServer.err("bad")
	if int(o["l"]) >= NetProto.BIZ_LEVELS:
		return NetServer.err("limit")
	var cost := NetProto.upgrade_price(String(o["k"]), int(o["l"]))
	if int(w["fund"]) < cost:
		return NetServer.err("money", {"need": cost, "have": w["fund"]})
	_fund(-cost)
	o["l"] = int(o["l"]) + 1
	var d := o.duplicate()
	d["id"] = id
	_all("obj", d)
	return {}

func _fund(sum: int) -> void:
	w["fund"] = clampi(int(w["fund"]) + sum, 0, 2_000_000_000)
	_dirty = true
	_all("fund", {"fund": w["fund"], "d": sum})

## money from a player's pocket into the common purse
func _w_fund(uid: String, a: Dictionary) -> Dictionary:
	var sum := int(a.get("sum", 0))
	if sum < 1 or sum > 5_000_000 or not s.allow("fund", uid, 20, 60):
		return NetServer.err("limit")
	_fund(sum)
	_say("%s кладёт в общую кассу $%s", [s.acc(uid)["name"], Life.fmt(sum)])
	return {}

func _income() -> void:
	var sum := 0
	for o: Dictionary in (w["objs"] as Dictionary).values():
		sum += NetProto.income(String(o["k"]), int(o["l"]))
	if sum > 0:
		sum = int(sum * (1.0 + 0.1 * (players.size() - 1)))      # (more people about, more guests)
		w["earned"] = int(w["earned"]) + sum
		_fund(sum)

func _say(txt: String, args: Array) -> void:
	_all("say", {"text": txt, "a": args})

# ------------------------------------------------------------------ tasks for the whole group
static var _points: Array = []

static func points() -> Array:
	if _points.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/net_points.json"))
		_points = d if d is Array else [[-1500.0, 5.0, 300.0]]
	return _points

func _new_task() -> Dictionary:
	var have := (w["tasks"] as Array).map(func(t: Dictionary) -> String: return t["k"])
	var kinds := ["km", "tour", "meet"].filter(func(k: String) -> bool: return not k in have)
	if kinds.is_empty():
		return {}
	var k: String = kinds[randi() % kinds.size()]
	var id := int(w["next"])
	w["next"] = id + 1
	match k:
		"km":
			var n := 10 + 5 * (randi() % 7)
			return {"id": id, "k": k, "goal": n, "have": 0.0, "from": w["km"], "pay": n * 400}
		"tour":
			var l := []
			for i in 4:
				l.append(points()[randi() % points().size()])
			return {"id": id, "k": k, "goal": 4, "have": 0, "at": l, "pay": 9000}
	return {"id": id, "k": k, "goal": 2, "have": 0, "at": [points()[randi() % points().size()]], "pay": 6000}

func _tasks(_dt: float) -> void:
	var l: Array = w["tasks"]
	var changed := false
	while l.size() < 3:
		var n := _new_task()
		if n.is_empty():
			break
		l.append(n)
		changed = true
	for t: Dictionary in l.duplicate():
		match String(t["k"]):
			"km":
				var h := snappedf(float(w["km"]) - float(t["from"]), 0.1)
				changed = changed or absf(h - float(t["have"])) >= 0.5
				if absf(h - float(t["have"])) >= 0.5 or h >= float(t["goal"]):
					t["have"] = h
			"tour":
				for uid: String in players:
					for q: Array in (t["at"] as Array).duplicate():
						if Vector2(_pos(uid).x, _pos(uid).z).distance_to(Vector2(q[0], q[2])) < 22.0:
							(t["at"] as Array).erase(q)
							t["have"] = int(t["have"]) + 1
							changed = true
			"meet":
				var need := maxi(2, players.size())
				var here := 0
				for uid2: String in players:
					here += 1 if Vector2(_pos(uid2).x, _pos(uid2).z).distance_to(Vector2(t["at"][0][0], t["at"][0][2])) < 28.0 else 0
				changed = changed or here != int(t["have"]) or need != int(t["goal"])
				t["have"] = here
				t["goal"] = need
		if float(t["have"]) >= float(t["goal"]):
			l.erase(t)
			changed = true
			w["done"] = int(w["done"]) + 1
			_fund(int(t["pay"]))
			for uid3: String in players:
				s.stat(uid3, "tasks", 1)
			_all("task_done", {"k": t["k"], "pay": t["pay"], "each": int(int(t["pay"]) * 0.5)})
	if changed:
		_dirty = true
		_all("tasks", {"tasks": l, "done": w["done"]})

# ------------------------------------------------------------------ a race to a point on the map
func race_public() -> Dictionary:
	if race.is_empty():
		return {}
	return {"to": race["to"], "by": race["by"], "left": race["left"], "on": race["on"], "in": (race["in"] as Dictionary).keys(), "done": race["done"]}

func _w_race(uid: String, a: Dictionary) -> Dictionary:
	if not race.is_empty():
		if bool(a.get("stop", false)) and (String(race["by"]) == uid or NetProto.may(_role(uid), "world")):
			race = {}
			_all("race", {})
			return {}
		return NetServer.err("busy")
	var to := Vector3(float(a.get("x", 0)), float(a.get("y", 0)), float(a.get("z", 0)))
	if not to.is_finite() or Vector2(to.x, to.z).distance_to(Vector2(_pos(uid).x, _pos(uid).z)) < 150.0:
		return NetServer.err("bad")
	var who := {}
	for o: String in players:
		if players[o]["conn"] != null and _pos(o).distance_to(_pos(uid)) < 150.0:
			who[o] = [_pos(o).x, _pos(o).z]
	race = {"to": [to.x, to.y, to.z], "by": uid, "left": 10.0, "on": false, "in": who, "done": [], "t": 0.0, "n": who.size()}
	_all("race", race_public())
	return {}

func _race_tick(delta: float) -> void:
	if race.is_empty():
		return
	var who: Dictionary = race["in"]
	if not bool(race["on"]):
		race["left"] = float(race["left"]) - delta
		if float(race["left"]) <= 0.0:
			for o: String in who.keys():
				# whoever crept forward during the countdown is out
				if Vector2(_pos(o).x, _pos(o).z).distance_to(Vector2(who[o][0], who[o][1])) > 25.0:
					who.erase(o)
					s.push(o, "race_out", {})
			race["on"] = true
			_all("race", race_public())
		return
	race["t"] = float(race["t"]) + delta
	for o2: String in who.keys():
		if Vector2(_pos(o2).x, _pos(o2).z).distance_to(Vector2(race["to"][0], race["to"][2])) < 18.0:
			who.erase(o2)
			var place := (race["done"] as Array).size() + 1
			var prize := int(1500.0 * int(race["n"]) / place) if int(race["n"]) > 1 else 0
			(race["done"] as Array).append({"id": o2, "name": s.acc(o2)["name"], "t": snappedf(float(race["t"]), 0.01), "prize": prize})
			s.stat(o2, "races", 1)
			if place == 1 and int(race["n"]) > 1:
				s.stat(o2, "wins", 1)
			_all("race", race_public())
	if who.is_empty() or float(race["t"]) > 900.0:
		_all("race_end", {"done": race["done"]})
		race = {}

# ------------------------------------------------------------------ fights (only where the group allows them)
func _w_hit(uid: String, a: Dictionary) -> Dictionary:
	var to := str(a.get("id", ""))
	if not bool(g["opts"]["pvp"]) or not players.has(to) or to == uid or players[to]["conn"] == null:
		return NetServer.err("rights")
	var gun := str(a.get("gun", "fists"))
	var d: Dictionary = Weapons.DATA.get(gun, Weapons.DATA["fists"])
	var reach := float(d.get("range", 60.0)) + 12.0
	if _pos(uid).distance_to(_pos(to)) > reach:
		return NetServer.err("far")
	# no more damage a second than the strongest weapon can do
	var h: Array = players[uid]["hurt"]
	var now := ms()
	if now - int(h[0]) > 1000:
		h[0] = now
		h[1] = 0.0
	var dmg := clampf(float(a.get("dmg", 0)), 0.0, 170.0)
	if float(h[1]) + dmg > 600.0:
		return NetServer.err("slow")
	h[1] = float(h[1]) + dmg
	s.send(players[to]["conn"], {"e": "hit", "d": {"by": uid, "dmg": dmg}})
	return {}

func _w_died(uid: String, a: Dictionary) -> Dictionary:
	var by := str(a.get("by", ""))
	if s.allow("died", uid, 20, 60):
		if players.has(by) and by != uid:
			_say("%s побеждает игрока %s", [s.acc(by)["name"], s.acc(uid)["name"]])
		else:
			_say("%s погибает", [s.acc(uid)["name"]])
	return {}

# ------------------------------------------------------------------ saves of the shared world
static func _dir(srv: NetServer, id: String) -> String:
	return srv.store.dir + "/world_saves/" + id

static func saves(srv: NetServer, id: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(_dir(srv, id)):
		if f.ends_with(".json"):
			var d := NetStore.parse(FileAccess.get_file_as_string(_dir(srv, id) + "/" + f))
			if not d.is_empty():
				out.append({"f": f, "t": int(d["saved"]), "tag": d.get("tag", ""), "objs": (d["objs"] as Dictionary).size(), "fund": d["fund"], "day": d["day"]})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x["f"]) > String(y["f"]))
	return out

static func keep(srv: NetServer, id: String, tag: String) -> void:
	var d := srv.store.rec("worlds", id)
	if d.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_dir(srv, id))
	d = d.duplicate(true)
	d["tag"] = tag
	d["saved"] = NetStore.now()
	srv.store._write("%s/%012d_%04d.json" % [_dir(srv, id), NetStore.now(), randi() % 10000], d)
	var all := saves(srv, id)
	while all.size() > 12:
		DirAccess.remove_absolute(_dir(srv, id) + "/" + String(all.pop_back()["f"]))

static func load_save(srv: NetServer, id: String, f: String) -> Dictionary:
	for q: Dictionary in saves(srv, id):
		if String(q["f"]) == f:
			var d := NetStore.parse(FileAccess.get_file_as_string(_dir(srv, id) + "/" + f))
			NetStore.up("worlds", d)
			d.erase("tag")
			return d
	return {}
