class_name Contests
extends Node3D
## Car contests: the drag strip on the airfield, drift points on the apron, time trials against the clock and the
## car show. They are driven in the player's own car (or whatever he came in), prizes go to the account.

const DRAG_LEN := 402.0
const TRIALS := [
	{"id": "trial_bay", "name": "Тайм-аттак «Набережная»", "start": Vector3(1440, 0, -480), "pts": [Vector3(2040, 0, -480), Vector3(2040, 0, 840), Vector3(1440, 0, 840)], "prize": 1800},
	{"id": "trial_center", "name": "Тайм-аттак «Небоскрёбы»", "start": Vector3(-240, 0, -240), "pts": [Vector3(480, 0, -240), Vector3(480, 0, 360), Vector3(-360, 0, 360)], "prize": 1400},
	{"id": "trial_west", "name": "Тайм-аттак «Палм-Вэлли»", "start": Vector3(-2280, 0, 600), "pts": [Vector3(-1560, 0, 600), Vector3(-1560, 0, 1200), Vector3(-2280, 0, 1200)], "prize": 1200},
]

var world: GameWorld
var fun: Fun
var on := ""                    # running contest
var s := {}
var strip := Vector3.ZERO       # start of the player's lane on the runway (heading +x)
var drift := Vector3.ZERO
var _rival: Node3D
var _marks: MeshInstance3D

func setup(w: GameWorld, f: Fun) -> void:
	world = w
	fun = f
	for sp in w.gen.specials:
		if String(sp["type"]) == "airport":
			var rw: Rect2 = sp["runway"]
			strip = Vector3(rw.position.x + 260.0, 0, rw.get_center().y + 6.0)
			strip.y = w.gen.height_at(strip.x, strip.z)
			var ap: Rect2 = sp["apron"]
			drift = Vector3(ap.position.x + 110.0, 0, ap.end.y - 80.0)
			drift.y = w.gen.height_at(drift.x, drift.z)
	if strip != Vector3.ZERO:
		_point("drag", strip, 7.0, "Драг-рейсинг 402 м: взнос $200", start_drag)
		_point("drift", drift, 9.0, "Дрифт: 60 секунд, взнос $150", start_drift)
		_draw_marks()
	for t in TRIALS:
		var tr: Dictionary = t
		_point(String(t["id"]), _trial_start(tr)[0], 7.0, "%s: взнос $100" % t["name"], func() -> void: start_trial(tr))
	var m := _show_poi()
	if not m.is_empty():
		_point("show", m["at"], 7.0, "Автошоу: показать свою машину", start_show)

func _point(id: String, p: Vector3, r: float, text: String, act: Callable) -> void:
	world.life.add_point("contest_" + id, p, r, func() -> String: return (text if world.player.vehicle != null and world.player.vehicle.kind in ["car", "bike"] else text + " (нужна машина)") if on == "" else "", act)
	(world.life.points.back() as Dictionary)["car"] = true

func _show_poi() -> Dictionary:
	var p: Dictionary = world.gen.poi_by_id.get("mall_mirado", {})
	if p.is_empty():
		return {}
	var f: Vector2 = p.get("face", Vector2(0, 1))
	var at := (p["pos"] as Vector3) + Vector3(f.x, 0, f.y) * 9.0
	var side := Vector3(-f.y, 0, f.x) * 14.0
	return {"at": at + side, "f": f}

func phone_list() -> Array:
	var out := []
	if strip != Vector3.ZERO:
		out.append({"name": "Драг-рейсинг", "text": "402 м на взлётной полосе • рекорд %s" % _sec(Progress.best("drag_ms")), "pos": strip})
		out.append({"name": "Дрифт", "text": "Рекорд: %d очков" % Progress.best("drift"), "pos": drift})
	for t in TRIALS:
		out.append({"name": t["name"], "text": "Приз до $%d%s" % [int(t["prize"]), "  ✓" if (Game.life["fun"]["wins"] as Dictionary).has(t["id"]) else ""], "pos": _trial_start(t)[0]})
	var m := _show_poi()
	if not m.is_empty():
		out.append({"name": "Автошоу у «Мирадо Плаза»", "text": "Раз в день • судят цену, тюнинг и состояние", "pos": m["at"]})
	return out

