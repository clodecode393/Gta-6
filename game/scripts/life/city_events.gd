class_name CityEvents
extends Node3D
## What happens in the streets by itself: accidents (with a jam behind them, a patrol, an ambulance and a tow
## truck), broken-down cars, road works, fights, people taken ill, street musicians, lost wallets, tourists who
## ask the way. Every one can be left alone - the city deals with it - or helped with.

const KINDS := {
	"crash": ["Авария", "Две машины столкнулись, движение затруднено", Color(1.0, 0.45, 0.25)],
	"breakdown": ["Сломалась машина", "Водитель просит помочь завести мотор", Color(1.0, 0.75, 0.25)],
	"roadworks": ["Дорожные работы", "Полоса закрыта", Color(1.0, 0.6, 0.1)],
	"fight": ["Драка", "Двое выясняют отношения", Color(1.0, 0.35, 0.35)],
	"ill": ["Человеку плохо", "Нужна первая помощь", Color(1.0, 0.4, 0.5)],
	"musician": ["Уличный музыкант", "Играет для прохожих", Color(0.6, 0.8, 1.0)],
	"wallet": ["Кто-то потерял кошелёк", "Лежит прямо на тротуаре", Color(0.9, 0.85, 0.4)],
	"tourist": ["Турист", "Ищет дорогу", Color(0.6, 1.0, 0.7)],
}
const ROAD_KINDS := ["crash", "breakdown", "roadworks"]
const FAR := 270.0

var world: GameWorld
var city: CityLife
var list: Array = []
var action := {}                 # something the player does for a few seconds: {t, total, text, cb, pos}
var paused := false              # (tests)
var _next := 35.0
var _rng := RandomNumberGenerator.new()
var _n := 0
var _slow := 0.0

func setup(w: GameWorld, c: CityLife) -> void:
	world = w
	city = c
	_rng.randomize()

func busy() -> bool:
	return not action.is_empty()

func _st() -> Dictionary:
	return Game.life["city"]

func _note(text: String) -> void:
	var c := _st()
	if not c.has("log"):
		c["log"] = []
	var l: Array = c["log"]
	l.append([Game.day, Game.time_hours, text])
	while l.size() > 14:
		l.pop_front()

func log_today() -> Array:
	var out := []
	var l: Array = _st().get("log", [])
	for i in range(l.size() - 1, -1, -1):
		if int(l[i][0]) == Game.day and out.size() < 5:
			out.append("%d:%02d — %s" % [int(l[i][1]), int(fmod(float(l[i][1]), 1.0) * 60.0), l[i][2]])
	return out

func _where_text(p: Vector3) -> String:
	return String(WorldGen.DISTRICT_NAMES[WorldGen.district_at(p.x, p.z)])

# ================================================================== the scheduler
func _process(delta: float) -> void:
	if world == null or not world.ready_done or world.interactions.inside != null:
		return
	if not action.is_empty():
		_tick_action(delta)
	for ev in list.duplicate():
		ev["t"] = float(ev["t"]) + delta
		call("_tick_" + String(ev["type"]), ev, delta)
		if not bool(ev.get("over", false)) and (ev["pos"] as Vector3).distance_to(world.map_pos()) > FAR:
			ev["over"] = true
		if bool(ev.get("over", false)):
			_end(ev)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_follow_tows()
		_let_strays_go()
	if paused:
		return
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(28.0, 60.0)
		_something()

func _calm() -> bool:
	return world.missions.active == null and Game.wanted == 0 and not world.player.dead and not world.respawning and not Law.jailed()

func _something() -> void:
	var p := world.map_pos()
	if not _calm() or list.size() >= 3 or not WorldGen.is_city(WorldGen.district_at(p.x, p.z)) or absf(p.y - world.gen.height_at(p.x, p.z)) > 12.0:
		return
	var h := Game.time_hours
	var day := h > 8.0 and h < 21.0
	var slippery := Game.weather in ["rain", "heavy_rain", "storm", "snow"]
	var on_job: bool = world.jobs.active() or world.activities.job != "" or world.activities._race_running or (world.life.fun != null and world.life.fun.busy())
	var w := {
		"crash": 0.0 if on_job else 1.0 + (1.6 if slippery else 0.0) + (0.8 if CityLife.rush_hour() else 0.0),
		"breakdown": 0.0 if on_job else 1.0, "roadworks": 0.0 if on_job or not day else 0.8,
		"fight": 0.5 if day else 1.4, "ill": 0.8, "musician": 1.1 if day and not slippery else 0.0, "wallet": 0.8 if day else 0.4,
		"tourist": 1.0 if day else 0.0,
		"rescue": 0.0 if on_job or not world.rescue.scenes.is_empty() else (1.3 if Rescue.founded() else 1.0)}
	for ev in list:
		w[ev["type"]] = 0.0
		if String(ev["type"]) in ROAD_KINDS:
			for k in ROAD_KINDS:
				w[k] = 0.0
	var sum := 0.0
	for k in w:
		sum += float(w[k])
	var r := _rng.randf() * sum
	for k in w:
		r -= float(w[k])
		if r <= 0.0 and float(w[k]) > 0.0:
			if k == "rescue":
				world.rescue.incident()
			else:
				start(k)
			return

## begins an incident near the player; false when there is no good place for it
func start(type: String, near := 45.0, far := 150.0) -> bool:
	_n += 1
	var ev := {"id": _n, "type": type, "t": 0.0, "peds": [], "cars": [], "nodes": [], "points": [], "pos": Vector3.ZERO, "name": KINDS[type][0], "text": KINDS[type][1]}
	if not bool(call("_begin_" + type, ev, near, far)):
		_clear(ev)
		return false
	list.append(ev)
	_st()["events"] = int(_st().get("events", 0)) + 1
	if type in ["crash", "roadworks", "fight", "ill"]:
		_note("%s, %s." % [KINDS[type][0], _where_text(ev["pos"])])
	return true

func _end(ev: Dictionary) -> void:
	_clear(ev)
	list.erase(ev)

