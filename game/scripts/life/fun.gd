class_name Fun
extends Node3D
## Free time. Outdoors: basketball and penalties in the parks, fishing from the pier and the docks, car contests
## (see Contests). Indoors: the gym, the punching bag, bowling, darts, the arcade. All of them are played with the
## action key: stop the moving mark in the green. Results are kept as records; exercise trains the skills.

const DARTS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const FISH := [
	# name, kg from..to, $ per kg, how hard it pulls, weight in the draw, only at night
	["Анчоус", 0.05, 0.2, 40, 0.2, 26, false], ["Кефаль", 0.4, 2.0, 18, 0.35, 24, false], ["Морской окунь", 0.6, 3.5, 24, 0.5, 18, false],
	["Скумбрия", 0.3, 1.2, 26, 0.45, 16, false], ["Камбала", 0.7, 4.0, 28, 0.4, 12, false], ["Барракуда", 2.0, 9.0, 32, 0.75, 7, false],
	["Угорь", 0.8, 3.0, 55, 0.65, 9, true], ["Тунец", 8.0, 45.0, 22, 0.9, 4, false], ["Рыба-меч", 25.0, 90.0, 26, 1.0, 1, false],
	["Старый ботинок", 0.6, 0.9, 0, 0.1, 6, false]]

var world: GameWorld
var game := ""                 # what is being played ("" = nothing)
var g := {}                    # its state
var panel: FunPanel
var courts: Array = []         # [{kind, c (centre), f (direction to the goal), pos}]
var contests: Contests
var rng := RandomNumberGenerator.new()
var _ball: MeshInstance3D
var _back := []                # where the player stood before the game

func setup(w: GameWorld) -> void:
	world = w
	rng.randomize()
	_build_courts()
	_fishing_places()
	contests = Contests.new()
	contests.name = "Contests"
	add_child(contests)
	contests.setup(w, self)

func busy() -> bool:
	return game != "" or (contests != null and contests.on != "")

## for the phone: [[section, [{name, text, pos, right}…]]…]
func phone_list() -> Array:
	var sport := []
	for c in courts:
		var id := "basket" if String(c["kind"]) == "basket" else "penalty"
		sport.append({"name": c["name"], "text": "Рекорд: %d" % Progress.best(id), "pos": c["pos"]})
	var fish := []
	for f in fishing:
		fish.append({"name": f["name"], "text": "Поймано: %d • лучшая: %.1f кг" % [Progress.counter("fish"), Progress.best("fish_g") / 1000.0], "pos": f["pos"]})
	var inside := []
	for p in world.gen.pois:
		if String(p["type"]) == "fun":
			inside.append({"name": p["name"], "text": "Боулинг, дартс, автоматы • рекорд %d" % Progress.best("bowling"), "pos": p["pos"]})
		elif String(p.get("biz", "")) == "gym":
			inside.append({"name": p["name"], "text": "Сила %d • выносливость %d" % [Progress.skill_level("strength"), Progress.skill_level("stamina")], "pos": p["pos"]})
	return [["Спортивные площадки", sport], ["Рыбалка", fish], ["Клубы и залы", inside], ["Автосоревнования", contests.phone_list()]]

# ================================================================== the frame of every game
func _begin(id: String, title: String, stand: Vector3, yaw: float) -> bool:
	if busy() or world.missions.active != null or world.player.dead or world.respawning or world.player.vehicle != null:
		return false
	if Game.wanted > 0:
		Game.notify.emit("Не до игр: вас ищет полиция!", 2.5)
		return false
	game = id
	g = {"t": 0.0, "phase": "", "v": 0.0, "dir": 1.0}
	var pl := world.player
	_back = [pl.global_position, pl.yaw]
	pl.input_enabled = false
	pl.velocity = Vector3.ZERO
	pl.global_position = stand
	pl.yaw = yaw
	pl.rotation.y = yaw
	pl.pitch = -0.12
	panel = FunPanel.new()
	panel.title = title
	world.hud.root.add_child(panel)
	world.hud.set_prompt("")
	Progress.visit("fun", id)
	return true

func stop(text := "", col := Color(1.0, 0.8, 0.9)) -> void:
	if game == "":
		return
	game = ""
	g = {}
	if is_instance_valid(panel):
		panel.queue_free()
	panel = null
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = null
	for n in _props:
		if is_instance_valid(n):
			if n is Ped:
				world.peds.recycle(n)
			else:
				n.queue_free()
	_props.clear()
	var pl := world.player
	if is_instance_valid(_cam):
		_cam.queue_free()
		pl.camera.current = true
	_cam = null
	pl.work_anim = ""
	if not pl.dead and not world.respawning:
		pl.input_enabled = not world.hud.menu_open()
	if text != "":
		world.hud.notify(text, 4.5, col)

var _props: Array = []
var _cam: Camera3D = null

## the games have their own camera: the player's back must not hide the hoop, the goal or the pins
func _view(from: Vector3, to: Vector3) -> void:
	if not is_instance_valid(_cam):
		_cam = Camera3D.new()
		_cam.fov = 60.0
		_cam.far = Settings.view_distance() if Settings.has_method("view_distance") else 1500.0
		add_child(_cam)
	_cam.global_position = from
	_cam.look_at(to)
	_cam.current = true

func _input(event: InputEvent) -> void:
	if game == "" or world.hud.menu_open():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("cancel_job") or event.is_action_pressed("phone") or event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		stop("Игра закончена.")
	elif event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("attack"):
		get_viewport().set_input_as_handled()
		press()

func _process(delta: float) -> void:
	if game == "":
		return
	var pl := world.player
	if pl.dead or world.respawning or pl.vehicle != null or world.missions.active != null or Game.wanted > 0 or not is_instance_valid(panel):
		stop()
		return
	g["t"] = float(g["t"]) + delta
	call("_tick_" + game, delta)

func press() -> void:
	if game != "":
		call("_press_" + game)

## a mark running to and fro between 0 and 1
func _swing(delta: float, speed: float, key := "v", dir := "dir") -> float:
	var v := float(g.get(key, 0.0)) + float(g.get(dir, 1.0)) * speed * delta
	if v >= 1.0:
		v = 1.0
		g[dir] = -1.0
	elif v <= 0.0:
		v = 0.0
		g[dir] = 1.0
	g[key] = v
	return v

func _gauge(text: String, v: float, a := 0.0, b := 0.0, col := Color(1, 1, 1), fill := false) -> Dictionary:
	return {"text": text, "v": v, "a": a, "b": b, "col": col, "fill": fill}