func _sec(ms: int) -> String:
	return "нет" if ms <= 0 else "%.2f с" % ((100000 - ms) / 1000.0)       # (records grow: stored as 100 s minus the time)

## chalk on the concrete: the drag lanes and the drift ring
func _draw_marks() -> void:
	var mb := MeshBuilder.new()
	mb.col = Color(0.95, 0.95, 0.9)
	var y := 0.06
	for z: float in [-10.0, -4.0, 2.0]:
		mb.add_box(strip + Vector3(0, 0, z + 1.0), strip + Vector3(DRAG_LEN, y, z + 1.15), false)
	for q in [[0.0, Color(0.95, 0.95, 0.9)], [DRAG_LEN, Color(0.95, 0.2, 0.2)]]:
		mb.col = q[1]
		mb.add_box(strip + Vector3(float(q[0]) + 2.4, 0, -9.0), strip + Vector3(float(q[0]) + 3.0, y, 3.0), false)
	mb.col = Color(1.0, 0.6, 0.15)
	for k in 48:
		var a := TAU * k / 48.0
		var p := drift + Vector3(cos(a), 0, sin(a)) * 58.0
		mb.add_box(p - Vector3(0.8, 0, 0.8), p + Vector3(0.8, y, 0.8), false)
	_marks = MeshInstance3D.new()
	_marks.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	_marks.visibility_range_end = 900.0
	add_child(_marks)

# ================================================================== common
func _ready_car(fee: int, what: String) -> Vehicle:
	var v := world.player.vehicle
	if on != "" or fun.game != "":
		return null
	if v == null or not v.kind in ["car", "bike"] or v.is_bicycle():
		Game.notify.emit("Нужна машина или мотоцикл.", 2.5)
		return null
	if world.missions.active != null or world.jobs.active():
		Game.notify.emit("Сначала закончите %s." % ("миссию" if world.missions.active != null else "смену (J)"), 2.5)
		return null
	if Game.wanted > 0:
		Game.notify.emit("Вас ищет полиция — организаторы разбегаются.", 2.5)
		return null
	if fee > 0 and not Game.spend(fee, what):
		return null
	return v

func _place(v: Vehicle, p: Vector3, yaw: float) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.6, 0))
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	world.player.yaw = yaw

func finish(text: String, col := Color(1, 0.8, 0.5)) -> void:
	on = ""
	s = {}
	world.hud.set_objective("")
	world.jobs._set_beacons([])
	world.player.input_enabled = not world.hud.menu_open()
	if is_instance_valid(_rival):
		_rival.queue_free()
	_rival = null
	if text != "":
		world.hud.notify(text, 6.0, col)

func _win(id: String, prize: int, what: String) -> void:
	Bank.credit(prize, what)
	Progress.count("contest_won")
	Progress.add_xp(30 + prize / 40, "drive")
	Progress.add_rep(1)
	(Game.life["fun"]["wins"] as Dictionary)[id] = int((Game.life["fun"]["wins"] as Dictionary).get(id, 0)) + 1
	Audio.play("mission_pass", -4.0)

func _physics_process(delta: float) -> void:
	if on == "":
		return
	var pl := world.player
	if pl.vehicle == null or pl.dead or world.respawning or world.missions.active != null:
		finish("Соревнование прервано.")
		return
	s["t"] = float(s["t"]) + delta
	call("_tick_" + on, delta, pl.vehicle)

func _unhandled_input(event: InputEvent) -> void:
	if on != "" and event.is_action_pressed("cancel_job"):
		get_viewport().set_input_as_handled()
		finish("Вы сошли с дистанции.")