func _clear(ev: Dictionary) -> void:
	for id in ev["points"]:
		world.life.remove_point(id)
	for p in ev["peds"]:
		if _ok(p):
			_let_go(p)
	for v in ev["cars"]:
		if is_instance_valid(v) and (v as Vehicle).driver == null and not bool((v as Vehicle).get_meta("towed", false)):
			(v as Vehicle).queue_free()
	for n in ev["nodes"]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	if ev.has("block"):
		world.traffic.blocks = world.traffic.blocks.filter(func(b: Array) -> bool: return not b in ev["block"])

## the incident is over for this person: walks on like anybody else, or goes back to the pool when far away
func _let_go(q: Ped) -> void:
	q.remove_meta("hurt")
	q.body.rotation.x = 0.0
	q.body.position.y = 0.0
	if q.global_position.distance_to(world.peds.center) < world.peds.radius() and q.is_alive() and world.peds.adopt_sidewalk(q, q.global_position):
		q.mission_tag = ""
		q.state = Ped.S.GOTO
		q.speed = 1.3
		q.route = []
		q.goes_in = false
		q.target = q.walk_point(q.t)
		q.set_meta("from_door", true)
	else:
		world.peds.recycle(q)

## somebody left lying when the incident was already over (the ambulance could not come, or the player went away)
func _let_strays_go() -> void:
	if not action.is_empty():
		return                   # the player may be helping one of them right now
	for p in world.peds.peds.duplicate():
		if p.mission_tag != "city" or list.any(func(ev: Dictionary) -> bool: return p in ev["peds"]):
			continue
		var far: bool = p.global_position.distance_to(world.map_pos()) > FAR
		if not far and p.has_meta("amb"):
			continue             # the doctors are on the way
		if not far and p.has_meta("hurt"):
			var since := float(p.get_meta("stray", 0.0)) + 0.5
			p.set_meta("stray", since)
			if since < 90.0:
				continue
		p.remove_meta("stray")
		_let_go(p)

func _exit_tree() -> void:
	action = {}

# ------------------------------------------------------------------ helpers
func _ok(p: Variant) -> bool:
	return is_instance_valid(p) and world.peds.peds.has(p) and (p as Ped).mission_tag == "city"

func _calm_ped(p: Variant) -> bool:
	return _ok(p) and (p as Ped).is_alive() and not (p as Ped).state in [Ped.S.FLEE, Ped.S.COWER, Ped.S.KNOCKED, Ped.S.HANDS_UP]

func _ped(ev: Dictionary, at: Vector3, face: Vector3, anim: String, look := {}) -> Ped:
	var p := world.peds.spawn_npc(at, look if not look.is_empty() else Humanoid.random_look(_rng, 0.5, WorldGen.district_at(at.x, at.z)), "city")
	_face(p, face)
	p.play(anim)
	(ev["peds"] as Array).append(p)
	return p

func _face(p: Ped, at: Vector3) -> void:
	var d := at - p.global_position
	if Vector2(d.x, d.z).length() > 0.05:
		p.rotation.y = atan2(-d.x, -d.z)

func _lie(p: Ped) -> void:
	p.set_meta("hurt", true)
	p.state = Ped.S.IDLE
	p.timer = 1e9
	p.play("dead")
	p.body.rotation.x = -PI * 0.5
	p.body.position.y = 0.2

func _point(ev: Dictionary, key: String, at: Vector3, r: float, text: Variant, act: Callable, on := Callable()) -> void:
	var id := "city_%d_%s" % [int(ev["id"]), key]
	world.life.add_point(id, at, r, text, act, on)
	(ev["points"] as Array).append(id)

func _say(p: Variant, text: String) -> void:
	if _ok(p):
		world.peds.show_bubble(p, text)

func _near_player(p: Vector3, r: float) -> bool:
	return world.map_pos().distance_to(p) < r