func _new_record(id: String, v: int) -> String:
	return "  Новый рекорд!" if Progress.record(id, v) else "  Рекорд: %d." % Progress.best(id)

func _make_ball(r: float, col: Color, at: Vector3) -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	s.material = m
	_ball.mesh = s
	add_child(_ball)
	_ball.global_position = at

# ================================================================== courts in the parks
func _build_courts() -> void:
	var white := Color(0.95, 0.95, 0.95)
	var n := 0
	for ck in LifePlaces.COURTS:
		var c: Dictionary = world.gen.cells.get(ck[0], {})
		if not c.has("court"):
			continue
		var r: Rect2 = c["court"]
		var basket := String(ck[1]) == "basket"
		var y := float(c["y"]) + 0.155
		var o := Vector3(r.get_center().x, y, r.get_center().y)
		var mb := MeshBuilder.new()
		var hx := r.size.x * 0.5
		var hz := r.size.y * 0.5
		var bx := func(a: Vector3, b: Vector3, col: Color) -> void:
			mb.col = col
			mb.add_box(a, b, true)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.PROP
		body.collision_mask = 0
		var solid := func(a: Vector3, b: Vector3) -> void:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = b - a
			cs.shape = sh
			cs.position = (a + b) * 0.5
			body.add_child(cs)
		if basket:
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.02, hz), Color(0.62, 0.32, 0.24))
			bx.call(Vector3(-2.45, 0.02, -hz + 0.6), Vector3(2.45, 0.024, -hz + 6.4), Color(0.22, 0.38, 0.55))
			for q: Array in [[Vector3(-hx + 0.4, 0.02, -hz + 0.5), Vector3(hx - 0.4, 0.03, -hz + 0.6)], [Vector3(-hx + 0.4, 0.02, hz - 0.5), Vector3(hx - 0.4, 0.03, hz - 0.4)],
					[Vector3(-hx + 0.4, 0.02, -hz + 0.5), Vector3(-hx + 0.5, 0.03, hz - 0.4)], [Vector3(hx - 0.5, 0.02, -hz + 0.5), Vector3(hx - 0.4, 0.03, hz - 0.4)],
					[Vector3(-2.45, 0.024, -hz + 6.3), Vector3(2.45, 0.03, -hz + 6.4)]]:
				bx.call(q[0], q[1], white)
			for k in 24:        # the three-point arc
				var a := PI * (0.06 + 0.88 * k / 23.0)
				var p := Vector3(cos(a) * 6.75, 0.026, -hz + 1.85 + sin(a) * 6.75)
				bx.call(p - Vector3(0.13, 0.0, 0.06), p + Vector3(0.13, 0.006, 0.06), white)
			var z0 := -hz + 0.45
			bx.call(Vector3(-0.09, 0, z0 - 0.09), Vector3(0.09, 3.6, z0 + 0.09), Color(0.2, 0.22, 0.26))
			bx.call(Vector3(-0.06, 3.3, z0), Vector3(0.06, 3.42, z0 + 1.1), Color(0.2, 0.22, 0.26))
			bx.call(Vector3(-0.9, 2.9, z0 + 1.08), Vector3(0.9, 3.95, z0 + 1.12), white)
			bx.call(Vector3(-0.3, 3.05, z0 + 1.12), Vector3(0.3, 3.5, z0 + 1.13), Color(0.85, 0.2, 0.15))
			for k in 14:
				var a0 := TAU * k / 14.0
				var p2 := Vector3(cos(a0) * 0.23, 3.05, z0 + 1.4 + sin(a0) * 0.23)
				bx.call(p2 - Vector3(0.05, 0.012, 0.05), p2 + Vector3(0.05, 0.012, 0.05), Color(0.95, 0.4, 0.1))
				bx.call(p2 * Vector3(0.85, 1, 1) + Vector3(-0.012, -0.42, -0.012), p2 * Vector3(0.85, 1, 1) + Vector3(0.012, 0, 0.012), Color(1, 1, 1))
			solid.call(Vector3(-0.1, 0, z0 - 0.1), Vector3(0.1, 3.6, z0 + 0.1))
		else:
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.012, hz), Color(0.24, 0.5, 0.22))
			for k in 6:
				bx.call(Vector3(-hx, 0.012, -hz + k * hz / 3.0), Vector3(hx, 0.014, -hz + (k + 0.5) * hz / 3.0), Color(0.28, 0.56, 0.25))
			bx.call(Vector3(-hx + 0.3, 0.014, -hz + 2.0), Vector3(hx - 0.3, 0.02, -hz + 2.1), white)
			for x: float in [-6.5, 6.4]:
				bx.call(Vector3(x, 0.014, -hz + 2.0), Vector3(x + 0.1, 0.02, -hz + 9.0), white)
			bx.call(Vector3(-6.5, 0.014, -hz + 9.0), Vector3(6.5, 0.02, -hz + 9.1), white)
			bx.call(Vector3(-0.15, 0.014, -hz + 12.9), Vector3(0.15, 0.022, -hz + 13.2), white)
			for x: float in [-3.66, 3.66]:
				bx.call(Vector3(x - 0.06, 0, -hz + 1.98), Vector3(x + 0.06, 2.5, -hz + 2.1), white)
				solid.call(Vector3(x - 0.06, 0, -hz + 1.98), Vector3(x + 0.06, 2.5, -hz + 2.1))
				bx.call(Vector3(x - 0.03, 0, -hz + 0.5), Vector3(x + 0.03, 1.8, -hz + 0.56), white)
			bx.call(Vector3(-3.72, 2.44, -hz + 1.98), Vector3(3.72, 2.56, -hz + 2.1), white)
			for k in 19:      # the net
				var x2 := -3.6 + k * 0.4
				bx.call(Vector3(x2, 0, -hz + 0.52), Vector3(x2 + 0.015, 1.8, -hz + 0.535), Color(0.9, 0.9, 0.9))
			for k in 6:
				bx.call(Vector3(-3.6, k * 0.35, -hz + 0.52), Vector3(3.6, k * 0.35 + 0.015, -hz + 0.535), Color(0.9, 0.9, 0.9))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
		mi.visibility_range_end = 260.0
		mi.visibility_range_end_margin = 20.0
		add_child(mi)
		mi.global_position = o
		add_child(body)
		body.global_position = o
		var stand := o + Vector3(0, 0.05, -hz + 6.5 if basket else -hz + 14.0)
		courts.append({"kind": "basket" if basket else "football", "o": o, "hz": hz, "pos": stand, "name": String(ck[2])})
		var idx := courts.size() - 1
		world.life.add_point("court_%d" % n, stand, 3.2, "Баскетбол: 10 бросков" if basket else "Футбол: серия пенальти", func() -> void: start_court(idx))
		n += 1