# ================================================================== drag racing
func start_drag() -> void:
	var v := _ready_car(200, "Взнос: драг-рейсинг")
	if v == null:
		return
	var mine := VehicleCatalog.spec(v.model_id)
	# somebody of the same class
	var pool := VehicleCatalog.ids().filter(func(id: Variant) -> bool:
		var q := VehicleCatalog.spec(String(id))
		return String(q["kind"]) == "car" and not q.has("siren") and not q.has("own") and absf(float(q["top"]) - float(mine["top"])) < 35.0 and String(id) != v.model_id)
	var rm := String(pool[randi() % pool.size()]) if not pool.is_empty() else "mirado"
	_place(v, strip, -PI * 0.5)
	on = "drag"
	s = {"t": 0.0, "phase": "tree", "rival": rm, "rx": 0.0, "rv": 0.0, "go": 3.0 + randf() * 1.2, "lights": 0, "react": -1.0, "rt": randf_range(0.18, 0.42)}
	_rival = Node3D.new()
	add_child(_rival)
	LifeInteriors.show_car(_rival, {"model": rm, "color": Color.from_hsv(randf(), 0.75, 0.75).to_html(false)}, Vector3.ZERO, 0.0)
	_rival.global_position = strip + Vector3(0, 0.05, -6.0)
	_rival.rotation.y = -PI * 0.5
	world.hud.notify("Соперник: %s. Ждите зелёный — раньше нельзя!" % VehicleCatalog.spec(rm)["name"], 4.0)

## the rival's car on the strip: the same engine and drag as in Vehicle, one step
static func drag_step(spec: Dictionary, v: float, dt: float) -> float:
	var r := v / (float(spec["top"]) / 3.6)
	var a := float(spec["power"]) / float(spec["mass"]) * (clampf(1.0 - pow(r, 3.0), 0.0, 1.0) * (1.0 + 0.6 * clampf(1.0 - v / 8.0, 0.0, 1.0)) - 0.15 * r * r)
	return maxf(0.0, v + (minf(a, 9.8 * float(spec["grip"]) * 0.8) - 0.04 * v) * dt)

func _tick_drag(delta: float, v: Vehicle) -> void:
	var t := float(s["t"])
	var x := v.global_position.x - strip.x
	match String(s["phase"]):
		"tree":
			var n := clampi(int(t), 0, 3)
			if n > int(s["lights"]) and t < float(s["go"]):
				s["lights"] = n
				world.hud.big_message("● ".repeat(n), Color(1.0, 0.7, 0.1), 1.1)
				Audio.play("beep_low", -4.0)
			if x > 1.2:
				finish("Фальстарт! Взнос потерян.", Color(1, 0.4, 0.3))
				world.hud.big_message("ФАЛЬСТАРТ", Color(1, 0.3, 0.2), 1.6)
				return
			if t >= float(s["go"]):
				s["phase"] = "run"
				s["t0"] = t
				world.hud.big_message("● ЗЕЛЁНЫЙ!", Color(0.3, 1.0, 0.4), 1.0)
				Audio.play("beep_high", -2.0)
		"run":
			var tt := t - float(s["t0"])
			if float(s["react"]) < 0.0 and x > 0.4:
				s["react"] = tt
			if tt > float(s["rt"]):
				s["rv"] = drag_step(VehicleCatalog.spec(String(s["rival"])), float(s["rv"]), delta)
				s["rx"] = float(s["rx"]) + float(s["rv"]) * delta
			var rx := float(s["rx"])
			_rival.global_position.x = strip.x + rx
			_rival.visible = rx < DRAG_LEN + 250.0
			if rx >= DRAG_LEN and not s.has("rdone"):
				s["rdone"] = tt
			world.hud.set_objective("Драг: %d м  •  %.2f с  •  соперник %s%d м" % [int(DRAG_LEN - x), tt, "+" if rx > x else "−", absi(int(rx - x))])
			if x >= DRAG_LEN:
				var won := not s.has("rdone")
				var react := maxf(float(s["react"]), 0.0)
				var rec := Progress.record("drag_ms", 100000 - int(tt * 1000.0))
				Progress.train("drive", 0.15)
				var msg := "402 м за %.2f с, реакция %.2f с, на финише %d км/ч.%s" % [tt, react, int(absf(v.speed) * 3.6), " Личный рекорд!" if rec else ""]
				if won:
					_win("drag", 700, "Победа: драг-рейсинг")
				world.hud.big_message("ПОБЕДА! +$700" if won else "СОПЕРНИК БЫСТРЕЕ", Color(0.4, 1.0, 0.5) if won else Color(1, 0.6, 0.3), 2.5)
				finish(msg)
			elif tt > 60.0 or absf(v.global_position.z - strip.z) > 40.0:
				finish("Вы сошли с дистанции.")

