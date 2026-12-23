class_name NetWorld
extends Node3D
## The shared part of our world while we play in a group: the other players, the vehicles everybody sees, what the group
## has built, the common clock and weather. Our own figure and the car we drive are worked out here as always and told to
## the server 15 times a second; everything of the others comes from the server.

const SEE_CARS := 420.0

var world: GameWorld
var slot := 0
var puppets := {}              # uid → NetPuppet
var by_slot := {}
var cars := {}                 # id → record of the server
var nodes := {}                # id → Vehicle (ours, or a stand-in)
var objs := {}                 # id → record
var build: NetBuild
var hud: NetHud
var tasks: Array = []
var done := 0
var fund := 0
var earned := 0
var opts := {}
var mode := "free"
var race := {}
var my_car := ""               # id of the shared vehicle we drive
var ride: NetRide = null
var last_hit_by := ""
var ready_done := false
var stats := {"sent": 0, "got": 0, "late": 0}
var _car_v: Vehicle = null     # what we sat in at the last look
var _asking := false
var _off := 0.0                # server clock − ours (ms)
var _off_n := 0
var _send_t := 0.0
var _slow_t := 0.0
var _save_t := 0.0
var _still := 0
var _last_pos := Vector3.INF
var _last_raw := PackedByteArray()
var _dead_told := false
var _look := {}
var _hits := {}                # player → damage not reported yet
var _fx_t := 0.0
var _hud_ping := 0

func setup(w: GameWorld, r: Dictionary) -> void:
	world = w
	name = "Net"
	slot = int(r["slot"])
	build = NetBuild.new()
	build.name = "Build"
	add_child(build)
	build.setup(self)
	hud = NetHud.new()
	add_child(hud)
	hud.setup(self)
	_clock_is(int(r["ms"]), 0)
	Net.world = self
	world.player.died.connect(_on_died)
	_ready_there()

func _ready_there() -> void:
	_look = NetPuppet.look_of(world.player)
	var r := await Net.ask("w_ready", {"look": _look})
	if not is_inside_tree() or r.has("err"):
		return
	_clock_is(int(r["ms"]), Net.ping)
	take(r["world"])
	people(r["players"])
	ready_done = true

## the connection was gone for a while and is back
func back(r: Dictionary) -> void:
	_off_n = 0
	_clock_is(int(r["ms"]), Net.ping)
	if not bool(r.get("again", false)):      # (the place had been given up: everything anew)
		my_car = ""
		_car_v = null
		if ride != null:
			leave_seat()
	_ready_there()
	hud.line("", "Соединение восстановлено", UIStyle.MONEY)

func lost() -> void:
	hud.line("", "Связь с сервером пропала. Восстанавливаю…", Color(1.0, 0.6, 0.4))

func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null

# ------------------------------------------------------------------ the server's news
func take(d: Dictionary) -> void:
	fund = int(d["fund"])
	earned = int(d.get("earned", 0))
	tasks = d["tasks"]
	done = int(d["done"])
	opts = d["opts"]
	mode = d["mode"]
	_sky(d)
	for id: String in cars.keys():
		if not (d["cars"] as Dictionary).has(id):
			_forget_car(id)
	cars = d["cars"]
	for id2: String in cars:
		cars[id2]["id"] = id2
	if my_car != "" and (not cars.has(my_car) or String(cars[my_car]["drv"]) != String(Net.me["id"])):
		my_car = ""
		_car_v = null
	objs = d["objs"]
	build.show_all()

func people(l: Array) -> void:
	var here := {}
	for d: Dictionary in l:
		here[d["id"]] = true
		_person(d)
	for uid: String in puppets.keys():
		if not here.has(uid):
			_gone(uid)

func _person(d: Dictionary) -> void:
	var uid := String(d["id"])
	if uid == String(Net.me.get("id", "")):
		return
	if puppets.has(uid):
		(puppets[uid] as NetPuppet).know(d)
	else:
		var p := NetPuppet.new()
		add_child(p)
		for f: Dictionary in Net.friends["friends"]:
			if String(f["id"]) == uid:
				d["friend"] = true
		p.setup(self, d)
		puppets[uid] = p
	by_slot[int(d["slot"])] = puppets[uid]

func _gone(uid: String) -> void:
	var p: NetPuppet = puppets.get(uid)
	if p != null:
		by_slot.erase(int(p.info["slot"]))
		puppets.erase(uid)
		p.queue_free()