## a straight piece of a city street near the player: {e, from, lane, s, pos, dir, right, w, kerb}
func _road_spot(near: float, far: float, wide := false) -> Dictionary:
	var gen := world.gen
	var c := world.map_pos()
	var cam := get_viewport().get_camera_3d()
	var es := []
	for e in gen.edges_here(c):
		var ed: Dictionary = gen.edges[e]
		if int(ed["type"]) > WorldGen.RT.AVENUE or bool(ed["bridge"]) or bool(ed["tunnel"]) or float(ed["len"]) < 75.0 or not gen.live_edge(e):
			continue
		if wide and int(ed["lanes"]) < 2:
			continue
		var m := (gen.nodes[ed["a"]] + gen.nodes[ed["b"]]) * 0.5
		var d := Vector2(m.x - c.x, m.z - c.z).length()
		if d > near and d < far and WorldGen.is_city(WorldGen.district_at(m.x, m.z)):
			es.append(e)
	es.shuffle()
	for e in es:
		var ed: Dictionary = gen.edges[e]
		var from: int = ed["a"] if _rng.randf() < 0.5 else ed["b"]
		var lane := int(ed["lanes"]) - 1
		var s := float(ed["len"]) * _rng.randf_range(0.42, 0.58)
		var pos := world.traffic._pos_on(e, from, lane, s)
		if cam != null and pos.distance_to(cam.global_position) < 110.0 and (pos - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.45:
			continue
		var clear := pos.distance_to(c) > 25.0
		for n in get_tree().get_nodes_in_group("vehicles"):
			if (n as Vehicle).global_position.distance_to(pos) < 13.0:
				clear = false
				break
		if not clear:
			continue
		var dir := gen.edge_dir(e, from)
		var right := Vector3(-dir.z, 0, dir.x)
		var lo := world.traffic._lane_offset(ed, lane)
		return {"e": e, "from": from, "lane": lane, "s": s, "pos": pos, "dir": dir, "right": right, "kerb": float(ed["width"]) * 0.5 - lo + 1.1}
	return {}

func _car(ev: Dictionary, model: String, pos: Vector3, yaw: float) -> Vehicle:
	var v := world.spawner.spawn(model, pos + Vector3(0, 0.05, 0), yaw, Vehicle.Mode.PARKED)
	v.set_meta("mission", "city")
	v.refuel_full()
	(ev["cars"] as Array).append(v)
	return v

func _kerb(sp: Dictionary, along: float, extra := 0.0) -> Vector3:
	var p: Vector3 = (sp["pos"] as Vector3) + (sp["dir"] as Vector3) * along + (sp["right"] as Vector3) * (float(sp["kerb"]) + extra)
	p.y = world.gen.height_at(p.x, p.z) + 0.15
	return p

func _walk_spot(near: float, far: float) -> Vector3:
	for k in 12:
		var p := world.activities._random_sidewalk(world.map_pos(), near, far)
		if world.map_pos().distance_to(p) < 14.0 or not WorldGen.is_city(WorldGen.district_at(p.x, p.z)):
			continue
		if k < 9 and city._seen(p) and world.map_pos().distance_to(p) < 60.0:
			continue
		var free := true
		for m in world.gen.metro:
			if (m["center"] as Vector3).distance_to(p) < 9.0:
				free = false
		if free:
			return p
	return Vector3.ZERO

func _is_ok(v: Variant) -> bool:
	return is_instance_valid(v) and (v as Vehicle).driver == null and (v as Vehicle).health > 0.0

# ================================================================== what the player does
## a few seconds of work: stands still, moves away = gives up
func work(secs: float, text: String, emote: String, cb: Callable) -> void:
	if not action.is_empty() or world.player.vehicle != null:
		return
	action = {"t": 0.0, "total": secs, "text": text, "cb": cb, "pos": world.player.global_position}
	world.player.play_emote(emote, secs)

func _tick_action(delta: float) -> void:
	var pl := world.player
	if pl.dead or pl.vehicle != null or world.respawning or pl.global_position.distance_to(action["pos"]) > 0.9 or world.hud.menu_open():
		action = {}
		pl.play_emote("idle", 0.05)
		world.hud.set_prompt("")
		return
	action["t"] = float(action["t"]) + delta
	var k := clampf(float(action["t"]) / float(action["total"]), 0.0, 1.0)
	world.hud.prompt_l.text = "%s   %s%s" % [action["text"], "█".repeat(int(k * 14.0)), "░".repeat(14 - int(k * 14.0))]
	if k >= 1.0:
		var cb: Callable = action["cb"]
		action = {}
		world.hud.set_prompt("")
		cb.call()

func helped(rep: int, xp: int, text := "") -> void:
	Progress.count("helped")
	_st()["helped"] = int(_st().get("helped", 0)) + 1
	Progress.add_rep(rep)
	Progress.add_xp(xp, "help")
	if text != "":
		world.hud.notify(text, 4.0, Color(0.6, 1.0, 0.7))

## somebody who lies in the street and can be helped (asked by Life.prompt): null or the person
func patient(p: Vector3) -> Ped:
	var best: Ped = null
	var bd := 2.6
	for q in world.peds.peds:
		if (q.state == Ped.S.DEAD or q.has_meta("hurt")) and not q.cop and not q.has_meta("aid_tried") and q.mission_tag in ["", "city"]:
			var d := q.global_position.distance_to(p)
			if d < bd:
				bd = d
				best = q
	return best

func aid_chance(q: Ped) -> float:
	return clampf((0.5 if q.has_meta("hurt") else 0.22) + 0.055 * Progress.skill_level("med"), 0.0, 0.98)

func first_aid(q: Ped) -> void:
	work(5.0, "Первая помощь", "crouch", func() -> void: _aid_done(q))

func _aid_done(q: Variant, roll := -1.0) -> void:
	if not is_instance_valid(q) or not world.peds.peds.has(q):
		return
	var p := q as Ped
	Progress.train("med", 6.0)
	if (_rng.randf() if roll < 0.0 else roll) < aid_chance(p):
		if p.state == Ped.S.DEAD:
			p.collision_layer = Layers.PED
		var tag := p.mission_tag
		world.life._treat(p)
		p.mission_tag = tag
		Progress.count("healed")
		helped(4, 45, "Человек пришёл в себя. Вы ему помогли!")
	else:
		p.set_meta("aid_tried", true)
		world.hud.notify("Не получается — нужны врачи. Вызываем скорую!", 4.0, Color(1.0, 0.75, 0.5))
		world.life.send_ambulance_to(p)

# ================================================================== calls to the police
func near() -> Array:
	var out := []
	var c := world.map_pos()
	for ev in list:
		out.append({"name": ev["name"], "text": ev["text"], "pos": ev["pos"]})
	var a := world.activities.event
	if a.has("marker"):
		out.append({"name": "Ограбление" if String(a["type"]) == "thief" else "Погоня", "text": String(a["marker"][3]), "pos": a["marker"][0]})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return (x["pos"] as Vector3).distance_to(c) < (y["pos"] as Vector3).distance_to(c))
	return out

func markers() -> Array:
	var out := []
	for ev in list:
		if String(ev["type"]) != "wallet" or ev.has("owner"):
			if _near_player(ev["pos"], 230.0):
				out.append([ev["pos"], KINDS[ev["type"]][2], "!" if not String(ev["type"]) in ["musician", "tourist"] else "i", ev["name"]])
	return out

func report() -> String:
	var a := world.activities.event
	if not a.is_empty():
		Progress.add_rep(1)
		return "Да, мы уже знаем. Ориентировка разослана всем патрулям!"
	for ev in list:
		if String(ev["type"]) in ["crash", "fight", "ill"] and _near_player(ev["pos"], 170.0):
			if bool(ev.get("called", false)):
				return "Экипаж уже выехал. Спасибо!"
			call_help(ev)
			helped(2, 20)
			return "Принято: %s, %s. Экипаж выехал!" % [String(ev["name"]).to_lower(), _where_text(ev["pos"])]
	var c := _st()
	if int(c.get("false_day", -1)) != Game.day:
		c["false_day"] = Game.day
		c["false"] = 0
	c["false"] = int(c["false"]) + 1
	if int(c["false"]) >= 3:
		Law.fine("ложный вызов полиции", 150)
		return "Это уже третий ложный вызов за день! Ждите штраф."
	return "По вашему адресу всё спокойно. Не занимайте линию без причины."