func start_court(i: int) -> void:
	if String(courts[i]["kind"]) == "basket":
		start_basket(i)
	else:
		start_penalty(i)

# ------------------------------------------------------------------ basketball
func start_basket(i: int) -> void:
	var c: Dictionary = courts[i]
	var o: Vector3 = c["o"]
	if not _begin("basket", "Баскетбол", c["pos"], 0.0):
		return
	g["hoop"] = o + Vector3(0, 3.05, -float(c["hz"]) + 1.85)
	g["o"] = o
	g["n"] = 0
	g["pts"] = 0
	_basket_shot()

func _basket_shot() -> void:
	var n := int(g["n"])
	var d: float = [4.4, 4.4, 4.4, 4.4, 5.6, 5.6, 5.6, 7.0, 7.0, 7.0][n]
	var side: float = [0.0, -0.5, 0.5, 0.0, -0.6, 0.6, 0.0, -0.5, 0.5, 0.0][n]
	var hoop: Vector3 = g["hoop"]
	var p := Vector3(hoop.x + sin(side) * d, (g["o"] as Vector3).y + 0.05, hoop.z + cos(side) * d)
	var pl := world.player
	pl.global_position = p
	pl.yaw = atan2(p.x - hoop.x, p.z - hoop.z)
	pl.rotation.y = pl.yaw
	pl.pitch = 0.1
	var back := pl.global_basis.z
	_view(p + back * 3.4 + pl.global_basis.x * 1.5 + Vector3(0, 2.3, 0), hoop + Vector3(0, -0.75, 0))
	g["phase"] = "aim"
	g["v"] = rng.randf() * 0.3
	g["dir"] = 1.0
	g["three"] = d > 6.7
	_make_ball(0.12, Color(0.9, 0.45, 0.15), p + Vector3(0, 1.5, 0) - pl.global_basis.z * 0.35)

func _basket_zone() -> float:
	return 0.085 + 0.006 * Progress.skill_level("strength") - (0.02 if bool(g["three"]) else 0.0)

func _tick_basket(delta: float) -> void:
	panel.score = "%d очк.  бросок %d / 10" % [int(g["pts"]), mini(int(g["n"]) + 1, 10)]
	panel.hint = "[%s] — бросок, когда метка в зелёной зоне" % Settings.binding_text("interact")
	if String(g["phase"]) == "aim":
		var z := _basket_zone()
		var v := _swing(delta, 0.9 + 0.09 * int(g["n"]))
		panel.gauges = [_gauge("Сила броска", v, 0.62 - z, 0.62 + z)]
	elif String(g["phase"]) == "fly":
		g["fly"] = float(g["fly"]) + delta / 0.95
		var f := float(g["fly"])
		var a: Vector3 = g["from"]
		var b: Vector3 = g["to"]
		if f <= 1.0:
			_ball.global_position = a.lerp(b, f) + Vector3(0, 4.0 * 1.7 * f * (1.0 - f), 0)
		else:
			# through the net, or off the rim
			var k := f - 1.0
			var out: Vector3 = g["out"]
			_ball.global_position = b + out * k + Vector3(0, -4.4 * k * k - 0.6 * k, 0)
			var fy := (g["o"] as Vector3).y + 0.13
			if _ball.global_position.y < fy:
				_ball.global_position.y = fy
			if not bool(g["said"]):
				g["said"] = true
				if bool(g["in"]):
					var add := 3 if bool(g["three"]) else 2
					g["pts"] = int(g["pts"]) + add
					world.hud.big_message("+%d" % add, Color(0.4, 1.0, 0.5), 0.8)
					Audio.play("checkpoint", -8.0)
				else:
					Audio.play("ui_error", -12.0)
			if k > 0.95:
				g["n"] = int(g["n"]) + 1
				if int(g["n"]) >= 10:
					_basket_end()
				else:
					_basket_shot()

func _press_basket() -> void:
	if String(g["phase"]) != "aim":
		return
	var err := float(g["v"]) - 0.62
	var z := _basket_zone()
	var hit := absf(err) <= z
	g["phase"] = "fly"
	g["fly"] = 0.0
	g["said"] = false
	g["in"] = hit
	g["from"] = _ball.global_position + Vector3(0, 0.7, 0)
	var dirv := (g["hoop"] as Vector3) - (g["from"] as Vector3)
	dirv.y = 0.0
	dirv = dirv.normalized()
	g["to"] = (g["hoop"] as Vector3) + (dirv * (signf(err) * clampf(absf(err) - z, 0.0, 0.5) * 3.0 + signf(err) * 0.26) if not hit else Vector3.ZERO)
	g["out"] = Vector3.ZERO if hit else dirv * (1.5 if err > 0.0 else -2.2) + Vector3(rng.randf_range(-1, 1), 0, 0)
	world.player.play_emote("punch", 0.6)
	Audio.play("swim_stroke", -10.0)

func _basket_end() -> void:
	var p := int(g["pts"])
	Progress.train("stamina", 0.08)
	Progress.add_xp(8 + p, "fun")
	stop("Баскетбол: %d очков из 23.%s" % [p, _new_record("basket", p)])

# ------------------------------------------------------------------ penalties
func start_penalty(i: int) -> void:
	var c: Dictionary = courts[i]
	var o: Vector3 = c["o"]
	var hz := float(c["hz"])
	if not _begin("penalty", "Пенальти", o + Vector3(0.5, 0.05, -hz + 14.6), 0.0):
		return
	g["goal"] = o + Vector3(0, 0, -hz + 2.05)
	g["spot"] = o + Vector3(0, 0.12, -hz + 13.05)
	g["n"] = 0
	g["pts"] = 0
	g["last"] = 0.0
	var keeper := world.peds.spawn_npc(o + Vector3(0, 0.05, -hz + 2.3), {"body": "m", "skin": Color(0.75, 0.55, 0.42), "hair": "short", "hair_color": Color(0.15, 0.1, 0.08), "shirt": Color(0.95, 0.75, 0.1),
		"pants": Color(0.1, 0.1, 0.12), "shoes": Color(0.9, 0.9, 0.9), "sleeves": 2, "legs": 0, "hat": false, "hat_color": Color.WHITE, "height": 1.04}, "fun")
	keeper.rotation.y = PI
	_props.append(keeper)
	g["keeper"] = keeper
	_view(o + Vector3(1.7, 2.3, -hz + 18.4), o + Vector3(0, 0.9, -hz + 2.0))
	_penalty_shot()