func event(e: String, d: Dictionary) -> void:
	match e:
		"p_in":
			if not puppets.has(String(d["id"])):
				hud.line("", tr("%s теперь в игре") % d["name"], UIStyle.ACCENT2)
			_person(d)
		"p_out":
			hud.line("", tr("%s выходит из игры") % d["name"], Color(0.7, 0.75, 0.85))
			_gone(String(d["id"]))
		"p_lost", "p_back":
			var p: NetPuppet = puppets.get(String(d["id"]))
			if p != null:
				p.set_lost(e == "p_lost")
				hud.line("", tr("%s: связь пропала" if e == "p_lost" else "%s снова на связи") % p.pname, Color(0.7, 0.75, 0.85))
		"p_look":
			if puppets.has(String(d["id"])):
				(puppets[String(d["id"])] as NetPuppet).set_look(d["look"])
		"chat":
			hud.line(String(d["name"]), String(d["text"]), Color.WHITE)
			if puppets.has(String(d["id"])):
				(puppets[String(d["id"])] as NetPuppet).say(String(d["text"]))
			if bool(Net.cfg["sound"]) and String(d["id"]) != String(Net.me["id"]):
				Audio.play("ui_hover", -6.0)
		"say":
			hud.line("", tr(String(d["text"])) % (d["a"] as Array), Color(1.0, 0.85, 0.5))
		"clock":
			_sky(d)
		"world":
			take(d)
			hud.line("", "Мир группы загружен заново", UIStyle.ACCENT2)
		"opts":
			opts = d["opts"]
			mode = d["mode"]
		"fund":
			fund = int(d["fund"])
		"obj":
			objs[d["id"]] = d
			build.show_one(String(d["id"]))
		"obj_gone":
			objs.erase(d["id"])
			build.hide_one(String(d["id"]))
		"tasks":
			tasks = d["tasks"]
			done = int(d["done"])
			hud.refresh()
		"task_done":
			Bank.credit(int(d["each"]), "Общее задание")
			world.hud.big_message("ОБЩЕЕ ЗАДАНИЕ ВЫПОЛНЕНО", UIStyle.MONEY, 3.0)
			hud.line("", tr("В кассу группы $%s, каждому $%s") % [Life.fmt(int(d["pay"])), Life.fmt(int(d["each"]))], UIStyle.MONEY)
		"car_new":
			cars[d["id"]] = d
		"car":
			_car_news(d)
		"car_gone":
			if bool(d.get("boom", false)):
				_blown_up(String(d["id"]))
			_forget_car(String(d["id"]))
			cars.erase(d["id"])
		"hit":
			last_hit_by = String(d["by"])
			world.player.take_damage(float(d["dmg"]), null)
		"race":
			_race_news(d)
		"race_end":
			race = {}
			hud.race_over(d["done"])
		"race_out":
			world.hud.big_message("ФАЛЬСТАРТ", Color(1.0, 0.35, 0.3), 3.0)

func _sky(d: Dictionary) -> void:
	var h := float(d["h"])
	var diff := wrapf(h - Game.time_hours, -12.0, 12.0)
	if absf(diff) > 0.03:
		Game.time_hours = h
	if world.sky.weather != String(d["sky"]):
		world.sky.set_weather(String(d["sky"]))
	world.sky.next_change = 1000.0      # (the weather comes from the server)
	Game.time_scale = 1.0
	Game.paused_time = false

func _clock_is(server_ms: int, rtt: int) -> void:
	var o := float(server_ms) + rtt * 0.5 - float(Time.get_ticks_msec() & 0x7fffffff)
	_off = o if _off_n == 0 or absf(o - _off) > 400.0 else lerpf(_off, o, 0.1)
	_off_n += 1

func clock(server_ms: int, rtt: int) -> void:
	if rtt < 400:
		_clock_is(server_ms, rtt)

func now() -> int:
	return int(float(Time.get_ticks_msec() & 0x7fffffff) + _off)

func packet(p: PackedByteArray) -> void:
	if p.size() < 6:
		return
	if p[0] == NetProto.P_FX and p.size() == 15:
		_fx_in(p)
		return
	if p[0] != NetProto.P_WORLD:
		return
	stats["got"] += 1
	var t := p.decode_u32(1)
	var i := 6
	for k in p[5]:
		if i + 2 > p.size():
			return
		var sl := p[i]
		var n := p[i + 1]
		var b := StreamPeerBuffer.new()
		b.data_array = p.slice(i + 2, i + 2 + n)
		i += 2 + n
		var s := NetProto.unpack(b)
		if NetProto.sane(s) and by_slot.has(sl):
			(by_slot[sl] as NetPuppet).feed(t, s)