# ================================================================== drifting
func start_drift() -> void:
	var v := _ready_car(150, "Взнос: дрифт")
	if v == null:
		return
	_place(v, drift, 0.0)
	on = "drift"
	s = {"t": 0.0, "pts": 0.0, "run": 0.0, "out": 0.0}
	world.hud.notify("60 секунд: чем больше угол и скорость, тем больше очков. Не покидайте круг! Ручник — пробел.", 5.0)

func _tick_drift(delta: float, v: Vehicle) -> void:
	var left := 60.0 - float(s["t"])
	var vel := v.linear_velocity
	vel.y = 0.0
	var sp := vel.length()
	var ang := 0.0
	if sp > 4.0:
		ang = absf(vel.normalized().signed_angle_to(-v.global_basis.z, Vector3.UP))
		if ang > PI * 0.6:
			ang = 0.0        # (going backwards is no drift)
	var d := Vector2(v.global_position.x - drift.x, v.global_position.z - drift.z).length()
	if d > 60.0:
		s["out"] = float(s["out"]) + delta
		s["run"] = 0.0
		if float(s["out"]) > 6.0:
			finish("Вы покинули площадку.")
			return
	else:
		s["out"] = 0.0
		if ang > 0.2:
			s["run"] = float(s["run"]) + delta
			s["pts"] = float(s["pts"]) + sp * minf(ang, 1.2) * delta * 6.0 * (1.0 + minf(float(s["run"]), 5.0) * 0.2)
		else:
			s["run"] = maxf(0.0, float(s["run"]) - delta * 2.0)
	world.hud.set_objective("Дрифт: %d очк.  •  угол %d°  •  ×%.1f  •  %d с%s" % [int(s["pts"]), int(rad_to_deg(ang)), 1.0 + minf(float(s["run"]), 5.0) * 0.2, ceili(left), "  •  ВЕРНИТЕСЬ В КРУГ" if d > 60.0 else ""])
	if left <= 0.0:
		var p := int(s["pts"])
		var prize := 2000 if p >= 4000 else (900 if p >= 2200 else (350 if p >= 1000 else 0))
		var rec := Progress.record("drift", p)
		Progress.train("drive", minf(p / 8000.0, 0.4))
		if prize > 0:
			_win("drift", prize, "Приз: дрифт")
		world.hud.big_message("%d ОЧКОВ" % p, Color(1.0, 0.8, 0.3), 2.5)
		finish("Дрифт: %d очков%s.%s Золото — 4000, серебро — 2200, бронза — 1000." % [p, ", приз $%d" % prize if prize > 0 else "", " Личный рекорд!" if rec else ""])

# ================================================================== against the clock
var _starts := {}

func _trial_start(t: Dictionary) -> Array:
	if not _starts.has(t["id"]):
		_starts[t["id"]] = world.activities._race_start_calc(t)
	return _starts[t["id"]]

func start_trial(t: Dictionary) -> void:
	var v := _ready_car(100, "Взнос: " + String(t["name"]))
	if v == null:
		return
	var st := _trial_start(t)
	_place(v, st[0], float(st[1]))
	var pts := [st[0]]
	pts.append_array(t["pts"])
	var cps: Array = world.missions._race_route(pts)
	cps.append(st[0])
	var L := 0.0
	var last: Vector3 = st[0]
	for c in cps:
		L += (c as Vector3).distance_to(last)
		last = c
	on = "trial"
	s = {"t": -3.0, "def": t, "cps": cps, "i": 0, "len": L, "cnt": 4, "gold": L / 30.0, "silver": L / 24.0, "bronze": L / 18.0}
	world.player.input_enabled = false
	world.hud.notify("Круг %.1f км. Золото — %d с, серебро — %d с, бронза — %d с." % [L / 1000.0, int(s["gold"]), int(s["silver"]), int(s["bronze"])], 5.0)

