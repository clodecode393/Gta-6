class_name GrowBuild
extends RefCounted
## What stands on plots that belong to nobody yet but are not empty: a house that somebody else is building (it grows from
## day to day, with a crane, scaffolding and workers) and festivals.

const CONC := Color(0.66, 0.65, 0.62)
const STEEL := Color(0.62, 0.64, 0.67)
const YELLOW := Color(0.96, 0.75, 0.12)
const WOOD := Color(0.55, 0.4, 0.26)
const DARK := Color(0.1, 0.11, 0.14)

static func works(kit: BuildKit, p: Dictionary, id: String) -> Dictionary:
	var s := CityGrow.site(id)
	var b: Dictionary = s["b"]
	var f := CityGrow.part(id)
	EmpireWorld.empty(kit, p, false, id)
	var hd := float(p["d"]) * 0.5
	var tall := Tower.height(b) if Tower.is_one(b) else (6.0 + Firm.floors(b) * 3.3 if String(b["kind"]) == "hotel" else 13.0)
	var hx := 13.0 if Tower.is_one(b) else 20.0
	var hz := 13.0 if Tower.is_one(b) else 10.0
	var c := Vector3(0, 0, -hd + 23.0)
	# the pit, then the frame: floors on pillars, the lower ones have got their walls already
	kit.box(c + Vector3(-hx - 2.0, 0, -hz - 2.0), c + Vector3(hx + 2.0, 0.3, hz + 2.0), CONC.darkened(0.15))
	var n := int(f * tall / 3.5)
	for i in n:
		var y := 0.3 + i * 3.5
		for x in 4:
			for z in 3:
				var q := c + Vector3(lerpf(-hx + 0.6, hx - 0.6, x / 3.0), y, lerpf(-hz + 0.6, hz - 0.6, z / 2.0))
				kit.box(q - Vector3(0.35, 0, 0.35), q + Vector3(0.35, 3.3, 0.35), CONC, i < 2)
		kit.box(c + Vector3(-hx, y + 3.2, -hz), c + Vector3(hx, y + 3.5, hz), CONC, i < 2)
		if i < n - 3:
			kit.box(c + Vector3(-hx + 0.1, y + 0.4, -hz + 0.05), c + Vector3(hx - 0.1, y + 2.9, hz - 0.05), Color(0.16, 0.22, 0.3), false, "gloss")
	for r in 5 if n > 0 else 0:          # bars that wait for the next floor
		var q2 := c + Vector3(lerpf(-hx + 0.6, hx - 0.6, r / 4.0), 0.3 + n * 3.5, hz - 0.6)
		kit.beam(q2, q2 + Vector3(0, 1.3, 0), 0.07, Color(0.55, 0.3, 0.2))
	# scaffolding in front
	var sh := minf(n * 3.5 + 1.0, 32.0)
	if n > 0:
		for x2 in 6:
			var px := lerpf(-hx, hx, x2 / 5.0)
			kit.beam(c + Vector3(px, 0, hz + 1.5), c + Vector3(px, sh, hz + 1.5), 0.08, STEEL)
		var y2 := 2.2
		while y2 < sh:
			kit.box(c + Vector3(-hx, y2, hz + 0.3), c + Vector3(hx, y2 + 0.08, hz + 1.6), WOOD, false)
			kit.beam(c + Vector3(-hx, y2 + 1.0, hz + 1.5), c + Vector3(hx, y2 + 1.0, hz + 1.5), 0.05, STEEL)
			y2 += 3.5
	# the crane
	var k := c + Vector3(hx + 7.0, 0, 0)
	var top := maxf(n * 3.5 + 16.0, 24.0)
	kit.box(k + Vector3(-1.6, 0, -1.6), k + Vector3(1.6, 0.6, 1.6), CONC)
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-0.7, 0.7]:
			kit.beam(k + Vector3(sx, 0.6, sz), k + Vector3(sx, top, sz), 0.16, YELLOW, "matte")
	var yy := 0.6
	var fl := 1.0
	while yy < top - 2.0:
		kit.beam(k + Vector3(-0.7 * fl, yy, 0.7), k + Vector3(0.7 * fl, yy + 2.4, 0.7), 0.08, YELLOW, "matte")
		kit.beam(k + Vector3(0.7, yy, -0.7 * fl), k + Vector3(0.7, yy + 2.4, 0.7 * fl), 0.08, YELLOW, "matte")
		yy += 2.4
		fl = -fl
	kit.box(k + Vector3(-1.0, top - 1.6, 0.8), k + Vector3(1.0, top + 0.8, 2.6), YELLOW.darkened(0.1), false)
	var tip := k + Vector3(-34.0, top + 1.2, 3.0)
	kit.beam(k + Vector3(9.0, top + 1.2, -0.8), tip, 0.5, YELLOW, "matte")
	kit.box(k + Vector3(7.4, top - 0.4, -1.6), k + Vector3(10.0, top + 1.6, 0.2), CONC, false)
	kit.beam(k + Vector3(0, top + 6.5, 0), k + Vector3(-22.0, top + 1.5, 2.0), 0.07, DARK)
	kit.beam(k + Vector3(0, top + 6.5, 0), k + Vector3(8.6, top + 1.5, -0.7), 0.07, DARK)
	kit.beam(k + Vector3(0, top + 1.0, 0), k + Vector3(0, top + 6.5, 0), 0.4, YELLOW, "matte")
	kit.ball(k + Vector3(0, top + 6.8, 0), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.2, 0.15), "glow")
	var hook := k + Vector3(-20.0, 0, 1.8)
	var hy := n * 3.5 + 5.0
	kit.beam(hook + Vector3(0, top + 1.1, 0), hook + Vector3(0, hy, 0), 0.05, DARK)
	kit.box(hook + Vector3(-1.6, hy - 0.5, -0.4), hook + Vector3(1.6, hy, 0.4), CONC, false)
	# huts, heaps, a board
	for h in 2:
		kit.box(Vector3(-24.0, h * 2.7, hd - 14.0), Vector3(-17.5, h * 2.7 + 2.6, hd - 11.0), Color(0.9, 0.9, 0.86) if h == 0 else Color(0.25, 0.5, 0.75))
		kit.box(Vector3(-22.6, h * 2.7 + 1.0, hd - 11.02), Vector3(-20.6, h * 2.7 + 2.0, hd - 10.96), Color(0.16, 0.22, 0.3), false, "gloss")
	for g in 6:
		kit.box(Vector3(14.0, 0.03 + g * 0.24, hd - 16.0), Vector3(19.0, 0.2 + g * 0.24, hd - 13.4), [WOOD, CONC][g % 2])
	kit.ball(Vector3(22.0, 0, hd - 20.0), Vector3(3.4, 1.8, 3.0), Color(0.72, 0.62, 0.45))
	var bp := Vector3(-11.6, 0, hd - 2.2)
	for sx2: float in [-2.6, 2.6]:
		kit.box(bp + Vector3(sx2 - 0.08, 0, -0.08), bp + Vector3(sx2 + 0.08, 4.8, 0.08), WOOD)
	kit.box(bp + Vector3(-3.2, 1.7, -0.06), bp + Vector3(3.2, 4.8, 0.06), Color(0.12, 0.3, 0.55), false)
	for yaw: float in [0.0, PI]:
		var o := 0.09 if yaw == 0.0 else -0.09
		kit.text("ЗДЕСЬ СТРОИТСЯ", bp + Vector3(0, 4.35, o), 0.42, YELLOW, yaw, 120.0, true, 5.8)
		kit.text("%s «%s»" % [Lang.t(String(Firm.KINDS[b["kind"]]["name"])), b["name"]], bp + Vector3(0, 3.65, o), 0.42, Color.WHITE, yaw, 120.0, true, 5.8)
		kit.text(String(s["who"]), bp + Vector3(0, 3.0, o), 0.34, Color(0.8, 0.88, 0.95), yaw, 90.0, true, 5.8)
		kit.text("Готово: %d %%" % int(f * 100.0), bp + Vector3(0, 2.3, o), 0.5, Color(0.6, 1.0, 0.7), yaw, 120.0, true, 5.8)
	kit.lamp(c + Vector3(0, 6.0, hz + 6.0), 26.0, 1.3, Color(1.0, 0.95, 0.85))
	var men := []
	for i3 in 5:
		men.append({"pos": [Vector3(-8, 0.05, hd - 18.0), Vector3(6, 0.05, hd - 22.0), Vector3(13.0, 0.05, hd - 18.0), Vector3(-16.0, 0.05, hd - 9.0), c + Vector3(4, 0.35, hz + 1.0)][i3], "yaw": i3 * 1.3, "anim": ["work", "talk", "work", "idle", "work"][i3], "role": "worker", "key": "w%d" % i3})
	return {"staff": men, "spots": [], "cars": []}