func _penalty_shot() -> void:
	g["phase"] = "dir"
	g["v"] = rng.randf()
	g["dir"] = 1.0
	g["p"] = 0.0
	g["pdir"] = 1.0
	_make_ball(0.12, Color(0.96, 0.96, 0.96), g["spot"])
	var k: Variant = g["keeper"]
	if is_instance_valid(k):
		(k as Ped).global_position = (g["goal"] as Vector3) + Vector3(0, 0.05, 0.25)
		(k as Ped).rotation = Vector3(0, PI, 0)
		(k as Ped).play("idle")

func _tick_penalty(delta: float) -> void:
	panel.score = "голов %d  удар %d / 5" % [int(g["pts"]), mini(int(g["n"]) + 1, 5)]
	match String(g["phase"]):
		"dir":
			_swing(delta, 0.75 + 0.1 * int(g["n"]))
			panel.hint = "[%s] — выбрать направление" % Settings.binding_text("interact")
		"power":
			_swing(delta, 1.1 + 0.1 * int(g["n"]), "p", "pdir")
			panel.hint = "[%s] — сила: слабый удар возьмут, слишком сильный уйдёт выше ворот" % Settings.binding_text("interact")
		"fly":
			g["fly"] = float(g["fly"]) + delta / (0.95 - 0.45 * float(g["p"]))
			var f := minf(float(g["fly"]), 1.0)
			var a: Vector3 = g["spot"]
			var b: Vector3 = g["to"]
			_ball.global_position = a.lerp(b, f) + Vector3(0, 0.5 * f * (1.0 - f), 0)
			var k: Variant = g["keeper"]
			if is_instance_valid(k):
				var kx := float(g["kx"])
				var goal: Vector3 = g["goal"]
				(k as Ped).global_position = goal + Vector3(kx * 2.6 * smoothstep(0.1, 0.9, f), 0.05 + 0.5 * sin(f * PI) * absf(kx), 0.25)
				(k as Ped).rotation.z = -kx * 1.25 * smoothstep(0.1, 0.7, f)
			if float(g["fly"]) >= 1.0 and not bool(g["said"]):
				g["said"] = true
				if bool(g["in"]):
					g["pts"] = int(g["pts"]) + 1
					world.hud.big_message("ГОЛ!", Color(0.4, 1.0, 0.5), 1.0)
					Audio.play("checkpoint", -6.0)
				else:
					world.hud.big_message(String(g["why"]), Color(1.0, 0.6, 0.4), 1.0)
					Audio.play("ui_error", -10.0)
			if float(g["fly"]) > 2.2:
				g["n"] = int(g["n"]) + 1
				if int(g["n"]) >= 5:
					var p := int(g["pts"])
					Progress.train("stamina", 0.06)
					Progress.add_xp(8 + p * 4, "fun")
					stop("Серия пенальти: %d из 5.%s" % [p, _new_record("penalty", p)])
					return
				_penalty_shot()
	if game == "penalty":
		panel.gauges = [_gauge("Направление", float(g["v"])), _gauge("Сила", float(g["p"]), 0.55, 0.88)]

func _press_penalty() -> void:
	if String(g["phase"]) == "dir":
		g["phase"] = "power"
	elif String(g["phase"]) == "power":
		var x := float(g["v"]) * 2.0 - 1.0
		var pw := float(g["p"])
		# the keeper guesses: a shooter who repeats himself is easy to read
		var guess := signf(float(g["last"])) if absf(float(g["last"])) > 0.3 and rng.randf() < 0.45 else float([-1, 0, 1][rng.randi() % 3])
		var kx := guess * rng.randf_range(0.55, 0.95)
		var saved := absf(x - kx) < 0.42 - 0.26 * pw and pw <= 0.93
		var wide := absf(x) > 0.96
		var high := pw > 0.93
		g["kx"] = kx
		g["last"] = x
		g["in"] = not (saved or wide or high) and pw > 0.12
		g["why"] = "МИМО!" if wide else ("ВЫШЕ ВОРОТ!" if high else ("ВРАТАРЬ ВЗЯЛ" if saved else "СЛИШКОМ СЛАБО"))
		var goal: Vector3 = g["goal"]
		g["to"] = goal + Vector3(x * 3.5 * (1.12 if wide else 1.0), 0.25 + pw * (1.9 if not high else 3.4), -1.0 if bool(g["in"]) or wide or high else 0.35)
		if pw <= 0.12:
			g["to"] = goal + Vector3(x * 2.0, 0.12, 3.0)
		g["phase"] = "fly"
		g["fly"] = 0.0
		g["said"] = false
		world.player.play_emote("run", 0.35)
		Audio.play("jump_land", -6.0)

# ================================================================== fishing
var fishing: Array = []      # [{name, pos, yaw, water}]

func _fishing_places() -> void:
	for s in world.gen.specials:
		match String(s["type"]):
			"pier":
				var e := Vector3(float(s["x0"]) + float(s["len"]) - 22.0, 5.25, float(s["z"]) + float(s["w"]) * 0.5 - 1.0)
				fishing.append({"name": "Рыбалка на пирсе", "pos": e, "yaw": PI})
				fishing.append({"name": "Рыбалка на пирсе (север)", "pos": Vector3(e.x - 60.0, e.y, float(s["z"]) - float(s["w"]) * 0.5 + 1.0), "yaw": 0.0})
			"marina":
				fishing.append({"name": "Рыбалка в марине", "pos": Vector3(float(s["x"]) + 48.0, 1.45, float(s["z"]) + 28.6), "yaw": PI})
	for i in fishing.size():
		var k := i
		world.life.add_point("fish_%d" % i, fishing[i]["pos"], 2.6, "Рыбалка", func() -> void: start_fishing(k))