func _tick_trial(_delta: float, v: Vehicle) -> void:
	var t := float(s["t"])
	if t < 0.0:
		var n := ceili(-t)
		if n < int(s["cnt"]):
			s["cnt"] = n
			world.hud.big_message(str(n), Color.WHITE, 0.9)
			Audio.play("beep_low", -4.0)
		return
	if not s.has("go"):
		s["go"] = true
		world.player.input_enabled = true
		world.hud.big_message("СТАРТ!", Color(0.3, 1.0, 0.4), 1.0)
		Audio.play("beep_high", -2.0)
	var cps: Array = s["cps"]
	var i := int(s["i"])
	var cp: Vector3 = cps[i]
	world.hud.set_objective("%s: точка %d / %d  •  %.1f с" % [s["def"]["name"], i + 1, cps.size(), t], cp)
	world.jobs._set_beacons([[cp, 5.0, 6.0, Color(1.0, 0.85, 0.2)]])
	if v.global_position.distance_to(cp) < 16.0:
		s["i"] = i + 1
		Audio.play("checkpoint", -4.0)
		if i + 1 >= cps.size():
			var def: Dictionary = s["def"]
			var prize := int(def["prize"]) if t <= float(s["gold"]) else (int(def["prize"]) / 2 if t <= float(s["silver"]) else (int(def["prize"]) / 4 if t <= float(s["bronze"]) else 0))
			var rec := Progress.record(String(def["id"]), maxi(1, 1000000 - int(t * 1000.0)))
			Progress.train("drive", 0.25)
			if prize > 0:
				_win(String(def["id"]), prize, "Приз: " + String(def["name"]))
			world.hud.big_message("%.1f с" % t, Color(1.0, 0.85, 0.3), 2.5)
			finish("%s: %.1f с%s.%s" % [def["name"], t, ", приз $%d" % prize if prize > 0 else " — без приза", " Личный рекорд!" if rec else ""])
	elif t > float(s["bronze"]) * 3.0:
		finish("Время вышло.")

# ================================================================== the car show
## what the judges see: 0..100
static func show_score(rec: Dictionary) -> int:
	var worth := float(CarMarket.list_price(String(rec["model"])))
	var p := clampf(log(maxf(worth, 8000.0) / 8000.0) / log(400.0), 0.0, 1.0) * 42.0
	var u: Dictionary = rec.get("upgrades", {})
	for k in ["engine", "turbo", "brakes", "suspension"]:
		p += int(u.get(k, 0)) * 3.0
	p += 7.0 if String(u.get("neon", "")) != "" else 0.0
	p += 4.0 if u.has("rims") else 0.0
	p += 3.0 if u.has("tint") else 0.0
	return clampi(int(p * lerpf(0.45, 1.0, CarMarket.condition(rec)) + 6.0), 0, 100)

func start_show() -> void:
	var v := _ready_car(0, "")
	if v == null:
		return
	if v.owned_id < 0 or Game.get_owned_vehicle(v.owned_id).is_empty():
		Game.notify.emit("На автошоу показывают только свои машины.", 3.0)
		return
	var f: Dictionary = Game.life["fun"]
	if int(f.get("show_day", 0)) == Game.day:
		Game.notify.emit("Сегодня вы уже участвовали. Приезжайте завтра.", 3.0)
		return
	f["show_day"] = Game.day
	world.spawner.save_owned_state()
	var rec := Game.get_owned_vehicle(v.owned_id)
	var list := [[show_score(rec), CarMarket.title(rec) + " (вы)", true]]
	var ids := VehicleCatalog.ids().filter(func(id: Variant) -> bool: return String(VehicleCatalog.spec(String(id))["kind"]) == "car" and not VehicleCatalog.spec(String(id)).has("siren") and not VehicleCatalog.spec(String(id)).has("own"))
	for k in 5:
		list.append([randi_range(22, 82), String(VehicleCatalog.spec(String(ids[randi() % ids.size()]))["name"]), false])
	list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var place := 0
	var items := []
	for i in list.size():
		items.append({"text": "%d. %s — %d баллов" % [i + 1, list[i][1], int(list[i][0])], "disabled": not bool(list[i][2]), "act": func() -> void: world.hud.close_menu()})
		if bool(list[i][2]):
			place = i + 1
	var prize: int = [3000, 1200, 500, 0, 0, 0][place - 1]
	if place == 1:
		_win("show", prize, "Гран-при автошоу")
	elif prize > 0:
		Bank.credit(prize, "Приз автошоу")
	Progress.record("show", int(list[place - 1][0]))
	items.append({"text": "Приз: $%d" % prize if prize > 0 else "Без приза. Судьи советуют: тюнинг, ремонт и подсветка.", "disabled": true, "act": func() -> void: pass})
	world.hud.open_menu("Автошоу: %d-е место" % place, items)