# ------------------------------------------------------------------ every step
func _physics_process(delta: float) -> void:
	if not ready_done:
		return
	var t := now() - int(NetPuppet.DELAY * 1000.0)
	_move_cars(t, delta)
	for p: NetPuppet in puppets.values():
		p.show_at(t, delta)
	_watch()
	if ride != null:
		ride.hold()
	_send_t += delta
	if _send_t >= 1.0 / NetProto.HZ:
		_send_t = fmod(_send_t, 1.0 / NetProto.HZ)
		_send()
	_fx_t += delta
	_slow_t += delta
	if _slow_t > 0.25:
		_slow_t = 0.0
		_slow()
	_save_t += delta
	if _save_t > 180.0:
		_save_t = 0.0
		save_progress()

func _slow() -> void:
	_near_cars()
	for uid: String in _hits.keys():
		var h: Array = _hits[uid]
		_hits.erase(uid)
		Net.ask("w_hit", {"id": uid, "dmg": h[0], "gun": h[1]})
	var l := NetPuppet.look_of(world.player)
	if l != _look:
		_look = l
		Net.ask("w_look", {"look": l})
	if world.player.dead and not _dead_told:
		_dead_told = true
	elif not world.player.dead:
		_dead_told = false
		if Game.health > 60.0:
			last_hit_by = ""

func _on_died() -> void:
	Net.ask("w_died", {"by": last_hit_by})

func _state() -> Dictionary:
	var pl := world.player
	var fl := 0
	var s := {"pos": pl.global_position, "yaw": pl.global_rotation.y, "anim": maxi(0, NetProto.ANIMS.find(pl.body.current)), "aspd": pl.body.anim.speed_scale,
		"gun": maxi(0, NetProto.GUNS.find(Game.current_weapon)) if pl.weapon_node.visible else 0, "hp": int(Game.health)}
	if world.interactions.inside != null:
		s["pos"] = world.interactions._return_pos
		fl |= NetProto.F_HIDDEN
	if pl.dead:
		fl |= NetProto.F_DEAD
	if ride != null:
		fl |= NetProto.F_SIT
		s["vid"] = int(ride.id)
	elif pl.train_car != null:
		fl |= NetProto.F_HIDDEN
	elif pl.vehicle != null and my_car != "":
		var v := pl.vehicle
		fl |= NetProto.F_DRIVE
		s["vid"] = int(my_car)
		s["pos"] = v.global_position
		s["q"] = v.global_basis.get_rotation_quaternion()
		s["vel"] = v.linear_velocity
		s["steer"] = v.steer_smooth
		s["thr"] = absf(v.throttle)
		var vf := (NetProto.V_LIGHT if v.head_on else 0) | (NetProto.V_SIREN if v.siren_on else 0) | (NetProto.V_BRAKE if v.brake > 0.1 and v.speed > -0.5 else 0)
		if v.indicator in [-1, 2]:
			vf |= NetProto.V_LEFT
		if v.indicator in [1, 2]:
			vf |= NetProto.V_RIGHT
		if Input.is_action_pressed("horn") and pl.input_enabled:
			vf |= NetProto.V_HORN
		s["vf"] = vf
	if pl.aiming:
		fl |= NetProto.F_AIM
	var p: Vector3 = s["pos"]
	if _last_pos != Vector3.INF:
		var fast := pl.vehicle.linear_velocity.length() if pl.vehicle != null else (30.0 if ride == null else 400.0)
		if p.distance_to(_last_pos) > 12.0 + fast * 0.4:
			fl |= NetProto.F_JUMPED
	_last_pos = p
	s["flags"] = fl
	return s

func _send() -> void:
	if Net.state != Net.ONLINE:
		return
	var b := StreamPeerBuffer.new()
	b.put_u8(NetProto.P_STATE)
	b.put_u32(Time.get_ticks_msec() & 0x7fffffff)
	NetProto.pack(b, _state())
	var raw := b.data_array.slice(5)
	if raw == _last_raw:
		_still += 1
		if _still > 8 and _still % 15 != 0:
			return                 # (standing still: once a second is enough)
	else:
		_still = 0
	_last_raw = raw
	stats["sent"] += 1
	Net.send_raw(b.data_array)