func start_fishing(i: int) -> void:
	var f: Dictionary = fishing[i]
	if not _begin("fishing", "Рыбалка", f["pos"], float(f["yaw"])):
		return
	var fw := Vector3(-sin(float(f["yaw"])), 0, -cos(float(f["yaw"])))
	var rod := MeshInstance3D.new()
	var mb := MeshBuilder.new()
	var hand: Vector3 = (f["pos"] as Vector3) + Vector3(0, 1.15, 0) + fw * 0.35
	var tip := hand + fw * 2.0 + Vector3(0, 1.5, 0)
	mb.col = Color(0.15, 0.12, 0.1)
	mb.add_cylinder(hand, tip, 0.022, 0.008, 6)
	mb.col = Color(0.75, 0.2, 0.15)
	mb.add_cylinder(hand - fw * 0.25 - Vector3(0, 0.19, 0), hand, 0.03, 0.028, 6)
	rod.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	add_child(rod)
	_props.append(rod)
	var water := tip + fw * 5.0
	water.y = 0.1
	g["tip"] = tip
	g["water"] = water
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.2, 0.15)
	sm.material = m
	fl.mesh = sm
	add_child(fl)
	fl.global_position = water
	_props.append(fl)
	g["float"] = fl
	var line := MeshInstance3D.new()
	var lm := MeshBuilder.new()
	lm.col = Color(0.9, 0.9, 0.9)
	lm.add_cylinder(tip, water, 0.004, 0.004, 3)
	line.mesh = lm.commit(null, Mats.get_mat("vcolor"))
	add_child(line)
	_props.append(line)
	world.player.pitch = -0.3
	var side := Vector3(-fw.z, 0, fw.x)
	_view((f["pos"] as Vector3) - fw * 2.6 + side * 1.5 + Vector3(0, 2.5, 0), water + Vector3(0, 0.4, 0) + fw * 2.0)
	_cast()

func _cast() -> void:
	g["phase"] = "wait"
	var w := rng.randf_range(3.0, 9.0)
	if Game.weather in ["rain", "fog"] or Game.time_hours < 8.0 or Game.time_hours > 19.0:
		w *= 0.6        # they bite better at dawn, at dusk and in the rain
	g["wait"] = w
	Audio.play("splash", -10.0)

func _tick_fishing(delta: float) -> void:
	var fl: Node3D = g["float"]
	var water: Vector3 = g["water"]
	panel.score = "улов: %d" % int(g.get("caught", 0))
	match String(g["phase"]):
		"wait":
			fl.global_position = water + Vector3(0, 0.03 * sin(float(g["t"]) * 2.4), 0)
			g["wait"] = float(g["wait"]) - delta
			panel.gauges = []
			panel.hint = "Ждите поклёвки…   [%s] — уйти" % Settings.binding_text("cancel_job")
			if float(g["wait"]) <= 0.0:
				g["phase"] = "bite"
				g["wait"] = 1.0 + 0.05 * Progress.skill_level("craft")
				Audio.play("splash", -4.0)
		"bite":
			fl.global_position = water + Vector3(0, -0.22 + 0.05 * sin(float(g["t"]) * 30.0), 0)
			panel.hint = "КЛЮЁТ!  [%s]" % Settings.binding_text("interact")
			g["wait"] = float(g["wait"]) - delta
			if float(g["wait"]) <= 0.0:
				world.hud.notify("Сорвалась! Подсекайте быстрее.", 2.0)
				_cast()
		"reel":
			var f: Array = g["fish"]
			var pull := float(f[4])
			var on := Input.is_action_pressed("interact") or bool(g.get("auto", false))
			var jerk := sin(float(g["t"]) * 5.0) * 0.35 * pull + (0.5 * pull if fmod(float(g["t"]), 2.3) < 0.5 else 0.0)
			g["ten"] = clampf(float(g["ten"]) + delta * ((0.85 + jerk) if on else -0.75 + jerk * 0.5), 0.0, 1.05)
			var ten := float(g["ten"])
			if ten > 0.3 and ten < 0.85:
				g["pro"] = float(g["pro"]) + delta * (0.24 - 0.11 * pull) * (1.0 + ten * 0.5)
			elif ten <= 0.02:
				g["slack"] = float(g["slack"]) + delta
			fl.global_position = water.lerp(Vector3((g["tip"] as Vector3).x, water.y, (g["tip"] as Vector3).z), clampf(float(g["pro"]), 0.0, 0.92)) + Vector3(sin(float(g["t"]) * 7.0) * 0.3 * pull, -0.05, 0)
			panel.gauges = [_gauge("Натяжение", ten, 0.3, 0.85, Color(1, 0.9, 0.4) if ten < 0.85 else Color(1, 0.3, 0.25)), _gauge("Подмотка", float(g["pro"]), 0.0, 0.0, Color(0.35, 0.75, 1.0), true)]
			panel.hint = "Удерживайте [%s], но не перетяните леску" % Settings.binding_text("interact")
			if ten >= 1.0:
				world.hud.notify("Леска лопнула!", 2.5, Color(1, 0.5, 0.4))
				_cast()
			elif float(g["slack"]) > 1.6:
				world.hud.notify("Рыба ушла: леска провисла.", 2.5, Color(1, 0.5, 0.4))
				_cast()
			elif float(g["pro"]) >= 1.0:
				_caught()

func _press_fishing() -> void:
	if String(g["phase"]) == "wait":
		world.hud.notify("Рано! Рыба испугалась.", 1.6)
		_cast()
	elif String(g["phase"]) == "bite":
		g["phase"] = "reel"
		g["fish"] = _pick_fish()
		g["ten"] = 0.45
		g["pro"] = 0.0
		g["slack"] = 0.0

func _pick_fish() -> Array:
	var night := Game.time_hours > 21.0 or Game.time_hours < 5.0
	var sum := 0.0
	for f in FISH:
		sum += float(f[5]) if not bool(f[6]) or night else 0.0
	var r := rng.randf() * sum
	for f in FISH:
		if bool(f[6]) and not night:
			continue
		r -= float(f[5])
		if r <= 0.0:
			return f
	return FISH[0]

func _caught() -> void:
	var f: Array = g["fish"]
	g["phase"] = "menu"
	panel.gauges = []
	panel.hint = ""
	var kg := snappedf(lerpf(float(f[1]), float(f[2]), pow(rng.randf(), 1.8)), 0.01)
	var worth := int(kg * int(f[3]))
	Audio.play("checkpoint", -5.0)
	if int(f[3]) == 0:
		world.hud.notify("%s. Бывает и такое…" % f[0], 3.0)
		_cast()
		return
	g["caught"] = int(g.get("caught", 0)) + 1
	Progress.count("fish")
	Progress.record("fish_g", int(kg * 1000.0))
	var book: Dictionary = Game.life["fun"]["fish"]
	book[f[0]] = maxf(float(book.get(f[0], 0.0)), kg)
	Progress.add_xp(6 + mini(worth / 8, 60), "fun")
	PhoneData.befriend("leo", 1)
	world.hud.open_menu("%s, %.2f кг" % [f[0], kg], [
		{"text": "Продать перекупщику за $%d" % worth, "act": func() -> void:
			Game.add_money(worth, "Рыба: " + String(f[0]))
			world.hud.close_menu()},
		{"text": "Съесть на ужин (+30 здоровья)", "act": func() -> void:
			Game.set_health(minf(Game.max_health, Game.health + 30.0), Game.armor)
			world.hud.close_menu()},
		{"text": "Отпустить", "act": func() -> void:
			Progress.add_rep(1)
			world.hud.close_menu()}], func() -> void:
		if game == "fishing":
			world.player.input_enabled = false
			_cast())

