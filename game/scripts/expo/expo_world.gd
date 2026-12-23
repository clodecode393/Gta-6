class_name ExpoWorld
extends HallWorld
## The exhibition centre at the farm road: glass front, flags, the hall with turning stages for the player's own models, stands
## of other firms, a stage with a screen where the player speaks himself.

var _stages: Array = []          # nodes that turn
var _clock := 0.0
var _q := 0                      # which question of the speech, 0 = not speaking
var _right := 0
var _moods: Array = []

func key() -> String:
	return "expo"

func site() -> Vector3:
	return Vector3(-660, 4.0, -1660)

func origin() -> Vector3:
	return Vector3(9000, 1300, 10400)

func size() -> Vector2:
	return Vector2(30, 26)

static func dims() -> Vector3:
	return [Vector3(30, 11, 20), Vector3(38, 12, 24), Vector3(46, 14, 29)][int(Expo.st()["lv"])] if Expo.has() else Vector3(30, 11, 20)

func site_sig() -> String:
	return "%s %d %s" % [Expo.has(), int(Expo.st()["lv"]) if Expo.has() else 0, (Expo.st()["now"] as Dictionary).get("k", "") if Expo.has() else ""]

func door() -> Array:
	var c := site()
	return [Vector3(c.x + 31.0, world.gen.height_at(c.x + 31.0, c.z) + 0.5, c.z), -PI * 0.5]

const WHITE := Color(0.92, 0.94, 0.96)
const BLUE := Color(0.1, 0.35, 0.75)

func make_site(k: BuildKit) -> void:
	var lv := int(Expo.st()["lv"]) if Expo.has() else 0
	var h := 9.0 + lv * 2.0
	k.box(Vector3(-26, -3, -24), Vector3(28, 0.15, 24), Color(0.62, 0.63, 0.66))
	k.box(Vector3(-24, 0.15, -20), Vector3(18, h, 20), WHITE)
	k.box(Vector3(18, 0.15, -20), Vector3(18.6, h - 1.0, -2.2), Color(0.35, 0.6, 0.8), true, "gloss")
	k.box(Vector3(18, 0.15, 2.2), Vector3(18.6, h - 1.0, 20), Color(0.35, 0.6, 0.8), true, "gloss")
	k.box(Vector3(18, 0.15, -2.2), Vector3(18.4, 3.6, 2.2), Color(0.12, 0.2, 0.3), true, "gloss")
	for z in range(-20, 21, 4):
		k.box(Vector3(18.5, 0.15, z - 0.15), Vector3(18.9, h - 1.0, z + 0.15), Color(0.85, 0.87, 0.9), false)
	for i in 6:          # a roof like a wave
		k.box(Vector3(-25 + i * 8.0, h + sin(i * 1.05) * 1.2 + 0.4, -21), Vector3(-17 + i * 8.0, h + sin(i * 1.05) * 1.2 + 1.0, 21), BLUE if i % 2 == 0 else BLUE.lightened(0.15), false)
	k.box(Vector3(18, h - 1.0, -20.4), Vector3(23, h - 0.4, 20.4), BLUE, false)
	k.text(Expo.title(), Vector3(23.1, h + 0.6, 0), 2.0, Color(0.85, 0.95, 1.0), PI * 0.5, 280.0, true, 30.0)
	if Expo.running():
		k.box(Vector3(18.95, 4.4, -9), Vector3(19.05, 6.9, 9), Color(0.05, 0.07, 0.12), false)
		k.text(Lang.t(String(Expo.EVENTS[Expo.st()["now"]["k"]][0])), Vector3(19.1, 5.65, 0), 1.25, Color(1.0, 0.85, 0.35), PI * 0.5, 200.0, true, 17.0)
	for f in 6:
		var z2 := -17.5 + f * 7.0
		k.cyl(Vector3(26, 0.15, z2), Vector3(26, 9.5, z2), 0.08, Color(0.8, 0.82, 0.85), "metal", 8)
		k.box(Vector3(26.05, 7.6, z2), Vector3(26.1, 9.3, z2 + 2.4), Color.from_hsv(f * 0.16, 0.75, 0.9), false)
	k.flat(Rect2(28, -4, 25.2, 8), 0.02, Color(0.24, 0.25, 0.27), "matte", 2.0)
	k.lamp(Vector3(24, 5, 0), 22.0, 1.8, Color(0.95, 0.97, 1.0))
	spot(k, "door", Vector3(20.6, 0.2, 0), 4.0, func() -> String: return "Войти в выставочный центр" if Expo.has() else "Купить выставочный центр: $%s" % Life.fmt(Expo.PRICE), func() -> void:
		if Expo.has():
			go()
		else:
			world.hud.open_phone("firm", "expo"))

func entry() -> Array:
	return [Vector3(dims().x - 4.0, 0.15, 0), PI * 0.5]