func call_help(ev: Dictionary) -> void:
	ev["called"] = true
	var at: Vector3 = ev["pos"]
	if String(ev["type"]) == "ill":
		for p in ev["peds"]:
			if _ok(p) and (p as Ped).has_meta("hurt"):
				world.life.send_ambulance_to(p)
		return
	var r := world.life._send("police", func() -> Vector3: return at, func() -> void: ev["police"] = true, 6.0)
	if String(r[0]) != "":
		ev["called"] = false
		ev["t"] = 0.0
	for p in ev["peds"]:
		if _ok(p) and (p as Ped).has_meta("hurt") and not (p as Ped).has_meta("amb"):
			world.life.send_ambulance_to(p)

# ================================================================== accident
func _begin_crash(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var sp := _road_spot(near_d, far_d)
	if sp.is_empty():
		return false
	ev["pos"] = sp["pos"]
	ev["spot"] = sp
	var dir: Vector3 = sp["dir"]
	var right: Vector3 = sp["right"]
	var yaw := atan2(-dir.x, -dir.z)
	var ma: String = VehicleCatalog.TRAFFIC_COMMON[_rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]
	var mb: String = VehicleCatalog.TRAFFIC_COMMON[_rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]
	var la: float = (VehicleCatalog.build(ma)["size"] as Vector3).z
	var lb: float = (VehicleCatalog.build(mb)["size"] as Vector3).z
	var a := _car(ev, ma, sp["pos"], yaw + 0.3)
	var b := _car(ev, mb, (sp["pos"] as Vector3) - dir * ((la + lb) * 0.5 - 0.25) - right * 0.5, yaw - 0.12)
	a._deform(Vector3(0.3, 0.65, la * 0.47), 0.3)
	b._deform(Vector3(-0.2, 0.65, -lb * 0.47), 0.35)
	a.health = a.max_health * 0.6
	b.damage(b.max_health * 0.67)        # steam from under the bonnet
	a.indicator = 2
	b.indicator = 2
	ev["front"] = a
	ev["wreck"] = b
	for k in 2:
		_ped(ev, _kerb(sp, 1.0 - k * 1.3), _kerb(sp, 1.0 - (1 - k) * 1.3), "talk" if k == 0 else "phone")
	if _rng.randf() < 0.45 or ev.get("force_hurt", false):
		var h := _ped(ev, _kerb(sp, -4.0, 0.5), sp["pos"], "dead")
		_lie(h)
		ev["name"] = "Авария, есть пострадавший"
		ev["text"] = "Окажите первую помощь или позвоните 911"
	world.traffic.blocks.append([_side(sp, 9.0), 1.0])       # the warning triangle: nobody parks into the scene
	ev["block"] = [world.traffic.blocks.back()]
	var tri := _tri(_side(sp, 13.0))
	(ev["nodes"] as Array).append(tri)
	Audio.play_at("crash_heavy", sp["pos"], 2.0)
	return true

func _side(sp: Dictionary, back: float) -> Vector3:
	var p: Vector3 = (sp["pos"] as Vector3) - (sp["dir"] as Vector3) * back
	return p

func _tri(at: Vector3) -> Node3D:
	var mb := MeshBuilder.new()
	mb.col = Color(1.0, 0.15, 0.1, 0.0)
	mb.add_box(Vector3(-0.3, 0.02, -0.03), Vector3(0.3, 0.1, 0.03))
	mb.add_quad(Vector3(-0.3, 0.05, 0.04), Vector3(0.3, 0.05, 0.04), Vector3(0.02, 0.55, 0.04), Vector3(-0.02, 0.55, 0.04), Vector3(0, 0, 1))
	mb.add_quad(Vector3(0.3, 0.05, -0.04), Vector3(-0.3, 0.05, -0.04), Vector3(-0.02, 0.55, -0.04), Vector3(0.02, 0.55, -0.04), Vector3(0, 0, -1))
	return _mesh(mb, at + Vector3(0, 0.03, 0))

func _mesh(mb: MeshBuilder, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	mi.material_override = Mats.get_mat("prop")
	mi.visibility_range_end = 120.0
	add_child(mi)
	mi.global_position = at
	return mi

func _tick_crash(ev: Dictionary, _d: float) -> void:
	var t: float = ev["t"]
	if not _is_ok(ev["wreck"]) or (not ev.has("cleared") and not _is_ok(ev["front"])):
		ev["over"] = true              # somebody drove off in it, or blew it up
		return
	if not bool(ev.get("called", false)) and t > 22.0:
		call_help(ev)
	if bool(ev.get("police", false)) and not ev.has("cleared"):
		ev["cleared"] = 0.0
		_note("Патруль оформил аварию (%s), движение восстанавливается." % _where_text(ev["pos"]))
		_drive_off(ev, ev["front"], (ev["peds"] as Array)[0])
		var wreck: Vehicle = ev["wreck"]
		var at := wreck.global_position
		var u := world.life._send("tow", func() -> Vector3: return at, func() -> void: ev["hook"] = true, 4.0)
		ev["tow"] = u[1]
	if ev.has("cleared"):
		ev["cleared"] = float(ev["cleared"]) + _d
		if bool(ev.get("hook", false)) and is_instance_valid(ev["tow"]) and is_instance_valid((ev["tow"] as ServiceUnit).car):
			_hook((ev["tow"] as ServiceUnit).car, ev["wreck"])
			ev["over"] = true
		elif float(ev["cleared"]) > 150.0 or (ev["tow"] == null and float(ev["cleared"]) > 20.0 and not city._seen(ev["pos"])):
			ev["over"] = true
	elif t > 240.0:
		ev["over"] = true

## the car joins the traffic again
func _drive_off(ev: Dictionary, v: Vehicle, who: Variant) -> void:
	var go := func() -> void:
		if not is_instance_valid(v) or v.driver != null or v.health <= 0.0:
			return
		v.indicator = 0
		v.health = maxf(v.health, v.max_health * 0.5)
		if v.smoke:
			v.smoke.queue_free()
			v.smoke = null
		v.remove_meta("mission")
		(ev["cars"] as Array).erase(v)
		var sp: Dictionary = ev["spot"]
		world.traffic.adopt(v, int(sp["e"]), int(sp["from"]), int(sp["lane"]))
	if _calm_ped(who):
		var p := who as Ped
		p.route = []
		p.goes_in = true
		p.speed = 1.8
		p.target = v.exit_position()
		p.state = Ped.S.GOTO
		(ev["peds"] as Array).erase(p)
		get_tree().create_timer(4.0).timeout.connect(go)
	else:
		go.call()

# ------------------------------------------------------------------ a car on the hook
var _towed: Array = []            # [truck, car]
func _hook(truck: Vehicle, car: Vehicle) -> void:
	car.set_meta("towed", true)
	car.collision_layer = 0
	car.indicator = 0
	car.remove_from_group("vehicles")
	_towed.append([truck, car])
	set_physics_process(true)

func _follow_tows() -> void:
	for i in range(_towed.size() - 1, -1, -1):
		var tr: Variant = _towed[i][0]
		var c: Variant = _towed[i][1]
		if not is_instance_valid(tr) or not is_instance_valid(c) or (tr as Vehicle).is_queued_for_deletion():
			if is_instance_valid(c):
				(c as Vehicle).queue_free()
			_towed.remove_at(i)

func _physics_process(_delta: float) -> void:
	for x in _towed:
		if is_instance_valid(x[0]) and is_instance_valid(x[1]):
			var tr := (x[0] as Vehicle).global_transform
			var c := x[1] as Vehicle
			var back := ((x[0] as Vehicle).data["size"] as Vector3).z * 0.5 + (c.data["size"] as Vector3).z * 0.5 + 0.1
			c.global_transform = tr * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.35, back))

