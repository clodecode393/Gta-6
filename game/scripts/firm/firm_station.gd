class_name FirmStation
extends FirmSea
## The rescue station: a hall with red gates and the vehicles of one's own service, the pole, the dispatchers with the live
## board, bunks, a training yard with a tower and fires to put out, a helipad, a repair bay.

const RED := Color(0.76, 0.09, 0.1)

func make() -> void:
	yard(CONC)
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 18.0
	var h := 6.6
	var bays := 3 + n("bays")
	var x0 := -20.0
	var x1 := x0 + bays * 5.6 + 1.0
	var c1 := Color(String(Rescue.co().get("body", "c1121f"))) if own and Rescue.founded() else RED
	var holes := []
	for i in bays:
		holes.append([x0 + 1.2 + i * 5.6, x0 + 5.4 + i * 5.6, 4.6])
	kit.paint(Rect2(x0, z1 + 0.2, x1 - x0 + 15.0, hd - 3.0 - z1), 0.052, ASPHALT)
	shell(Rect2(x0, z0, x1 - x0, 18.0), h, {"f": holes, "r": [[z1 - 4.2, z1 - 2.2, 2.6]]}, Color(0.55, 0.55, 0.56), true, false)
	for i2 in bays:
		var gx := x0 + 3.3 + i2 * 5.6
		kit.box(Vector3(gx - 2.1, 4.0, z1 - 0.12), Vector3(gx + 2.1, 4.6, z1 + 0.1), c1, false, "metal")
		kit.text(str(i2 + 1), Vector3(gx, 5.3, z1 + 0.2), 0.9, WHITE, 0.0, 160.0, true)
		for sd: float in [-1.0, 1.0]:
			kit.paint(Rect2(gx + sd * 2.0 - 0.07, z1 + 0.6, 0.14, 11.0), 0.058, YELLOW)
			kit.box(Vector3(gx + sd * 2.4 - 0.14, 0, z1 + 0.1), Vector3(gx + sd * 2.4 + 0.14, 1.0, z1 + 0.42), YELLOW)
		# lockers with coats and helmets at the back wall
		for q in 4:
			kit.box(Vector3(gx - 1.9 + q * 0.95, FY, z0 + 0.35), Vector3(gx - 1.05 + q * 0.95, 2.1, z0 + 0.8), Color(0.35, 0.38, 0.42), false, "metal")
			kit.box(Vector3(gx - 1.8 + q * 0.95, 0.9, z0 + 0.8), Vector3(gx - 1.2 + q * 0.95, 1.8, z0 + 0.95), Color(0.2, 0.2, 0.22), false)
			kit.cyl(Vector3(gx - 1.5 + q * 0.95, 2.1, z0 + 0.6), Vector3(gx - 1.5 + q * 0.95, 2.32, z0 + 0.6), 0.16, Color(0.85, 0.1, 0.08), "matte", 10)
		kit.glow(Vector3(gx - 1.6, h - 0.35, z0 + 7.0), Vector3(gx + 1.6, h - 0.25, z0 + 7.35), Color(1.0, 0.96, 0.88))
	for x2: float in [x0 + (x1 - x0) * 0.27, x0 + (x1 - x0) * 0.75]:
		kit.lamp(Vector3(x2, 5.4, z0 + 9.0), 16.0, 1.4, Color(1.0, 0.95, 0.88))
	board(Vector3((x0 + x1) * 0.5, h + 1.1, z1 + 0.4), minf(x1 - x0 - 2.0, 24.0), 1.4)
	_engines(x0, z0 + 9.4)
	# the pole from the bunks upstairs
	kit.cyl(Vector3(x1 - 1.2, FY, z0 + 3.0), Vector3(x1 - 1.2, h - 0.1, z0 + 3.0), 0.06, Color(0.9, 0.75, 0.35), "metal", 10)
	kit.cyl(Vector3(x1 - 1.2, FY, z0 + 3.0), Vector3(x1 - 1.2, FY + 0.12, z0 + 3.0), 0.7, Color(0.15, 0.2, 0.35), "matte", 16)
	# the wing: the desk, the dispatchers, the bunks
	var w0 := x1 + 0.0
	var w1 := w0 + 14.0
	shell(Rect2(w0, z0, 14.0, 18.0), 4.6, {"f": [[w0 + 5.6, w0 + 8.4, 2.7]], "l": [[z1 - 4.2, z1 - 2.2, 2.6]]}, Color(0.62, 0.6, 0.56))
	doors(w0 + 7.0, z1, 2.8)
	var inn := chain(gate, [Vector3(0.0, 0.05, hd - 9.0), Vector3(w0 + 7.0, 0.05, hd - 12.0), Vector3(w0 + 7.0, 0.05, z1 + 3.0), Vector3(w0 + 7.0, FY, z1 - 2.6)])
	counter(w0 + 2.6, w0 + 5.8, z1 - 5.4)
	man(Vector3(w0 + 4.2, FY, z1 - 6.3), PI, "idle", "admin")
	spot(Vector3(w0 + 4.2, FY, z1 - 4.2), 0.0, "talk", inn, "desk", 10.0)
	spot(Vector3(w0 + 12.4, FY, z1 - 3.0), PI * 0.5, "phone", inn, "wait", 16.0)
	office(Vector3(w0 + 10.0, FY, z1 - 5.0))
	kit.wall_x(w0, w1, z1 - 8.0, 4.6, wall.lightened(0.2), [[w0 + 9.0, w0 + 11.0, 2.6]])
	for i4 in 3:
		desk(Vector3(w0 + 2.4 + i4 * 3.0, FY, z0 + 4.6), PI, "")
		if i4 < 2:
			man(Vector3(w0 + 2.4 + i4 * 3.0, FY, z0 + 5.5), 0.0, "phone", "oper")
	kit.box(Vector3(w0 + 1.0, 1.7, z0 + 0.3), Vector3(w0 + 10.6, 4.1, z0 + 0.38), DARK, false)
	live(Vector3(w0 + 5.8, 3.65, z0 + 0.44), 0.3, Color(1.0, 0.6, 0.4), 9.0, func() -> String:
		return "%s %d" % [Lang.t("Вызовов сейчас:"), Rescue.calls().size()])
	live(Vector3(w0 + 5.8, 3.0, z0 + 0.44), 0.27, Color(0.5, 0.95, 0.7), 9.0, func() -> String:
		return "%s %d / %d" % [Lang.t("Экипажей на вызове:"), Rescue.units().filter(func(u: Dictionary) -> bool: return not (u["job"] as Dictionary).is_empty()).size(), Rescue.units().size()])
	live(Vector3(w0 + 5.8, 2.35, z0 + 0.44), 0.27, Color(0.7, 0.85, 1.0), 9.0, func() -> String:
		var l := Rescue.calls()
		return Lang.t("В городе спокойно") if l.is_empty() else "%s, %s" % [Lang.t(String(Rescue.KINDS[l[0]["k"]]["name"])), Rescue.where_text(l[0])])
	act("rescue", Vector3(w0 + 5.4, FY, z0 + 6.4), 2.0, "Диспетчерская: вызовы и экипажи", func() -> void: GameWorld.instance.hud.open_phone("firm", "rescue"))
	kit.lamp(Vector3(w0 + 7.0, 3.8, z1 - 4.0), 10.0, 1.2, light)
	kit.lamp(Vector3(w0 + 6.0, 3.8, z0 + 5.0), 10.0, 1.1, Color(0.8, 0.9, 1.0))
	kit.plant(Vector3(w1 - 0.9, FY, z1 - 1.0), true)
	if has("radio"):
		_mast(Vector3(w1 - 2.0, 4.6, z0 + 2.0))
	if own:
		var out := kit.xf * Vector3(x0 + 6.1, 0.1, z1 + 9.0)
		var face := kit.xf.basis.get_euler().y + PI
		act("ride", Vector3(x0 + 0.2, 0.05, z1 + 2.0), 2.2, "Выехать на вызов самому", func() -> void: GameWorld.instance.rescue.take_out(out, face))
	# the crews in the hall
	man(Vector3(x0 + 6.1, FY, z1 - 3.0), 0.4, "talk", "guard")
	if has("train"):
		_yard(x0, z1)
	if has("fix"):
		_bay(w1 + 8.0, z1)
	if has("pad"):
		_pad(Vector3(hw - 13.0, 0.0, hd - 17.0))
	trees(-hw + 1.0, -hw + 5.0, z0, z1 - 2.0)