# ================================================================== the gym
## the day's exercise counts less and less: muscles grow while resting
func _fresh(key: String) -> float:
	var s: Dictionary = Game.life["fun"]
	if int(s.get(key + "_day", 0)) != Game.day:
		s[key + "_day"] = Game.day
		s[key + "_n"] = 0
	var n := int(s[key + "_n"])
	s[key + "_n"] = n + 1
	return [1.0, 0.7, 0.4, 0.15][mini(n, 3)]

func _gym_fee() -> bool:
	var s: Dictionary = Game.life["fun"]
	for p in Game.owned_properties:
		if Business.is_business(String(p)) and Business.kind_id(String(p)) == "gym":
			return true          # his own club
	if int(s.get("pass_day", 0)) == Game.day:
		return true
	if not Game.spend(15, "Дневной абонемент"):
		return false
	s["pass_day"] = Game.day
	return true

func gym(what: String) -> void:
	if busy() or not _gym_fee():
		return
	var pl := world.player
	if not _begin("lift", "Штанга" if what == "strength" else "Беговая дорожка", pl.global_position, 0.0):
		return
	g["what"] = what
	g["n"] = 0
	g["ok"] = 0
	pl.work_anim = "hammer" if what == "strength" else "run"

func _tick_lift(delta: float) -> void:
	var run := String(g["what"]) == "stamina"
	var z := 0.12 - 0.004 * int(g["n"])
	var v := _swing(delta, 0.8 + 0.11 * int(g["n"]))
	panel.gauges = [_gauge("Дыхание" if run else "Повтор", v, 0.5 - z, 0.5 + z)]
	panel.score = "%d / 10" % int(g["n"])
	panel.hint = "[%s] — в такт, пока метка в зелёной зоне" % Settings.binding_text("interact")

func _press_lift() -> void:
	var z := 0.12 - 0.004 * int(g["n"])
	g["n"] = int(g["n"]) + 1
	if absf(float(g["v"]) - 0.5) <= z:
		g["ok"] = int(g["ok"]) + 1
		Audio.play("ui_click", -6.0)
	else:
		Audio.play("ui_error", -14.0)
	if int(g["n"]) >= 10:
		var what := String(g["what"])
		var ok := int(g["ok"])
		var gain := 0.045 * ok * _fresh(what)
		Progress.train(what, gain)
		Progress.add_xp(4 + ok, "fun")
		Game.skip_hours(0.5)
		stop("Подход: %d из 10. %s +%.2f (уровень %d).%s" % [ok, "Сила" if what == "strength" else "Выносливость", gain, Progress.skill_level(what), " На сегодня хватит — мышцам нужен отдых." if gain < 0.1 and ok > 4 else ""])

func start_bag() -> void:
	if busy() or not _gym_fee():
		return
	if not _begin("bag", "Боксёрская груша", world.player.global_position, -PI * 0.25):
		return
	g["left"] = 20.0
	g["combo"] = 0
	g["pts"] = 0

func _tick_bag(delta: float) -> void:
	g["left"] = float(g["left"]) - delta
	var v := _swing(delta, 1.35 + 0.03 * mini(int(g["combo"]), 20))
	panel.gauges = [_gauge("Удар", v, 0.4, 0.62)]
	panel.score = "%d очк.  ×%d  %d с" % [int(g["pts"]), int(g["combo"]), ceili(float(g["left"]))]
	panel.hint = "[%s] — бить, серия без промаха даёт больше очков" % Settings.binding_text("interact")
	if float(g["left"]) <= 0.0:
		var p := int(g["pts"])
		Progress.train("strength", minf(p * 0.0022, 0.4) * _fresh("bag"))
		Progress.add_xp(6 + p / 12, "fun")
		stop("Груша: %d очков.%s" % [p, _new_record("bag", p)])

func _press_bag() -> void:
	var v := float(g["v"])
	world.player.play_emote("punch", 0.35)
	world.player.body.play("punch", 0.05)
	if v >= 0.4 and v <= 0.62:
		g["combo"] = int(g["combo"]) + 1
		g["pts"] = int(g["pts"]) + 5 + mini(int(g["combo"]), 10)
		Audio.play("punch", -4.0)
	else:
		g["combo"] = 0
		Audio.play("swim_stroke", -8.0)

# ================================================================== bowling: discs in two dimensions
const BALL_R := 0.11
const PIN_R := 0.06

func start_bowling() -> void:
	var it: Variant = world.interactions.inside
	if it == null or String((it as Dictionary)["type"]) != "fun" or busy():
		return
	if not Game.spend(12, "Боулинг: партия"):
		return
	var o: Vector3 = it["origin"]
	var lane := o + Vector3(-12.85, 0.04, 0)
	if not _begin("bowling", "Боулинг", lane + Vector3(-0.75, 0, 6.3), 0.0):
		return
	g["lane"] = lane
	g["rolls"] = []
	g["frame"] = 0
	_view(lane + Vector3(0.25, 1.75, 7.6), lane + Vector3(0, 0.0, -5.0))
	_rack()

func _rack() -> void:
	for p in g.get("pins", []):
		if is_instance_valid(p["n"]):
			(p["n"] as Node).queue_free()
	var pins := []
	for r in 4:
		for j in r + 1:
			pins.append({"x": (j - r * 0.5) * 0.3, "z": -9.2 - r * 0.26, "vx": 0.0, "vz": 0.0, "down": false, "fall": 0.0, "a": 0.0, "n": _pin_node()})
	g["pins"] = pins
	g["in_frame"] = 0
	_bowl_ready()

func _pin_node() -> Node3D:
	var n := MeshInstance3D.new()
	var mb := MeshBuilder.new()
	mb.col = Color(0.97, 0.97, 0.94)
	mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 0.14, 0), 0.035, 0.06, 10)
	mb.add_cylinder(Vector3(0, 0.14, 0), Vector3(0, 0.27, 0), 0.06, 0.028, 10)
	mb.col = Color(0.85, 0.12, 0.12)
	mb.add_cylinder(Vector3(0, 0.27, 0), Vector3(0, 0.29, 0), 0.029, 0.029, 10)
	mb.col = Color(0.97, 0.97, 0.94)
	mb.add_sphere(Vector3(0, 0.33, 0), Vector3(0.035, 0.05, 0.035), 8, 6)
	n.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	add_child(n)
	_props.append(n)
	return n