# ------------------------------------------------------------------ festivals
static func fest(kit: BuildKit, p: Dictionary, k: String, id: String) -> Dictionary:
	var hw := float(p["w"]) * 0.5
	var hd := float(p["d"]) * 0.5
	var q: Array = CityGrow.FESTS[k]
	var acc := Color(String(q[2]))
	kit.flat(Rect2(-hw, -hd, hw * 2.0, hd * 2.0), 0.03, Color(0.3, 0.46, 0.24), "matte", 0.5)
	kit.paint(Rect2(-7.0, -hd + 16.0, 14.0, hd * 2.0 - 16.0 + float(p["apron"])), 0.05, Color(0.7, 0.67, 0.6))
	# the arch at the street
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(s * 7.6 - 0.5, 0, hd - 2.0), Vector3(s * 7.6 + 0.5, 6.4, hd - 1.0), acc)
		kit.ball(Vector3(s * 7.6, 7.0, hd - 1.5), Vector3(0.9, 0.9, 0.9), acc.lightened(0.3), "gloss")
	kit.box(Vector3(-8.1, 5.0, hd - 2.0), Vector3(8.1, 6.6, hd - 1.0), acc.darkened(0.2), false)
	for yaw: float in [0.0, PI]:
		kit.text(String(q[0]), Vector3(0, 5.8, hd - (0.94 if yaw == 0.0 else 2.06)), 1.0, Color.WHITE, yaw, 200.0, true, 15.0)
	# the stage
	var z := maxf(-hd + 4.0, hd - 66.0)
	if z > -hd + 14.0:          # behind the stage: lorries of the musicians, a hedge
		for tr in 4:
			kit.box(Vector3(-13.0 + tr * 7.0, 0.9, z - 9.0), Vector3(-10.4 + tr * 7.0, 3.6, z - 2.5), [Color.WHITE, acc][tr % 2])
			kit.box(Vector3(-13.0 + tr * 7.0, 0.4, z - 11.0), Vector3(-10.4 + tr * 7.0, 2.6, z - 9.1), acc.darkened(0.3))
			for wx in 2:
				for wz: float in [-10.0, -4.0]:
					kit.cyl(Vector3(-13.05 + tr * 7.0 + wx * 2.5, 0.45, z + wz), Vector3(-12.85 + tr * 7.0 + wx * 2.5, 0.45, z + wz), 0.45, DARK, "matte", 12)
	kit.box(Vector3(-11, 0, z), Vector3(11, 1.0, z + 9.0), DARK)
	kit.box(Vector3(-11, 1.0, z), Vector3(11, 7.4, z + 0.4), Color(0.06, 0.07, 0.12))
	kit.glow(Vector3(-8.0, 2.2, z + 0.4), Vector3(8.0, 6.6, z + 0.46), acc * 0.55)
	kit.text(String(q[0]), Vector3(0, 4.6, z + 0.52), 1.3, Color.WHITE, 0.0, 120.0, true, 15.0)
	for s2: float in [-1.0, 1.0]:
		for zz: float in [z + 0.6, z + 8.6]:
			kit.beam(Vector3(s2 * 11.0, 0, zz), Vector3(s2 * 11.0, 8.4, zz), 0.35, STEEL)
		kit.beam(Vector3(s2 * 11.0, 8.4, z + 0.6), Vector3(s2 * 11.0, 8.4, z + 8.6), 0.35, STEEL)
		for j in 3:
			kit.box(Vector3(s2 * 12.8 - 0.9, 0.2 + j * 1.5, z + 6.6), Vector3(s2 * 12.8 + 0.9, 1.6 + j * 1.5, z + 8.0), Color(0.08, 0.08, 0.1), j == 0)
			kit.cyl(Vector3(s2 * 12.8, 0.9 + j * 1.5, z + 8.0), Vector3(s2 * 12.8, 0.9 + j * 1.5, z + 8.06), 0.5, Color(0.25, 0.25, 0.28), "matte", 14)
	kit.beam(Vector3(-11, 8.4, z + 8.6), Vector3(11, 8.4, z + 8.6), 0.35, STEEL)
	for i in 7:
		var c := Color.from_hsv(fposmod(i * 0.14 + 0.02, 1.0), 0.65, 1.0)
		kit.ball(Vector3(-9.0 + i * 3.0, 7.9, z + 8.6), Vector3(0.34, 0.34, 0.34), c, "glow")
	kit.lamp(Vector3(-5, 6.4, z + 7.0), 20.0, 2.0, acc.lightened(0.3))
	kit.lamp(Vector3(5, 6.4, z + 7.0), 20.0, 2.0, Color.from_hsv(fposmod(acc.h + 0.4, 1.0), 0.5, 1.0))
	# stalls on both sides, garlands across
	var menu := [["Лимонад", 4, 10.0], ["Пицца", 9, 30.0], ["Мороженое", 5, 14.0], ["Кукуруза", 4, 12.0], ["Плов", 11, 36.0], ["Блины", 6, 20.0]]
	for i2 in 6:
		var sd := -1.0 if i2 % 2 == 0 else 1.0
		var o := Vector3(sd * 15.5, 0, z + 20.0 + (i2 / 2) * 11.0)
		var col := Color.from_hsv(fposmod(i2 * 0.17 + 0.05, 1.0), 0.6, 0.9)
		if o.z > hd - 9.0:
			continue
		kit.box(o + Vector3(-2.4, 0, -2.2), o + Vector3(2.4, 1.05, 2.2), col)
		for cx: float in [-2.3, 2.3]:
			for cz: float in [-2.1, 2.1]:
				kit.beam(o + Vector3(cx, 0, cz), o + Vector3(cx, 3.0, cz), 0.1, STEEL)
		for t in 6:
			kit.box(o + Vector3(-2.8, 3.0, -2.6 + t * 0.87), o + Vector3(2.8, 3.2, -1.73 + t * 0.87), col if t % 2 == 0 else Color.WHITE, false)
		kit.text(String(menu[i2][0]), o + Vector3(-sd * 2.84, 2.6, 0), 0.55, col.lightened(0.6), -sd * PI * 0.5, 60.0, true, 4.6)
		var m: Array = menu[i2]
		kit.point("food%d" % i2, o + Vector3(-sd * 3.4, 0.05, 0), 2.0, "%s — $%d" % [Lang.t(String(m[0])), int(m[1])], func() -> void: FirmBuild.treat(int(m[1]), float(m[2]), String(m[0]), "eat"))
	for g in 5:
		var gz := z + 16.0 + g * 9.0
		if gz > hd - 4.0:
			break
		for b in 11:
			var u := b / 10.0
			var bp := Vector3(lerpf(-13.0, 13.0, u), 6.6 - sin(u * PI) * 1.5, gz)
			kit.ball(bp, Vector3(0.16, 0.16, 0.16), Color.from_hsv(fposmod(b * 0.13 + g * 0.2, 1.0), 0.55, 1.0), "glow")
			if b > 0:
				var v := (b - 1) / 10.0
				kit.beam(Vector3(lerpf(-13.0, 13.0, v), 6.6 - sin(v * PI) * 1.5 + 0.1, gz), bp + Vector3(0, 0.1, 0), 0.03, DARK, "matte")
		for s3: float in [-13.0, 13.0]:
			kit.cyl(Vector3(s3, 0, gz), Vector3(s3, 6.8, gz), 0.09, STEEL, "metal", 7, true)
	# tables on the grass, flags round the square
	for tb in 10:
		var tq := Vector3((22.0 + (tb % 2) * 6.0) * (-1.0 if tb < 5 else 1.0), 0, z + 16.0 + (tb % 5) * 8.5)
		if absf(tq.x) > hw - 3.0 or tq.z > hd - 5.0:
			continue
		kit.box(tq + Vector3(-1.1, 0.68, -0.45), tq + Vector3(1.1, 0.76, 0.45), WOOD)
		for sb: float in [-0.95, 0.95]:
			kit.box(tq + Vector3(-1.1, 0.38, sb - 0.18), tq + Vector3(1.1, 0.45, sb + 0.18), WOOD.darkened(0.15), false)
		kit.cyl(tq, tq + Vector3(0, 2.6, 0), 0.04, STEEL, "metal", 6)
		var uc := Color.from_hsv(fposmod(tb * 0.23, 1.0), 0.55, 0.95)
		for ur in 3:
			kit.cyl(tq + Vector3(0, 2.3 + ur * 0.16, 0), tq + Vector3(0, 2.44 + ur * 0.16, 0), 1.5 - ur * 0.45, uc, "matte", 10)
	for fg in 16:
		var fp := Vector3(-34.0 if fg % 2 == 0 else 34.0, 0, z + 4.0 + (fg / 2) * 7.6)
		if absf(fp.x) > hw - 1.0 or fp.z > hd - 3.0:
			continue
		kit.cyl(fp, fp + Vector3(0, 5.6, 0), 0.06, STEEL, "metal", 6)
		kit.box(fp + Vector3(0.05, 3.2, -0.03), fp + Vector3(1.1, 5.5, 0.03), Color.from_hsv(fposmod(fg * 0.31, 1.0), 0.6, 0.95), false)
	if k in ["light", "kids", "city"]:
		for b2 in 14:
			var bq := Vector3(-hw + 5.0 + fposmod(b2 * 17.3, hw * 2.0 - 10.0), 3.0 + fposmod(b2 * 2.7, 5.0), -hd + 14.0 + fposmod(b2 * 11.9, hd * 2.0 - 20.0))
			kit.ball(bq, Vector3(0.55, 0.7, 0.55), Color.from_hsv(b2 / 14.0, 0.65, 1.0), "glow" if k == "light" else "gloss")
			kit.beam(bq - Vector3(0, 0.7, 0), Vector3(bq.x, 0.0, bq.z), 0.015, Color.WHITE, "matte")
	kit.point("dance", Vector3(0, 0.05, z + 14.0), 5.0, "Танцевать под музыку", func() -> void: _dance(id))
	kit.point("game", Vector3(0, 0.05, hd - 9.0), 3.0, "Конкурс: угадайте, под каким стаканом шарик", func() -> void: _cups())
	kit.box(Vector3(-1.4, 0, hd - 11.4), Vector3(1.4, 1.0, hd - 10.4), WOOD)
	for cu in 3:
		kit.cyl(Vector3(-0.8 + cu * 0.8, 1.0, hd - 10.9), Vector3(-0.8 + cu * 0.8, 1.35, hd - 10.9), 0.16, Color(0.85, 0.2, 0.2), "gloss", 12)
	var folk := []
	for a in 2:
		folk.append({"pos": Vector3(-2.4 + a * 4.8, 1.05, z + 5.0), "yaw": PI, "anim": "dance", "role": "show", "key": "a%d" % a})
	folk.append({"pos": Vector3(0, 0.05, hd - 12.2), "yaw": PI, "anim": "talk", "role": "show", "key": "host"})
	for i4 in 11:
		var r := 3.0 + (i4 % 4) * 2.1
		folk.append({"pos": Vector3(sin(i4 * 2.1) * r, 0.05, z + 14.0 + cos(i4 * 2.1) * 3.4 + (i4 % 3)), "yaw": sin(i4 * 3.7) * 0.5, "anim": ["dance", "dance", "talk", "dance", "phone"][i4 % 5], "role": "guest", "key": "g%d" % i4})
	return {"staff": folk, "spots": [], "cars": [], "music": kit.xf * Vector3(0, 3.0, z + 8.0)}