## the vehicles of the service that are at home stand in the bays, their noses to the street
func _engines(x0: float, z: float) -> void:
	if not own:
		return
	var k := 0
	for u: Dictionary in Rescue.units():
		if String(u["t"]) == "heli" or not (u["job"] as Dictionary).is_empty() or k >= 3 + n("bays"):
			continue
		cars.append({"key": "e%d" % int(u["id"]), "pos": Vector3(x0 + 3.3 + k * 5.6, 0.1, z), "yaw": PI, "far": true,
			"rec": {"model": Rescue.TYPES[u["t"]]["model"], "color": Rescue.co()["body"], "color2": Rescue.co()["line"]}})
		k += 1

func _mast(q: Vector3) -> void:
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5
		kit.beam(q + Vector3(cos(a) * 1.0, 0, sin(a) * 1.0), q + Vector3(cos(a) * 0.15, 12.0, sin(a) * 0.15), 0.1, RED if i % 2 == 0 else WHITE)
	for l in 5:
		var r := lerpf(0.9, 0.25, l / 4.0)
		for i2 in 4:
			var a0 := PI * 0.25 + i2 * PI * 0.5
			kit.beam(q + Vector3(cos(a0) * r, 1.0 + l * 2.5, sin(a0) * r), q + Vector3(cos(a0 + PI * 0.5) * r, 1.0 + l * 2.5, sin(a0 + PI * 0.5) * r), 0.07, STEEL)
	kit.glow(q + Vector3(-0.15, 12.0, -0.15), q + Vector3(0.15, 12.3, 0.15), Color(1.0, 0.2, 0.15))