# ------------------------------------------------------------------ vehicles
func car_node(id: String) -> Vehicle:
	var v: Variant = nodes.get(id)
	return v if v != null and is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null

func seat_of(uid: String, id: String) -> int:
	var l: Dictionary = (cars.get(id, {}) as Dictionary).get("seats", {})
	for n: String in l:
		if String(l[n]) == uid:
			return int(n)
	return 1

static func seats_in(v: Vehicle) -> int:
	if v.kind == "bike":
		return 1 if v.is_bicycle() else 2
	if v.kind == "plane" or v.spec.has("func"):
		return 2
	return clampi(int(v.spec.get("seats", 4)), 1, 40)

## where the n-th place is: 0 the driver, 1 beside them, then the rows behind
func seat_pos(v: Vehicle, n: int) -> Vector3:
	var s := v.seat_node.position
	if n <= 0:
		return s
	if v.kind == "bike":
		return s + Vector3(0, 0.05, 0.42)
	var side := absf(s.x) if absf(s.x) > 0.15 else 0.35
	@warning_ignore("integer_division")
	return Vector3(side * signf(-s.x if s.x != 0.0 else 1.0) * (1.0 if n % 2 == 1 else -1.0), s.y, s.z + 0.9 * (n / 2))

static func seat_down(v: Vehicle, b: Humanoid) -> float:
	if v.kind != "car":
		return 0.0
	var roof := float(v.data["center_y"]) + (v.data["size"] as Vector3).y * 0.5 - v.seat_node.position.y
	return -clampf(1.37 * b.scale.y - (roof - 0.07), 0.0, 0.6)

## did we get into or out of something since the last look?
func _watch() -> void:
	var v := world.player.vehicle
	if v == _car_v or _asking or Net.state != Net.ONLINE:
		return
	if v == null:
		if my_car != "":
			var gone := my_car
			my_car = ""
			var own: Variant = _car_v
			_car_v = null
			Net.ask("w_undrive", {} if is_instance_valid(own) else {"gone": gone})
		_car_v = null
		return
	_car_v = v
	if v.has_meta("net_id") and cars.has(String(v.get_meta("net_id"))):
		_take(v, String(v.get_meta("net_id")))
	else:
		_share(v)

func _share(v: Vehicle) -> void:
	_asking = true
	var q := v.global_basis.get_rotation_quaternion()
	var p := v.global_position
	var a := {"m": v.model_id, "c1": v.color1.to_html(false), "c2": v.color2.to_html(false), "up": v.upgrades, "p": [p.x, p.y, p.z], "q": [q.x, q.y, q.z, q.w], "n": seats_in(v), "mine": v.owned_id >= 0}
	if v.spec.has("own"):
		a["own"] = v.spec.get("design", v.spec.get("atl", {}))
	var r := await Net.ask("w_drive", a)
	_asking = false
	if r.has("err") or not is_inside_tree():
		if r.has("err"):
			Game.notify.emit(tr(NetProto.text(String(r["err"]))), 3.0)
		return
	if not is_instance_valid(v) or world.player.vehicle != v:
		Net.ask("w_undrive")
		return
	my_car = String(r["id"])
	cars[my_car] = {"id": my_car, "m": v.model_id, "c1": a["c1"], "c2": a["c2"], "up": v.upgrades, "own": a.get("own", {}), "drv": Net.me["id"], "seats": {}, "p": a["p"], "q": a["q"], "n": a["n"], "by": Net.me["id"]}
	v.set_meta("net_id", my_car)
	nodes[my_car] = v
	_tell_wreck(v, my_car)

func _take(v: Vehicle, id: String) -> void:
	_asking = true
	var r := await Net.ask("w_drive", {"id": id})
	_asking = false
	if r.has("err"):
		if is_instance_valid(v) and world.player.vehicle == v:
			world.player.exit_vehicle(true)
			_puppet(v)
		Game.notify.emit(tr(NetProto.text(String(r["err"]))), 3.0)
		return
	my_car = id
	cars[id]["drv"] = Net.me["id"]

## the player wants into the vehicle next to them (Player.try_enter_vehicle): true if that is settled here
func on_enter(v: Vehicle) -> bool:
	if not v.has_meta("net_id"):
		return false
	var id := String(v.get_meta("net_id"))
	var c: Dictionary = cars.get(id, {})
	if c.is_empty():
		return false
	if String(c["drv"]) != "" and String(c["drv"]) != String(Net.me["id"]):
		_sit(v, id)
		return true
	return false       # (nobody at the wheel: in, the server is asked by _watch)