# ================================================================== breakdown
func _begin_breakdown(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var sp := _road_spot(near_d, far_d)
	if sp.is_empty():
		return false
	var dir: Vector3 = sp["dir"]
	ev["pos"] = sp["pos"]
	ev["spot"] = sp
	var m: String = VehicleCatalog.TRAFFIC_COMMON[_rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]
	var v := _car(ev, m, (sp["pos"] as Vector3) + (sp["right"] as Vector3) * 0.5, atan2(-dir.x, -dir.z))
	v.indicator = 2
	v.smoke = v._particles(Color(0.85, 0.87, 0.9, 0.5), 2.0, 0.5)
	_ped(ev, _kerb(sp, 1.5), sp["pos"], "wave")
	(ev["nodes"] as Array).append(_tri(_side(sp, 10.0)))
	var L: float = (v.data["size"] as Vector3).z
	_point(ev, "fix", v.global_position + dir * (L * 0.5 + 0.9), 2.4, "Помочь завести машину", func() -> void:
		work(4.5, "Копаемся в моторе", "crouch", func() -> void: _fix_car(ev)),
		func() -> bool: return not ev.has("fixed") and _is_ok(v))
	return true

func _fix_car(ev: Dictionary, roll := -1.0) -> void:
	var v: Variant = (ev["cars"] as Array)[0]
	if ev.has("fixed") or not _is_ok(v):
		return
	Progress.train("craft", 5.0)
	var tries := int(ev.get("tries", 0))
	if (_rng.randf() if roll < 0.0 else roll) > 0.5 + 0.05 * Progress.skill_level("craft") + tries * 0.35:
		ev["tries"] = tries + 1
		world.hud.notify("Чихнул и заглох… Попробуйте ещё раз.", 3.0)
		return
	ev["fixed"] = true
	ev["t"] = 0.0
	var pay := _rng.randi_range(40, 90) + 8 * Progress.skill_level("craft")
	Game.add_money(pay, "Помощь на дороге")
	Audio.play_at("car_door", (v as Vehicle).global_position, 0.0)
	_say((ev["peds"] as Array)[0], "Вы меня спасли! Возьмите, от души.")
	helped(3, 35, "Мотор завёлся! Водитель благодарен: +$%d" % pay)
	_drive_off(ev, v, (ev["peds"] as Array)[0])

func _tick_breakdown(ev: Dictionary, _d: float) -> void:
	var t: float = ev["t"]
	if ev.has("fixed"):
		ev["over"] = t > 6.0
		return
	var v: Variant = (ev["cars"] as Array)[0]
	if not _is_ok(v):
		ev["over"] = true
		return
	if not ev.get("asked", false) and _near_player(ev["pos"], 16.0):
		ev["asked"] = true
		_say((ev["peds"] as Array)[0], "Извините! Не поможете завести? Заглохла…")
	if t > 100.0 and not ev.has("tow"):
		var at := (v as Vehicle).global_position
		var u := world.life._send("tow", func() -> Vector3: return at, func() -> void: ev["hook"] = true, 4.0)
		ev["tow"] = u[1]
	if bool(ev.get("hook", false)) and is_instance_valid(ev["tow"]) and is_instance_valid((ev["tow"] as ServiceUnit).car):
		_hook((ev["tow"] as ServiceUnit).car, v)
		ev["over"] = true
	elif t > 260.0:
		ev["over"] = true

# ================================================================== road works
func _begin_roadworks(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var sp := _road_spot(near_d, far_d, _rng.randf() < 0.7)
	if sp.is_empty():
		return false
	var dir: Vector3 = sp["dir"]
	var right: Vector3 = sp["right"]
	ev["pos"] = sp["pos"]
	ev["spot"] = sp
	ev["block"] = []
	for k in 3:
		var b := [(sp["pos"] as Vector3) + dir * (k * 4.0 - 4.0), 1.8]
		world.traffic.blocks.append(b)
		(ev["block"] as Array).append(b)
	for k in 7:
		var c := _loose_prop("cone", (sp["pos"] as Vector3) + dir * (k * 2.2 - 8.0) - right * (1.45 if k > 1 else 1.45 - (2 - k) * 1.2))
		(ev["nodes"] as Array).append(c)
	var mb := MeshBuilder.new()
	for k in 6:
		mb.col = Color(0.95, 0.95, 0.95) if k % 2 == 0 else Color(0.9, 0.15, 0.1)
		mb.add_box(Vector3(-1.2 + k * 0.4, 0.75, -0.04), Vector3(-0.8 + k * 0.4, 1.0, 0.04))
	mb.col = Color(0.35, 0.36, 0.38)
	for x: float in [-1.0, 1.0]:
		mb.add_box(Vector3(x - 0.05, 0.0, -0.3), Vector3(x + 0.05, 0.75, 0.3))
	mb.col = Color(1.0, 0.65, 0.1, 0.0)
	mb.add_box(Vector3(-0.12, 1.0, -0.06), Vector3(0.12, 1.2, 0.06))
	var bar := _mesh(mb, (sp["pos"] as Vector3) - dir * 6.6)
	bar.rotation.y = atan2(-dir.x, -dir.z)
	(ev["nodes"] as Array).append(bar)
	var hole := MeshBuilder.new()
	hole.col = Color(0.16, 0.13, 0.1)
	hole.add_box(Vector3(-0.9, 0.0, -1.5), Vector3(0.9, 0.05, 1.5))
	hole.col = Color(0.35, 0.27, 0.18)
	hole.add_sphere(Vector3(0.4, 0.1, 2.6), Vector3(0.8, 0.5, 0.7), 7, 4)
	var hm := _mesh(hole, (sp["pos"] as Vector3) + dir * 1.0)
	hm.rotation.y = atan2(-dir.x, -dir.z)
	(ev["nodes"] as Array).append(hm)
	for k in 2:
		var at: Vector3 = (sp["pos"] as Vector3) + dir * (3.2 if k == 0 else -1.4) + right * 0.3
		var p := _ped(ev, at, (sp["pos"] as Vector3) + dir * 1.0, "crouch" if k == 0 else "talk", ServiceHub.look_for("worker", _rng))
		p.set_meta("anim", "crouch" if k == 0 else "talk")
	return true

func _loose_prop(type: String, at: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.DEBRIS
	b.collision_mask = Layers.WORLD | Layers.VEHICLE
	b.mass = 4.0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.2
	sh.height = 0.7
	cs.shape = sh
	cs.position.y = 0.35
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = PropLib.mesh(type)
	mi.material_override = PropLib.material(type)
	mi.visibility_range_end = 120.0
	b.add_child(mi)
	add_child(b)
	b.global_position = at + Vector3(0, 0.05, 0)
	b.sleeping = true
	return b

func _tick_roadworks(ev: Dictionary, _d: float) -> void:
	var h := Game.time_hours
	if float(ev["t"]) > 420.0 or h > 22.5 or h < 6.0:
		ev["over"] = not city._seen(ev["pos"]) or float(ev["t"]) > 600.0
	elif not ev.get("asked", false) and _near_player(ev["pos"], 14.0):
		ev["asked"] = true
		_say((ev["peds"] as Array)[1], "Объезжайте, полоса закрыта!")

# ================================================================== a fight
func _begin_fight(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var at := _walk_spot(minf(near_d, 30.0), minf(far_d, 80.0))
	if at == Vector3.ZERO:
		return false
	ev["pos"] = at
	var a := _ped(ev, at + Vector3(0.45, 0, 0), at, "punch", Humanoid.random_look(_rng, 0.0))
	var b := _ped(ev, at - Vector3(0.45, 0, 0), at, "punch", Humanoid.random_look(_rng, 0.0))
	_face(a, b.global_position)
	_face(b, a.global_position)
	for k in _rng.randi_range(1, 3):
		var o := _ped(ev, at + Vector3(cos(k * 2.0) * 3.0, 0, sin(k * 2.0) * 1.0), at, ["idle", "phone", "talk"][k % 3])
		_face(o, at)
	_point(ev, "stop", at, 3.2, "Разнять драку", func() -> void:
		work(2.5, "Разнимаем", "talk", func() -> void: _part(ev)), func() -> bool: return _fighting(ev))
	return true

func _fighting(ev: Dictionary) -> bool:
	return not ev.has("done") and _calm_ped((ev["peds"] as Array)[0]) and _calm_ped((ev["peds"] as Array)[1])

func _part(ev: Dictionary, roll := -1.0) -> void:
	if not _fighting(ev):
		return
	var k := 0.55 + 0.04 * Progress.skill_level("strength") + (0.1 if Progress.reputation() > 40 else 0.0)
	ev["done"] = true
	ev["t"] = 0.0
	if (_rng.randf() if roll < 0.0 else roll) < k:
		_say((ev["peds"] as Array)[0], "Ладно, ладно… Остыли.")
		helped(3, 35, "Драка окончена. Люди благодарны.")
	else:
		var p: Ped = (ev["peds"] as Array)[0]
		_say(p, "А ты чего лезешь?!")
		(ev["peds"] as Array).erase(p)
		p.mission_tag = ""
		world.peds.adopt_sidewalk(p, p.global_position)
		p.state = Ped.S.FIGHT
		p.timer = 10.0
		world.hud.notify("Один из драчунов переключился на вас!", 3.0, Color(1.0, 0.6, 0.5))

func _tick_fight(ev: Dictionary, delta: float) -> void:
	var t: float = ev["t"]
	if ev.has("done"):
		ev["over"] = t > 3.0
		return
	if not _fighting(ev):
		ev["over"] = true
		return
	if bool(ev.get("police", false)):
		ev["done"] = true
		ev["t"] = 0.0
		_say((ev["peds"] as Array)[1], "Всё, всё, офицер, мы уходим!")
		return
	ev["hit"] = float(ev.get("hit", 0.0)) - delta
	if float(ev["hit"]) <= 0.0:
		ev["hit"] = _rng.randf_range(0.5, 1.0)
		var i := _rng.randi() % 2
		var p: Ped = (ev["peds"] as Array)[i]
		var q: Ped = (ev["peds"] as Array)[1 - i]
		p.body.play("punch", 0.05)
		p.body.anim.seek(0.0)
		q.body.play("hit", 0.05)
		if _near_player(ev["pos"], 60.0):
			Audio.play_at("punch", p.global_position, -8.0)
	if t > 45.0 and not bool(ev.get("called", false)):
		# nobody parted them: one goes down, somebody calls for help
		var l: Ped = (ev["peds"] as Array)[1]
		_lie(l)
		world.life.send_ambulance_to(l)
		(ev["peds"] as Array).erase(l)
		l.mission_tag = "city"
		ev["done"] = true
		ev["t"] = 0.0
		_note("Драка закончилась на носилках (%s)." % _where_text(ev["pos"]))

# ================================================================== somebody is taken ill
func _begin_ill(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var at := _walk_spot(minf(near_d, 30.0), minf(far_d, 80.0))
	if at == Vector3.ZERO:
		return false
	ev["pos"] = at
	_lie(_ped(ev, at, at + Vector3(1, 0, 0), "dead"))
	_ped(ev, at + Vector3(1.3, 0, 0.4), at, "crouch")
	return true

func _tick_ill(ev: Dictionary, _d: float) -> void:
	var p: Variant = (ev["peds"] as Array)[0]
	if not _ok(p) or not (p as Ped).has_meta("hurt"):
		if not ev.has("done"):
			ev["done"] = true
			ev["t"] = 0.0
			_say((ev["peds"] as Array)[1], "Слава богу! Спасибо вам!")
		ev["over"] = float(ev["t"]) > 5.0
		return
	if not ev.get("asked", false) and _near_player(ev["pos"], 22.0):
		ev["asked"] = true
		_say((ev["peds"] as Array)[1], "Помогите! Человеку плохо!")
	if float(ev["t"]) > 40.0 and not bool(ev.get("called", false)):
		call_help(ev)
	if float(ev["t"]) > 220.0:
		ev["over"] = true

# ================================================================== a street musician
func _begin_musician(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var at := _walk_spot(minf(near_d, 30.0), minf(far_d, 80.0))
	if at == Vector3.ZERO:
		return false
	ev["pos"] = at
	var key := Vector2i(floori(at.x / WorldGen.GRID), floori(at.z / WorldGen.GRID))
	var ctr := (world.gen.cells[key]["slab"] as Rect2).get_center() if world.gen.cells.has(key) else Vector2(at.x, at.z + 5.0)
	var inw := Vector3(ctr.x - at.x, 0, ctr.y - at.z)
	inw = (Vector3(signf(inw.x), 0, 0) if absf(inw.x) > absf(inw.z) else Vector3(0, 0, signf(inw.z)))
	var spot := at - inw * 0.2
	var m := _ped(ev, spot, at + inw * 4.0, "idle")
	_face(m, spot + inw * 5.0)
	var g := MeshBuilder.new()
	g.col = Color(0.62, 0.36, 0.16)
	g.add_box(Vector3(-0.2, -0.16, -0.05), Vector3(0.12, 0.16, 0.05))
	g.add_box(Vector3(0.1, -0.12, -0.05), Vector3(0.32, 0.12, 0.05))
	g.col = Color(0.25, 0.15, 0.08)
	g.add_box(Vector3(0.3, -0.03, -0.03), Vector3(0.85, 0.03, 0.02))
	g.col = Color(0.08, 0.06, 0.05)
	g.add_box(Vector3(0.0, -0.05, -0.056), Vector3(0.1, 0.05, -0.05))
	var gm := MeshInstance3D.new()
	gm.mesh = g.commit()
	gm.material_override = Mats.get_mat("prop")
	m.add_child(gm)
	gm.position = Vector3(-0.05, 1.02, -0.26)
	gm.rotation = Vector3(0, 0, 0.35)
	(ev["nodes"] as Array).append(gm)
	var hat := MeshBuilder.new()
	hat.col = Color(0.12, 0.1, 0.1)
	hat.add_cylinder(Vector3.ZERO, Vector3(0, 0.12, 0), 0.24, 0.2, 10)
	(ev["nodes"] as Array).append(_mesh(hat, spot + inw * 1.1))
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/music/%s.ogg" % ["radio_latino_0", "radio_chill_1", "radio_latino_1", "radio_chill_2"][_rng.randi() % 4])
	a.volume_db = -6.0
	a.unit_size = 5.0
	a.max_distance = 45.0
	a.attenuation_filter_cutoff_hz = 3500.0
	a.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	m.add_child(a)
	a.position.y = 1.2
	a.play()
	(ev["nodes"] as Array).append(a)
	for k in _rng.randi_range(2, 4):
		var ang := (k - 1.5) * 0.55
		var o := _ped(ev, spot + inw.rotated(Vector3.UP, ang) * (3.0 + 0.4 * (k % 2)), spot, ["idle", "dance", "phone", "talk"][k % 4])
		_face(o, spot)
	_point(ev, "tip", spot + inw * 1.1, 2.4, "Бросить монету музыканту ($5)", func() -> void: _tip(ev), func() -> bool: return _calm_ped(m))
	return true

func _tip(ev: Dictionary) -> void:
	if Game.money < 5 and not Game.spend(5, "Уличный музыкант"):
		world.hud.notify("Нет мелочи.", 2.0)
		return
	if Game.money >= 5:
		Game.spend(5, "Уличный музыкант")
	Audio.play("cash", -10.0)
	ev["tips"] = int(ev.get("tips", 0)) + 1
	_say((ev["peds"] as Array)[0], ["Спасибо, друг!", "Эта песня — для тебя!", "Храни тебя музыка!"][_rng.randi() % 3])
	if int(ev["tips"]) == 1:
		Progress.add_rep(1)
		Progress.add_xp(10, "help")
		world.player.play_emote("wave", 1.2)

func _tick_musician(ev: Dictionary, _d: float) -> void:
	if not _calm_ped((ev["peds"] as Array)[0]) or float(ev["t"]) > 300.0:
		ev["over"] = true

# ================================================================== a lost wallet
func _begin_wallet(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var at := _walk_spot(minf(near_d, 22.0), minf(far_d, 60.0))
	if at == Vector3.ZERO:
		return false
	ev["pos"] = at
	var mb := MeshBuilder.new()
	mb.col = Color(0.42, 0.24, 0.12)
	mb.add_box(Vector3(-0.12, 0.0, -0.08), Vector3(0.12, 0.05, 0.08))
	mb.col = Color(0.5, 0.8, 0.45)
	mb.add_box(Vector3(-0.1, 0.045, -0.1), Vector3(0.06, 0.055, 0.04))
	mb.col = Color(1.0, 0.9, 0.5, 0.0)
	mb.add_box(Vector3(0.07, 0.05, 0.03), Vector3(0.1, 0.06, 0.06))
	(ev["nodes"] as Array).append(_mesh(mb, at))
	ev["sum"] = _rng.randi_range(9, 60) * 10
	_point(ev, "take", at, 2.2, "Поднять кошелёк", func() -> void: _wallet_menu(ev), func() -> bool: return not ev.has("taken"))
	return true

func _wallet_menu(ev: Dictionary) -> void:
	var hud := world.hud
	hud.open_menu("Кошелёк: $%d и визитка владельца" % int(ev["sum"]), [
		{"text": "Вернуть владельцу", "act": func() -> void:
			hud.close_menu()
			_wallet_return(ev)},
		{"text": "Оставить деньги себе", "act": func() -> void:
			hud.close_menu()
			_wallet_keep(ev)},
		{"text": "Не трогать", "act": func() -> void: hud.close_menu()}])

func _wallet_keep(ev: Dictionary) -> void:
	if ev.has("taken"):
		return
	ev["taken"] = true
	Game.add_money(int(ev["sum"]), "Чужой кошелёк")
	Progress.add_rep(-5)
	world.hud.notify("Деньги теперь ваши. Совесть — тоже.", 3.0)
	ev["over"] = true

func _wallet_return(ev: Dictionary) -> void:
	if ev.has("taken"):
		return
	ev["taken"] = true
	for n in ev["nodes"]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	(ev["nodes"] as Array).clear()
	var at := _walk_spot(70.0, 150.0)
	if at == Vector3.ZERO:
		at = ev["pos"]
	var f := _rng.randf() < 0.5
	var o := _ped(ev, at, at + Vector3(0, 0, 3), "phone", Humanoid.random_look(_rng, 1.0 if f else 0.0))
	ev["owner"] = o
	ev["pos"] = at
	ev["t"] = 0.0
	ev["name"] = "Владелец кошелька"
	ev["text"] = "Ждёт вас"
	world.hud.set_waypoint(at, "Владелец кошелька")
	_point(ev, "give", at, 3.0, "Отдать кошелёк", func() -> void: _wallet_give(ev), func() -> bool: return _calm_ped(o) and not ev.has("done"))

func _wallet_give(ev: Dictionary) -> void:
	if ev.has("done"):
		return
	ev["done"] = true
	ev["t"] = 0.0
	var pay := maxi(20, int(int(ev["sum"]) * 0.2))
	Game.add_money(pay, "Благодарность за кошелёк")
	_say(ev["owner"], "Не может быть! Есть ещё честные люди!")
	helped(6, 50, "Кошелёк вернулся к хозяину. Награда: $%d" % pay)
	_note("Неизвестный вернул прохожему потерянный кошелёк со всеми деньгами.")

func _tick_wallet(ev: Dictionary, _d: float) -> void:
	if ev.has("done"):
		ev["over"] = float(ev["t"]) > 4.0
	elif ev.has("owner"):
		if not _calm_ped(ev["owner"]) or float(ev["t"]) > 420.0:
			ev["over"] = true
			world.hud.notify("Владелец кошелька не дождался вас.", 3.0)
			Progress.add_rep(-1)
	elif float(ev["t"]) > 200.0 and not ev.has("taken"):
		ev["over"] = true

# ================================================================== a tourist who lost his way
const SIDES := ["на север", "на восток", "на юг", "на запад"]
func _begin_tourist(ev: Dictionary, near_d: float, far_d: float) -> bool:
	var at := _walk_spot(minf(near_d, 18.0), minf(far_d, 45.0))
	if at == Vector3.ZERO:
		return false
	ev["pos"] = at
	var look := Humanoid.random_look(_rng)
	look["hat"] = true
	var p := _ped(ev, at, world.map_pos(), "phone", look)
	var list_p := world.gen.pois.filter(func(q: Dictionary) -> bool:
		var d := (q["pos"] as Vector3).distance_to(at)
		return String(q["type"]) in ["metro", "food", "mall", "hospital", "police", "hotel", "station", "bank", "landmark", "marina", "gas"] and d > 150.0 and d < 1500.0 and side_of(at, q["pos"]) >= 0)
	if list_p.is_empty():
		return false
	ev["dest"] = list_p[_rng.randi() % list_p.size()]
	_point(ev, "tell", at, 3.0, "Подсказать дорогу", func() -> void: _tourist_menu(ev), func() -> bool: return _calm_ped(p) and not ev.has("done"))
	return true

## 0 north, 1 east, 2 south, 3 west; -1 when it lies between two of them
static func side_of(from: Vector3, to: Vector3) -> int:
	var d := to - from
	if absf(d.x) > absf(d.z) * 1.6:
		return 1 if d.x > 0.0 else 3
	if absf(d.z) > absf(d.x) * 1.6:
		return 2 if d.z > 0.0 else 0
	return -1

func _tourist_menu(ev: Dictionary) -> void:
	var hud := world.hud
	var items := [{"text": "«Простите, где тут %s?»" % String(ev["dest"]["name"]), "disabled": true, "act": func() -> void: pass}]
	for k in 4:
		var i := k
		items.append({"text": "Вам %s" % SIDES[i], "act": func() -> void:
			hud.close_menu()
			_tourist_told(ev, i)})
	items.append({"text": "Не знаю, извините", "act": func() -> void: hud.close_menu()})
	hud.open_menu("Турист заблудился (север — вверху карты)", items)

func _tourist_told(ev: Dictionary, k: int) -> void:
	if ev.has("done"):
		return
	ev["done"] = true
	ev["t"] = 0.0
	if k == side_of(ev["pos"], ev["dest"]["pos"]):
		_say((ev["peds"] as Array)[0], "О, вижу на карте! Большое спасибо!")
		helped(2, 20, "Турист нашёл дорогу.")
	else:
		_say((ev["peds"] as Array)[0], "Странно, карта показывает другое… Ладно.")
		world.hud.notify("Вы отправили туриста не туда.", 3.0)
		Progress.add_rep(-1)

func _tick_tourist(ev: Dictionary, _d: float) -> void:
	var p: Variant = (ev["peds"] as Array)[0]
	if ev.has("done"):
		ev["over"] = float(ev["t"]) > 3.0
		return
	if not _calm_ped(p) or float(ev["t"]) > 150.0:
		ev["over"] = true
		return
	if _near_player(ev["pos"], 9.0) and not ev.get("asked", false):
		ev["asked"] = true
		(p as Ped).play("wave")
		_face(p, world.map_pos())
		_say(p, "Простите! Не подскажете дорогу?")