func _bowl_ready() -> void:
	g["phase"] = "pos"
	g["v"] = 0.5
	g["w"] = 0.5
	g["wdir"] = 1.0
	_make_ball(BALL_R, Color(0.15, 0.25, 0.75), (g["lane"] as Vector3) + Vector3(0, BALL_R, 5.0))

func _tick_bowling(delta: float) -> void:
	var lane: Vector3 = g["lane"]
	panel.frames = _bowl_sheet()
	panel.score = "%d" % bowl_total(g["rolls"])
	match String(g["phase"]):
		"pos":
			var v := _swing(delta, 0.7)
			_ball.global_position = lane + Vector3((v * 2.0 - 1.0) * 0.6, BALL_R, 5.0)
			panel.hint = "[%s] — место броска" % Settings.binding_text("interact")
		"aim":
			_swing(delta, 0.95, "w", "wdir")
			panel.hint = "[%s] — направление" % Settings.binding_text("interact")
		"roll":
			_bowl_sim(delta)
	if game == "bowling":
		panel.gauges = [_gauge("Место", float(g["v"])), _gauge("Направление", float(g["w"]), 0.46, 0.54)]
		for p in g["pins"]:
			var n: Node3D = p["n"]
			n.global_position = lane + Vector3(float(p["x"]), 0.0 if not bool(p["down"]) else 0.05 * float(p["fall"]), float(p["z"]))
			n.rotation = Vector3(-cos(float(p["a"])) * float(p["fall"]) * PI * 0.5, 0, sin(float(p["a"])) * float(p["fall"]) * -PI * 0.5)
			n.visible = not (bool(p["down"]) and String(g["phase"]) != "roll")

func _press_bowling() -> void:
	if String(g["phase"]) == "pos":
		g["phase"] = "aim"
	elif String(g["phase"]) == "aim":
		g["phase"] = "roll"
		g["rt"] = 0.0
		g["bx"] = (float(g["v"]) * 2.0 - 1.0) * 0.6
		g["bz"] = 5.0
		g["bvz"] = -8.2
		g["bvx"] = (float(g["w"]) * 2.0 - 1.0) * 0.62 + rng.randf_range(-0.03, 0.03) * (1.0 - 0.08 * Progress.skill_level("strength"))
		world.player.play_emote("wave", 0.6)
		Audio.play("jump_land", -10.0)

## ball and pins as discs: elastic impacts with friction; a pin that has moved falls
func _bowl_sim(delta: float) -> void:
	g["rt"] = float(g["rt"]) + delta
	var steps := maxi(1, ceili(delta / 0.004))
	var h := minf(delta, 0.05) / steps
	var pins: Array = g["pins"]
	for s in steps:
		var bx := float(g["bx"]) + float(g["bvx"]) * h
		var bz := float(g["bz"]) + float(g["bvz"]) * h
		if absf(bx) > 0.78 and bz > -8.9:      # the gutter
			g["bvx"] = 0.0
			bx = signf(bx) * 0.93
		g["bx"] = bx
		g["bz"] = bz
		for p in pins:
			if bool(p["down"]) and float(p["fall"]) >= 1.0 and absf(float(p["vx"])) + absf(float(p["vz"])) < 0.05:
				continue
			p["x"] = float(p["x"]) + float(p["vx"]) * h
			p["z"] = float(p["z"]) + float(p["vz"]) * h
			p["vx"] = float(p["vx"]) * (1.0 - 1.9 * h)
			p["vz"] = float(p["vz"]) * (1.0 - 1.9 * h)
			if bool(p["down"]):
				p["fall"] = minf(1.0, float(p["fall"]) + h * 5.0)
			if absf(bx) < 0.9 and bz > -11.0:
				_impact(g, "bx", "bz", "bvx", "bvz", 6.5, BALL_R, p)
		for i in pins.size():
			for j in range(i + 1, pins.size()):
				var a: Dictionary = pins[i]
				var b: Dictionary = pins[j]
				# a lying pin sweeps wider than a standing one
				_impact(a, "x", "z", "vx", "vz", 1.5, PIN_R * (1.0 + 0.9 * float(a["fall"])), b)
	_ball.global_position = (g["lane"] as Vector3) + Vector3(float(g["bx"]), BALL_R - (0.06 if absf(float(g["bx"])) > 0.9 else 0.0), maxf(float(g["bz"]), -10.4))
	_ball.rotate_x(float(g["bvz"]) * delta / BALL_R)
	_ball.visible = float(g["bz"]) > -10.4
	if float(g["bz"]) < -9.0 and not g.has("crash") and pins.any(func(p: Dictionary) -> bool: return bool(p["down"])):
		g["crash"] = true
		Audio.play("crash_light", -4.0)
	if float(g["rt"]) > 3.4:
		_bowl_done()

func _impact(a: Dictionary, ax: String, az: String, avx: String, avz: String, ma: float, ra: float, p: Dictionary) -> void:
	var dx := float(p["x"]) - float(a[ax])
	var dz := float(p["z"]) - float(a[az])
	var rr := ra + PIN_R * (1.0 + 0.9 * float(p["fall"]))
	var d2 := dx * dx + dz * dz
	if d2 >= rr * rr or d2 < 0.000001:
		return
	var d := sqrt(d2)
	var nx := dx / d
	var nz := dz / d
	var rel := (float(a[avx]) - float(p["vx"])) * nx + (float(a[avz]) - float(p["vz"])) * nz
	if rel <= 0.0:
		return
	var mp := 1.5
	var j := 1.62 * rel / (1.0 / ma + 1.0 / mp)
	a[avx] = float(a[avx]) - j / ma * nx
	a[avz] = float(a[avz]) - j / ma * nz
	p["vx"] = float(p["vx"]) + j / mp * nx
	p["vz"] = float(p["vz"]) + j / mp * nz
	for q: Dictionary in [a, p]:
		if q.has("fall") and not bool(q["down"]) and rel > 0.12:
			q["down"] = true
			q["a"] = atan2(float(q["vx"]), float(q["vz"]))