func _sit(v: Vehicle, id: String) -> void:
	if _asking or ride != null:
		return
	_asking = true
	var r := await Net.ask("w_sit", {"id": id})
	_asking = false
	if r.has("err"):
		Game.notify.emit(tr(NetProto.text(String(r["err"]))), 2.5)
		return
	if not is_instance_valid(v) or world.player.dead:
		Net.ask("w_unsit")
		return
	cars[id]["seats"][str(int(r["seat"]))] = Net.me["id"]
	ride = NetRide.new(self, v, id, int(r["seat"]))
	Audio.play_at("car_door", v.global_position, -2.0)

func leave_seat() -> void:
	if ride == null:
		return
	var v: Variant = ride.car
	var pl := world.player
	var pos := pl.global_position + Vector3(0, 0.5, 0)
	if is_instance_valid(v):
		var e := (v as Vehicle).data["exit"] as Vector3
		pos = (v as Vehicle).global_transform * Vector3(-e.x if ride.seat % 2 == 1 else e.x, e.y, e.z)
	var g := GameWorld.ground_at(pos + Vector3(0, 3, 0))
	if not is_nan(g):
		pos.y = maxf(pos.y, g + 0.05)
	var mine := pl.ride == ride
	ride = null
	if mine:
		pl.leave_train(pos, pl.yaw)
		pl.body.position = Vector3.ZERO
		pl._update_weapon_mesh()
	Net.ask("w_unsit")

func _unhandled_input(e: InputEvent) -> void:
	if ride != null and world.player.input_enabled and e.is_action_pressed("enter_vehicle"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(ride.car) and ride.car.linear_velocity.length() + absf(ride.car.traffic_speed) > 9.0 and ride.car.kind in ["car", "bike"]:
			return
		leave_seat()

func _car_news(d: Dictionary) -> void:
	var id := String(d["id"])
	if not cars.has(id):
		return
	var c: Dictionary = cars[id]
	c.merge(d, true)
	var v := car_node(id)
	if v == null or v == world.player.vehicle:
		return
	if d.has("drv"):
		if String(d["drv"]) != "":
			_puppet(v)
		else:
			v.net_driven = false
			v.throttle = 0.0
			v.siren_on = false
			v.set_mode(Vehicle.Mode.PARKED)
			_put(v, c)

static func _xf(c: Dictionary) -> Transform3D:
	var q: Array = c["q"]
	var p: Array = c["p"]
	return Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3]).normalized()), Vector3(p[0], p[1], p[2]))

func _put(v: Vehicle, c: Dictionary) -> void:
	v.global_transform = _xf(c)
	v.traffic_speed = 0.0
	v.speed = 0.0

## a vehicle somebody else drives: it goes where the server says
func _puppet(v: Vehicle) -> void:
	v.ai = null
	v.npc_driver = false
	v.net_driven = true
	v.set_mode(Vehicle.Mode.TRAFFIC)

## a shared vehicle blew up: here too. The wreck itself is nobody's any more
func _blown_up(id: String) -> void:
	var v := car_node(id)
	if v == null:
		return
	if ride != null and ride.car == v:
		leave_seat()
	nodes.erase(id)
	v.remove_meta("net_id")
	v.net_driven = false
	if v.health > 0.0:
		v.damage(v.health + 1.0, "net")

func _forget_car(id: String) -> void:
	var v := car_node(id)
	nodes.erase(id)
	if v == null or v == world.player.vehicle:
		return
	if ride != null and ride.car == v:
		leave_seat()
	v.queue_free()

## the shared vehicles near us stand in our world, the others are only known
func _near_cars() -> void:
	var here := world.player.global_position
	for id: String in cars:
		var c: Dictionary = cars[id]
		var p := Vector3(c["p"][0], c["p"][1], c["p"][2])
		var drv: NetPuppet = puppets.get(String(c["drv"]))
		if drv != null and not drv.st.is_empty():
			p = drv.st["pos"]
			c["p"] = [p.x, p.y, p.z]
		var reach := SEE_CARS * (3.0 if p.y > 80.0 else 1.0)
		var v := car_node(id)
		var d := p.distance_to(here)
		if v == null and d < reach and id != my_car:
			_spawn_car(id, c)
		elif v != null and d > reach + 80.0 and v != world.player.vehicle and (ride == null or ride.car != v):
			nodes.erase(id)
			v.queue_free()