## the training yard: a tower with windows and three trays that are set on fire
func _yard(x0: float, z1: float) -> void:
	var x := -hw + 8.0
	var z := z1 + 5.0
	for f in 4:
		var y := f * 2.9
		kit.box(Vector3(x - 2.6, y + 2.7, z - 2.6), Vector3(x + 2.6, y + 2.9, z + 2.6), CONC.darkened(0.15))
		for sx: float in [-2.5, 2.5]:
			for sz: float in [-2.5, 2.5]:
				kit.box(Vector3(x + sx - 0.15, y, z + sz - 0.15), Vector3(x + sx + 0.15, y + 2.7, z + sz + 0.15), CONC.darkened(0.25), f == 0)
		kit.box(Vector3(x - 2.4, y, z - 2.55), Vector3(x + 2.4, y + 2.7, z - 2.4), RED.darkened(0.2), f == 0)
		for s2: float in [-1.0, 1.0]:
			kit.box(Vector3(x + s2 * 1.75 - 0.65, y, z + 2.4), Vector3(x + s2 * 1.75 + 0.65, y + 2.7, z + 2.55), RED.darkened(0.2), f == 0)
	kit.text("УЧЕНИЯ", Vector3(x, 12.4, z + 2.7), 0.9, WHITE, 0.0, 160.0, true)
	var at: Array = []
	for i in 3:
		var q := Vector3(x + 1.0 + i * 4.2, 0.06, z + 10.0 + (i % 2) * 2.4)
		kit.box(q + Vector3(-1.1, 0, -1.1), q + Vector3(1.1, 0.25, 1.1), Color(0.25, 0.24, 0.24))
		at.append(kit.xf * (q + Vector3(0, 0.3, 0)))
	var truck := Vector3(x + 5.0, 0.05, z + 2.4)
	# the reel with the hose
	kit.box(truck + Vector3(-1.0, 0, -0.3), truck + Vector3(1.0, 1.7, 0.1), Color(0.8, 0.1, 0.1), true, "metal")
	kit.cyl(truck + Vector3(0, 0.9, 0.1), truck + Vector3(0, 0.9, 0.34), 0.62, Color(0.85, 0.78, 0.6), "matte", 20)
	kit.cyl(truck + Vector3(0, 0.9, 0.34), truck + Vector3(0, 0.9, 0.38), 0.2, STEEL, "metal", 12)
	act("drill", truck + Vector3(0, 0, 1.4), 2.0, "Учения: потушить три очага", func() -> void: GameWorld.instance.rescue.drill_start(at))
	man(Vector3(x + 7.6, 0.05, z + 4.0), 0.6, "talk", "tech")