func room_sig() -> String:
	var n: Dictionary = Expo.st()["now"]
	return "%d %s %s" % [int(Expo.st()["lv"]), n.get("k", ""), str(n.get("ids", []))]

func make_room(k: BuildKit, npcs: Array) -> void:
	var d := dims()
	var n: Dictionary = Expo.st()["now"]
	var ev := String(n.get("k", ""))
	shell(k, d.x, d.z, d.y, Color(0.32, 0.34, 0.4), WHITE, Color(1.0, 0.98, 0.94), 1.5)
	k.flat(Rect2(-d.x + 10.0, -2.2, d.x * 2.0 - 12.0, 4.4), 0.03, Color(0.55, 0.12, 0.16), "matte", 0.03)          # the carpet
	k.box(Vector3(d.x - 0.12, 0, -1.6), Vector3(d.x, 3.2, 1.6), Color(0.4, 0.6, 0.72), false, "gloss")
	k.text(Expo.title(), Vector3(d.x - 0.15, 5.6, 0), 1.4, BLUE, -PI * 0.5, 90.0)
	# tickets
	k.box(Vector3(d.x - 9.0, 0, 4.0), Vector3(d.x - 5.0, 1.1, 5.0), BLUE)
	k.text("Билеты", Vector3(d.x - 7.0, 2.6, 5.0), 0.6, Color(1.0, 0.85, 0.35), PI, 40.0, true)
	npcs.append([origin() + Vector3(d.x - 7.0, 0.05, 6.0), PI, "idle", "clerk"])
	# the stage with its screen
	k.box(Vector3(-d.x, 0, -8), Vector3(-d.x + 7.0, 0.8, 8), Color(0.12, 0.13, 0.17))
	for st in 3:
		k.box(Vector3(-d.x + 7.0, 0, -1.6), Vector3(-d.x + 8.5 - st * 0.5, 0.27 * (st + 1), 1.6), Color(0.2, 0.21, 0.26))
	k.box(Vector3(-d.x + 0.05, 2.0, -7), Vector3(-d.x + 0.2, 7.4, 7), Color(0.03, 0.04, 0.07), false)
	k.glow(Vector3(-d.x + 0.2, 2.15, -6.85), Vector3(-d.x + 0.24, 7.25, 6.85), Color(0.08, 0.2, 0.42) if ev != "" else Color(0.05, 0.06, 0.09))
	k.text(Lang.t(String(Expo.EVENTS[ev][0])) if ev != "" else Lang.t("Скоро новая выставка"), Vector3(-d.x + 0.3, 5.2, 0), 1.3, Color.WHITE, PI * 0.5, 90.0, true, 12.5)
	k.box(Vector3(-d.x + 5.2, 0.8, -0.35), Vector3(-d.x + 5.8, 1.9, 0.35), BLUE)
	for sp in 4:
		k.cyl(Vector3(-d.x + 8.0, d.y - 0.6, -6.0 + sp * 4.0), Vector3(-d.x + 7.4, d.y - 1.2, -6.0 + sp * 4.0), 0.22, Color(0.1, 0.1, 0.12), "metal", 10)
	# places for the stands on both sides of the carpet
	var ids: Array = n.get("ids", [])
	var spots := Expo.room()
	var side := spots / 2
	var pitch := (d.x * 2.0 - 24.0) / side
	for i in spots:
		var s := -1.0 if i % 2 == 0 else 1.0
		var x := d.x - 14.0 - (i / 2) * pitch - pitch * 0.25
		var z := s * (d.z * 0.5 + 1.0)
		if ev == "forum":
			for r in 3:
				for c in 4:
					k.box(Vector3(x - 1.6 + c * 1.0, 0, z - 1.6 + r * 1.5), Vector3(x - 1.0 + c * 1.0, 0.48, z - 1.0 + r * 1.5), Color(0.5, 0.12, 0.16))
					k.box(Vector3(x - 1.6 + c * 1.0 + 0.5, 0.48, z - 1.6 + r * 1.5), Vector3(x - 1.0 + c * 1.0, 1.05, z - 1.0 + r * 1.5), Color(0.5, 0.12, 0.16), false)
			continue
		k.cyl(Vector3(x, 0, z), Vector3(x, 0.25, z), minf(pitch * 0.46, 4.6), Color(0.88, 0.9, 0.93), "gloss", 28, true)
		k.cyl(Vector3(x, 0.02, z), Vector3(x, 0.12, z), minf(pitch * 0.46, 4.6) + 0.12, BLUE, "gloss", 28)
		if i < ids.size():
			var sp2 := VehicleCatalog.spec(String(ids[i]))
			k.box(Vector3(x - 1.2, 0, s * (d.z * 0.5 - 4.4) - 0.1), Vector3(x + 1.2, 1.25, s * (d.z * 0.5 - 4.4) + 0.1), Color(0.1, 0.12, 0.17))
			k.text(String(sp2["name"]), Vector3(x, 0.98, s * (d.z * 0.5 - 4.4) - s * 0.12), 0.24, Color.WHITE, 0.0 if s < 0.0 else PI, 30.0, true, 2.3)
			k.text("%d км/ч • $%s" % [Atelier.top_kmh(sp2), Life.fmt(int(sp2.get("price", 0)))], Vector3(x, 0.6, s * (d.z * 0.5 - 4.4) - s * 0.12), 0.18, Color(1.0, 0.85, 0.35), 0.0 if s < 0.0 else PI, 25.0, true, 2.3)
			npcs.append([origin() + Vector3(x + 2.0, 0.05, s * (d.z * 0.5 - 4.0)), 0.0 if s < 0.0 else PI, "idle", "seller"])
		elif ev == "tech":
			_gadget(k, i, Vector3(x, 0.25, z), s)
		elif ev != "":
			_booth(k, i, Vector3(x, 0.25, z), s)
			npcs.append([origin() + Vector3(x - 1.2, 0.3, z - s * 2.4), 0.0 if s < 0.0 else PI, "talk", "seller"])
	if ev != "":
		for g in clampi(int(Expo.guests() / 700.0), 3, 12 if Settings.ped_count() > 25 else 6):
			npcs.append([origin() + Vector3(d.x - 13.0 - fmod(g * 7.3, d.x * 2.0 - 26.0), 0.05, (2.9 if g % 2 == 0 else -2.9)), g * 1.7, ["idle", "talk", "phone"][g % 3], "guest"])
	npcs.append([origin() + Vector3(d.x - 4.0, 0.05, -4.0), PI * 0.5, "idle", "guard"])