func _spawn_car(id: String, c: Dictionary) -> void:
	var m := String(c["m"])
	if not (c.get("own", {}) as Dictionary).is_empty():
		# a car another player designed: built here from its drawing
		m = "net_%s_%s" % [c["by"], m]
		if not VehicleCatalog.all().has(m):
			var raw := (c["own"] as Dictionary).duplicate(true)
			VehicleCatalog.put(m, Atelier.spec(raw) if Atelier.KINDS.has(str(raw.get("kind", ""))) else AutoBrand.spec(AutoBrand.fix(raw)))
	if not VehicleCatalog.all().has(m):
		m = "mirado"
	var v := world.spawner.spawn(m, Vector3(c["p"][0], c["p"][1], c["p"][2]), 0.0, Vehicle.Mode.PARKED, Color.from_string(String(c["c1"]), Color.RED), Color.from_string(String(c["c2"]), Color.WHITE))
	v.apply_upgrades(c.get("up", {}))
	v.set_meta("net_id", id)
	v.set_meta("free", true)
	nodes[id] = v
	_put(v, c)
	_tell_wreck(v, id)
	if String(c["drv"]) != "":
		_puppet(v)

func _tell_wreck(v: Vehicle, id: String) -> void:
	v.destroyed.connect(func(_v: Vehicle) -> void:
		if cars.has(id) and String(cars[id]["drv"]) in ["", String(Net.me.get("id", ""))]:
			Net.ask("w_wreck", {"id": id}))

func _move_cars(t: int, delta: float) -> void:
	for p: NetPuppet in puppets.values():
		if p.buf.is_empty():
			continue
		var s := p.at(t)
		if not int(s["flags"]) & NetProto.F_DRIVE:
			continue
		var id := str(int(s["vid"]))
		var v := car_node(id)
		if v == null or v == world.player.vehicle or String((cars.get(id, {}) as Dictionary).get("drv", "")) != p.uid:
			continue
		if not v.net_driven:
			_puppet(v)
		var vel: Vector3 = s["vel"]
		var bs := Basis(s["q"] as Quaternion)
		var vf := int(s["vf"])
		v.steer_smooth = float(s["steer"])
		v.throttle = float(s["thr"])
		v.headlights_manual = 1 if vf & NetProto.V_LIGHT else 0
		v.siren_on = bool(vf & NetProto.V_SIREN)
		var ind := 2 if vf & (NetProto.V_LEFT | NetProto.V_RIGHT) == (NetProto.V_LEFT | NetProto.V_RIGHT) else (-1 if vf & NetProto.V_LEFT else (1 if vf & NetProto.V_RIGHT else 0))
		v.traffic_pose(Transform3D(bs, s["pos"]), vel.dot(-bs.z), bool(vf & NetProto.V_BRAKE), ind)
		v.linear_velocity = vel        # (what hits us does so with this speed)
		if vf & NetProto.V_HORN and not v.has_meta("honk"):
			v.honk()
			v.set_meta("honk", true)
		elif not vf & NetProto.V_HORN and v.has_meta("honk"):
			v.remove_meta("honk")
		if v.rotor != null:
			v.rotor.rotate_object_local(Vector3(0, 0, 1) if v.kind == "plane" else Vector3.UP, 26.0 * delta)
			if v.tail_rotor != null:
				v.tail_rotor.rotate_object_local(Vector3.RIGHT, 60.0 * delta)

# ------------------------------------------------------------------ fights, shots
func hit_player(uid: String, dmg: float, w: String) -> void:
	if not bool(opts.get("pvp", false)):
		return
	var h: Array = _hits.get_or_add(uid, [0.0, w])
	h[0] = minf(float(h[0]) + dmg, 170.0)
	h[1] = w

## our shot, for the others (a machine gun is reported ten times a second, not at every round)
func shot(at: Vector3) -> void:
	if _fx_t < 0.1 or not ready_done:
		return
	_fx_t = 0.0
	var b := StreamPeerBuffer.new()
	b.put_u8(NetProto.P_FX)
	b.put_u8(maxi(0, NetProto.GUNS.find(Game.current_weapon)))
	b.put_float(at.x)
	b.put_float(at.y)
	b.put_float(at.z)
	Net.send_raw(b.data_array)