func _bay(x: float, z1: float) -> void:
	kit.box(Vector3(x - 5.5, 5.0, z1 - 14.0), Vector3(x + 5.5, 5.3, z1 - 2.0), acc)
	for sx: float in [-5.2, 5.2]:
		for z: float in [z1 - 13.6, z1 - 2.4]:
			kit.cyl(Vector3(x + sx, 0, z), Vector3(x + sx, 5.0, z), 0.14, STEEL, "metal", 8, true)
	kit.text("РЕМОНТ", Vector3(x, 5.15, z1 - 1.95), 0.6, WHITE, 0.0, 110.0, true)
	cars.append({"key": "fix", "pos": Vector3(x - 1.0, 0.05, z1 - 8.0), "yaw": PI, "far": true, "rec": {"model": "rescuer", "color": "c1121f", "color2": "f4f5f2"}})
	man(Vector3(x + 1.8, 0.05, z1 - 6.0), PI * 0.5, "work", "mech")
	kit.box(Vector3(x + 3.4, 0, z1 - 12.0), Vector3(x + 4.4, 1.0, z1 - 9.0), Color(0.7, 0.12, 0.12))
	act("fixmine", Vector3(x + 2.4, 0.05, z1 - 4.0), 3.0, func() -> String:
		var c := 0
		for u: Dictionary in Rescue.units():
			c += Rescue.fix_cost(u) if Rescue.idle(u) else 0
		return "Починить все машины службы: $%s" % Life.fmt(c) if c > 0 else "Все машины службы исправны", func() -> void:
		var done := 0
		var err := ""
		for u2: Dictionary in Rescue.units():
			if Rescue.idle(u2) and Rescue.fix_cost(u2) > 0:
				var e := Rescue.fix(int(u2["id"]))
				err = e if e != "" else err
				done += 1 if e == "" else 0
		GameWorld.instance.hud.notify(err if err != "" else ("Отремонтировано машин: %d" % done if done > 0 else "Все машины службы исправны"), 2.5))

func _pad(q: Vector3) -> void:
	kit.cyl(q + Vector3(0, 0.0, 0), q + Vector3(0, 0.14, 0), 8.0, Color(0.3, 0.31, 0.33), "matte", 32, true)
	kit.cyl(q + Vector3(0, 0.14, 0), q + Vector3(0, 0.155, 0), 6.4, YELLOW, "matte", 32)
	kit.cyl(q + Vector3(0, 0.155, 0), q + Vector3(0, 0.17, 0), 6.1, Color(0.3, 0.31, 0.33), "matte", 32)
	for sd: float in [-1.0, 1.0]:
		kit.box(q + Vector3(sd * 1.5 - 0.35, 0.17, -2.4), q + Vector3(sd * 1.5 + 0.35, 0.185, 2.4), WHITE, false)
	kit.box(q + Vector3(-1.5, 0.17, -0.35), q + Vector3(1.5, 0.185, 0.35), WHITE, false)
	for i in 8:
		var a := i * TAU / 8.0
		kit.glow(q + Vector3(cos(a) * 7.4 - 0.1, 0.14, sin(a) * 7.4 - 0.1), q + Vector3(cos(a) * 7.4 + 0.1, 0.28, sin(a) * 7.4 + 0.1), Color(0.4, 1.0, 0.5))
	if own and Rescue.units().any(func(u: Dictionary) -> bool: return String(u["t"]) == "heli" and (u["job"] as Dictionary).is_empty()):
		cars.append({"key": "heli", "pos": q + Vector3(0, 0.3, 0), "yaw": PI, "far": true, "rec": {"model": "h145", "color": Rescue.co()["body"], "color2": Rescue.co()["line"]}})