func _booth(k: BuildKit, i: int, p: Vector3, s: float) -> void:
	var c := Color.from_hsv(fposmod(i * 0.23, 1.0), 0.65, 0.85)
	k.box(p + Vector3(-2.4, 0, s * 2.2 - 0.1), p + Vector3(2.4, 2.8, s * 2.2 + 0.1), c)
	k.text(Robo.FIRMS[i % Robo.FIRMS.size()], p + Vector3(0, 2.3, s * 2.07), 0.42, Color.WHITE, PI if s > 0.0 else 0.0, 35.0, true, 4.4)
	k.box(p + Vector3(-1.6, 0, -s * 0.6 - 0.35), p + Vector3(1.6, 1.0, -s * 0.6 + 0.35), Color(0.94, 0.95, 0.97))
	for j in 4:
		k.box(p + Vector3(-1.3 + j * 0.75, 1.0, -s * 0.6 - 0.18), p + Vector3(-0.95 + j * 0.75, 1.3, -s * 0.6 + 0.18), c.lightened(0.2 * (j % 2)), false)

func _gadget(k: BuildKit, i: int, p: Vector3, s: float) -> void:
	match i % 4:
		0:          # a robot arm
			k.cyl(p, p + Vector3(0, 0.6, 0), 0.6, Color(0.2, 0.2, 0.23), "metal", 16)
			k.beam(p + Vector3(0, 0.6, 0), p + Vector3(0.2, 2.2, 0), 0.32, Color(0.95, 0.5, 0.1), "gloss")
			k.beam(p + Vector3(0.2, 2.2, 0), p + Vector3(1.7, 2.4, -s * 0.6), 0.24, Color(0.95, 0.5, 0.1), "gloss")
		1:          # a satellite
			k.box(p + Vector3(-0.5, 1.2, -0.5), p + Vector3(0.5, 2.4, 0.5), Color(0.85, 0.7, 0.3), false, "metal")
			for sx: float in [-1.0, 1.0]:
				k.box(p + Vector3(minf(sx * 0.6, sx * 2.6), 1.5, -0.04), p + Vector3(maxf(sx * 0.6, sx * 2.6), 2.2, 0.04), Color(0.12, 0.2, 0.5), false, "gloss")
			k.cyl(p, p + Vector3(0, 1.2, 0), 0.08, Color(0.6, 0.62, 0.66), "metal", 8)
		2:          # screens
			for j in 3:
				k.box(p + Vector3(-2.2 + j * 1.5, 0.9, -0.05), p + Vector3(-0.9 + j * 1.5, 2.1, 0.05), Color(0.04, 0.05, 0.07), false)
				k.glow(p + Vector3(-2.12 + j * 1.5, 0.98, -s * 0.08 - 0.01), p + Vector3(-0.98 + j * 1.5, 2.02, -s * 0.08 + 0.01), Color.from_hsv(0.5 + j * 0.12, 0.7, 0.9))
		_:          # a server in glass
			k.box(p + Vector3(-0.7, 0, -0.5), p + Vector3(0.7, 2.2, 0.5), Color(0.08, 0.09, 0.12), false, "gloss")
			for j2 in 6:
				k.glow(p + Vector3(-0.6, 0.3 + j2 * 0.3, -s * 0.52 - 0.01), p + Vector3(0.6, 0.36 + j2 * 0.3, -s * 0.52 + 0.01), Color(0.2, 0.9, 0.6))
	var t := Works.techs().keys()
	var nm := Lang.t(String(Works.TREE[t[i % t.size()]][0])) if not t.is_empty() else Robo.title()
	k.text(nm, p + Vector3(0, 0.45, -s * 2.4), 0.3, Color.WHITE, 0.0 if s < 0.0 else PI, 30.0, true, 4.5)