func _fx_in(p: PackedByteArray) -> void:
	var o: NetPuppet = by_slot.get(int(p[1]))
	if o == null or int(p[2]) >= NetProto.GUNS.size():
		return
	var at := Vector3(p.decode_float(3), p.decode_float(7), p.decode_float(11))
	var id: String = NetProto.GUNS[p[2]]
	var d: Dictionary = Weapons.DATA[id]
	var from := o.global_position + Vector3(0, 1.4, 0)
	if d.has("proj"):
		if String(d["proj"]) in ["smoke", "flash"]:
			Effects.dust(get_tree(), at)
		else:
			Effects.explosion(get_tree(), at)
			Audio.play_at("explosion", at, 6.0, 1.0, 600.0)
			var dist := world.player.global_position.distance_to(at)
			if bool(opts.get("pvp", false)) and dist < 7.0:
				last_hit_by = o.uid
				world.player.take_damage((1.0 - dist / 7.0) * 110.0, null)
		return
	if bool(d.get("melee", false)):
		Audio.play_at("punch", from, -4.0)
		return
	Audio.play_at(String(d["sound"]), from, 0.0, float(d.get("pitch", 1.0)), 300.0)
	Effects.muzzle(o, Vector3(0.3, 1.4, -0.8))
	world._tracer(from - o.global_basis.z * 0.8, at)

# ------------------------------------------------------------------ a race of the group
func start_race() -> Dictionary:
	var p := world.hud.waypoint
	if p == Vector3.INF:
		return {"err": "bad", "d": {}, "text": "Поставьте метку на карте (M): там будет финиш"}
	return await Net.ask("w_race", {"x": p.x, "y": p.y, "z": p.z})

func _race_news(d: Dictionary) -> void:
	var was := race
	race = d
	if d.is_empty():
		hud.line("", "Гонка отменена", Color(0.8, 0.8, 0.85))
		return
	var mine: bool = String(Net.me["id"]) in (d["in"] as Array)
	if not bool(d["on"]) and mine:
		world.hud.set_waypoint(Vector3(d["to"][0], d["to"][1], d["to"][2]), "Финиш")
		hud.countdown(float(d["left"]))
	elif bool(d["on"]) and not bool(was.get("on", false)) and mine:
		world.hud.big_message("ВПЕРЁД!", UIStyle.MONEY, 2.0)
	for q: Dictionary in (d["done"] as Array).slice((was.get("done", []) as Array).size()):
		hud.line("", "%d. %s — %.2f" % [(d["done"] as Array).find(q) + 1, q["name"], float(q["t"])], UIStyle.ACCENT2)
		if String(q["id"]) == String(Net.me["id"]) and int(q["prize"]) > 0:
			Bank.credit(int(q["prize"]), "Приз за гонку")

# ------------------------------------------------------------------ to a friend, map, save
func go_to_player(uid: String) -> bool:
	var p: NetPuppet = puppets.get(uid)
	if p == null or p.st.is_empty() or ride != null or world.missions.active != null or Game.wanted > 0 or world.interactions.busy():
		return false
	var at: Vector3 = p.st["pos"]
	if world.player.vehicle != null:
		world.player.exit_vehicle(true)
	world.teleport(Vector3(at.x, maxf(world.gen.height_at(at.x, at.z) + 0.4, minf(at.y, world.gen.height_at(at.x, at.z) + 6.0)), at.z) + Vector3(2.0, 0, 2.0), 0.0)
	return true

func markers() -> Array:
	var out := []
	for p: NetPuppet in puppets.values():
		if not p.st.is_empty():
			out.append([p.st["pos"], Color(0.3, 0.9, 1.0) if not p.lost else Color(0.5, 0.5, 0.55), "●", p.pname])
	for t: Dictionary in tasks:
		for q: Array in t.get("at", []):
			out.append([Vector3(q[0], q[1], q[2]), Color(1.0, 0.8, 0.2), "✦", tr("Общее задание")])
	if not race.is_empty():
		out.append([Vector3(race["to"][0], race["to"][1], race["to"][2]), Color(1.0, 0.3, 0.35), "⚑", tr("Финиш")])
	return out

func save_progress() -> void:
	if not ready_done or not is_instance_valid(world) or world.missions.active != null or world.player.dead or world.respawning:
		return
	world.store_player_pos()
	world.spawner.save_owned_state()
	NetProgress.write(Net.group["id"])