static func _dance(id: String) -> void:
	var w := GameWorld.instance
	w.player.play_emote("dance", 10.0)
	var f := CityGrow.fest()
	if not f.is_empty() and String(f["plot"]) == id and not bool(f.get("joined", false)):
		f["joined"] = true
		Progress.count("fests")
		Progress.add_xp(60, "fun")
		Game.heal(60.0)
		w.hud.notify("Вы на празднике! Настроение отличное.", 4.0, UIStyle.MONEY)

static func _cups() -> void:
	var w := GameWorld.instance
	var right := randi() % 3
	var items := [{"text": "Ставка $50, выигрыш $140", "disabled": true, "act": Callable()}]
	for i in 3:
		items.append({"text": ["Левый стакан", "Средний стакан", "Правый стакан"][i], "act": func() -> void:
			w.hud.close_menu()
			if not Game.spend(50, "Конкурс"):
				w.hud.notify("Не хватает денег")
				return
			if i == right:
				Game.add_money(140, "Конкурс")
				Audio.play("cash")
				w.hud.notify("Угадали! +$140", 3.0, UIStyle.MONEY)
			else:
				Audio.play("ui_error", -6.0)
				w.hud.notify("Не угадали: шарик под другим.", 3.0)})
	w.hud.open_menu("Где шарик?", items)

## a rocket that bursts high above the festival in the evening
static func firework(parent: Node, at: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.98
	c.amount = 70
	c.lifetime = 2.0
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = 11.0
	c.initial_velocity_max = 15.0
	c.gravity = Vector3(0, -4.0, 0)
	c.damping_min = 3.0
	c.damping_max = 5.0
	var m := SphereMesh.new()
	m.radius = 0.22
	m.height = 0.44
	m.radial_segments = 5
	m.rings = 3
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color.from_hsv(randf(), 0.6, 1.0)
	m.material = mt
	c.mesh = m
	parent.add_child(c)
	c.global_position = at
	c.emitting = true
	c.finished.connect(c.queue_free)