func alive(n: Node3D) -> void:
	_stages.clear()
	var d := dims()
	var now: Dictionary = Expo.st()["now"]
	var ids: Array = now.get("ids", [])
	var pitch := (d.x * 2.0 - 24.0) / (Expo.room() / 2)
	for i in mini(ids.size(), Expo.room()):
		var id := String(ids[i])
		if not VehicleCatalog.all().has(id):
			continue
		var s := -1.0 if i % 2 == 0 else 1.0
		var sp := VehicleCatalog.spec(id)
		var st: Node3D
		if sp.has("atl"):
			st = AtelierBuild.statue(sp, Color(String(sp["atl"]["c1"])), Color(String(sp["atl"]["c2"])))
			if String(sp["kind"]) == "boat":
				(st.get_child(0) as Node3D).position.y += float(sp["hgt"]) * 0.42
		else:
			st = CustomCar.statue(sp, Color(String(sp["design"]["c1"])), Color(String(sp["design"]["c2"])))
		var big := maxf(float(sp["len"]), float(sp["wid"]))
		n.add_child(st)
		st.scale = Vector3.ONE * minf(minf(pitch * 0.9, 8.4) / big, 1.6 if big < 3.0 else 1.0)
		st.position = Vector3(d.x - 14.0 - (i / 2) * pitch - pitch * 0.25, 0.26, s * (d.z * 0.5 + 1.0))
		_stages.append(st)

func left() -> void:
	_stages.clear()
	_q = 0

func work(delta: float) -> void:
	_clock += delta
	for i in _stages.size():
		if is_instance_valid(_stages[i]):
			(_stages[i] as Node3D).rotation.y = _clock * 0.25 + i

func busy_now() -> bool:
	return _q > 0

func room_prompt(q: Vector3) -> Dictionary:
	var d := dims()
	if q.x > d.x - 3.0 and absf(q.z) < 2.6:
		return {"text": "На улицу", "action": "life", "cb": leave}
	if q.x < -d.x + 7.2 and absf(q.z) < 6.0:
		if not Expo.running():
			return {"text": "Объявить выставку", "action": "life", "cb": func() -> void: world.hud.open_phone("firm", "expo")}
		if int(Expo.st()["now"]["talk"]) > 0:
			return {"text": "Вы уже выступили: верных ответов %d из 3" % int(Expo.st()["now"]["talk"])}
		return {"text": "Выступить перед публикой", "action": "life", "cb": speech}
	if absf(q.x - d.x + 7.0) < 3.0 and q.z > 1.8 and q.z < 5.2:
		return {"text": "Гостей сегодня: %s • билет $%d" % [Life.fmt(int(float(Expo.st()["now"]["guests"]))), int(Expo.st()["now"]["fee"])] if Expo.running() else "Касса закрыта до следующей выставки"}
	return {}

func speech() -> void:
	_q = 1
	_right = 0
	_moods = Expo.MOODS.duplicate()
	_moods.shuffle()
	_ask()

func _ask() -> void:
	if _q > 3 or not Expo.running() or not inside():
		_q = 0
		if Expo.running():
			Expo.said(_right)
			Audio.play("mission_pass" if _right >= 2 else "notify", -6.0)
			world.hud.notify("Верно: %d из 3. %s" % [_right, Lang.t("Зал аплодирует, гостей станет больше!" if _right >= 2 else "Бывает и лучше.")], 5.0, UIStyle.MONEY if _right >= 2 else Color.WHITE)
		return
	var m: Array = _moods[_q - 1]
	var order := [0, 1, 2]
	order.shuffle()
	var items := [{"text": Lang.t(String(m[0])), "disabled": true}]
	var picked := [false]
	for a: int in order:
		items.append({"text": String(m[1][a]), "act": func() -> void:
			picked[0] = true
			world.hud.close_menu()
			if a == 0:
				_right += 1
				Audio.play("checkpoint", -8.0)
			else:
				Audio.play("ui_error", -8.0)
			_q += 1
			_ask.call_deferred()})
	world.hud.open_menu("Вопрос %d из 3" % _q, items, func() -> void:
		if not picked[0]:
			_q = 0)