func _bowl_done() -> void:
	var pins: Array = g["pins"]
	g.erase("crash")
	var n := pins.filter(func(p: Dictionary) -> bool: return bool(p["down"])).size()
	for p in pins:
		if bool(p["down"]) and is_instance_valid(p["n"]):
			(p["n"] as Node).queue_free()
	g["pins"] = pins.filter(func(p: Dictionary) -> bool: return not bool(p["down"]))
	(g["rolls"] as Array).append(n)
	g["in_frame"] = int(g["in_frame"]) + 1
	var left := (g["pins"] as Array).size()
	var fr := int(g["frame"])
	if left == 0:
		world.hud.big_message("СТРАЙК!" if int(g["in_frame"]) == 1 else "СПЭР!", Color(1.0, 0.85, 0.3), 1.4)
	var next := left == 0 or int(g["in_frame"]) >= 2
	if fr == 9:
		# the last frame: a strike or a spare earns the extra throws
		var last := bowl_last(g["rolls"])
		if last.size() >= 3 or (last.size() == 2 and int(last[0]) + int(last[1]) < 10):
			_bowl_end()
			return
		if left == 0:
			_rack()
		else:
			_bowl_ready()
		return
	if next:
		g["frame"] = fr + 1
		_rack()
	else:
		_bowl_ready()

func _bowl_end() -> void:
	var p := bowl_total(g["rolls"])
	Progress.add_xp(10 + p / 5, "fun")
	Progress.train("strength", 0.04)
	stop("Боулинг: %d очков.%s" % [p, _new_record("bowling", p)])

## the throws of the tenth frame
static func bowl_last(rolls: Array) -> Array:
	var i := 0
	for f in 9:
		if i >= rolls.size():
			return []
		i += 1 if int(rolls[i]) == 10 else 2
	return rolls.slice(i)

static func bowl_total(rolls: Array) -> int:
	var t := 0
	var i := 0
	for f in 10:
		if i >= rolls.size():
			break
		if int(rolls[i]) == 10:
			t += 10 + (int(rolls[i + 1]) if i + 1 < rolls.size() else 0) + (int(rolls[i + 2]) if i + 2 < rolls.size() else 0)
			i += 1
		else:
			var two := int(rolls[i]) + (int(rolls[i + 1]) if i + 1 < rolls.size() else 0)
			t += two
			if two == 10 and i + 1 < rolls.size():
				t += int(rolls[i + 2]) if i + 2 < rolls.size() else 0
			i += 2
	return t

func _bowl_sheet() -> Array:
	var out := []
	var rolls: Array = g["rolls"]
	var i := 0
	for f in 10:
		if i >= rolls.size():
			break
		if f == 9:
			var s := ""
			for r in rolls.slice(i):
				s += "X" if int(r) == 10 else str(int(r))
			out.append([s, bowl_total(rolls)])
			break
		if int(rolls[i]) == 10:
			out.append(["X", bowl_total(rolls.slice(0, i + 1)) if i + 1 >= rolls.size() else _bowl_upto(rolls, f)])
			i += 1
		else:
			var a := int(rolls[i])
			var b := int(rolls[i + 1]) if i + 1 < rolls.size() else -1
			out.append(["%d %s" % [a, "" if b < 0 else ("/" if a + b == 10 else str(b))], _bowl_upto(rolls, f)])
			i += 2
	return out

## the total after frame f (0-based)
static func _bowl_upto(rolls: Array, f: int) -> int:
	var t := 0
	var i := 0
	for k in f + 1:
		if i >= rolls.size():
			break
		if int(rolls[i]) == 10:
			for q in 3:
				t += int(rolls[i + q]) if i + q < rolls.size() else 0
			i += 1
		else:
			var two := int(rolls[i]) + (int(rolls[i + 1]) if i + 1 < rolls.size() else 0)
			t += two
			if two == 10 and i + 2 < rolls.size():
				t += int(rolls[i + 2])
			i += 2
	return t

# ================================================================== darts
func start_darts() -> void:
	if busy() or not Game.spend(5, "Дартс"):
		return
	if not _begin("darts", "Дартс", world.player.global_position, 0.0):
		return
	panel.board = true
	g["n"] = 0
	g["pts"] = 0
	g["phase"] = "x"
	g["y"] = 0.5
	g["ydir"] = 1.0

func _tick_darts(delta: float) -> void:
	var sp := 0.62 + 0.07 * int(g["n"])
	if String(g["phase"]) == "x":
		_swing(delta, sp)
	else:
		_swing(delta, sp * 1.15, "y", "ydir")
	panel.cross = Vector2(float(g["v"]) * 2.4 - 1.2, float(g["y"]) * 2.4 - 1.2)
	panel.score = "%d очк.  дротик %d / 5" % [int(g["pts"]), int(g["n"]) + 1]
	panel.hint = "[%s] — %s" % [Settings.binding_text("interact"), "остановить по горизонтали" if String(g["phase"]) == "x" else "бросок"]

func _press_darts() -> void:
	if String(g["phase"]) == "x":
		g["phase"] = "y"
		return
	var spread := 0.05 - 0.003 * Progress.skill_level("shoot")
	var p: Vector2 = panel.cross + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
	panel.hits.append(p)
	var s := dart_score(p)
	g["pts"] = int(g["pts"]) + s
	g["n"] = int(g["n"]) + 1
	world.hud.big_message(str(s) if s > 0 else "МИМО", Color(1.0, 0.9, 0.5), 0.8)
	Audio.play("jump_land", -6.0)
	if int(g["n"]) >= 5:
		var t := int(g["pts"])
		Progress.train("shoot", 0.05)
		Progress.add_xp(5 + t / 10, "fun")
		stop("Дартс: %d очков.%s" % [t, _new_record("darts", t)])
		return
	g["phase"] = "x"

static func dart_score(p: Vector2) -> int:
	var r := p.length()
	if r > 1.0:
		return 0
	if r < 0.045:
		return 50
	if r < 0.1:
		return 25
	var i := posmod(roundi((atan2(p.y, p.x) + PI / 2.0) / (TAU / 20.0)), 20)
	return int(DARTS[i]) * (2 if r > 0.94 else (3 if r > 0.57 and r < 0.63 else 1))

# ================================================================== the arcade
func start_arcade() -> void:
	if busy() or not Game.spend(2, "Игровой автомат"):
		return
	var o := world.hud._open_overlay(false)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.add_child(bg)
	var s := SnakeGame.new()
	s.anchor_left = 0.5
	s.anchor_right = 0.5
	s.anchor_top = 0.5
	s.anchor_bottom = 0.5
	s.offset_left = -290
	s.offset_right = 290
	s.offset_top = -330
	s.offset_bottom = 330
	o.add_child(s)
	s.grab_focus()
	Progress.visit("fun", "arcade")
