class_name Interiors
extends RefCounted
## Procedural interiors. Each is built far away from the island and cached; returns
## {root, spawn, exit, points:[{pos,text,action}], npcs:[[pos,yaw,anim,tag]]}

const ORIGIN := Vector3(9000, 300, 9000)
static var _slot := 0

static func _room(mb: MeshBuilder, col: StaticCollider, o: Vector3, w: float, d: float, h: float, wall: Color, floor_c: Color) -> void:
	# floor, ceiling, 4 walls (inward facing)
	mb.col = floor_c
	mb.add_quad(o + Vector3(-w / 2, 0, -d / 2), o + Vector3(w / 2, 0, -d / 2), o + Vector3(w / 2, 0, d / 2), o + Vector3(-w / 2, 0, d / 2), Vector3.UP)
	mb.col = wall.lightened(0.3)
	mb.add_quad(o + Vector3(-w / 2, h, -d / 2), o + Vector3(w / 2, h, -d / 2), o + Vector3(w / 2, h, d / 2), o + Vector3(-w / 2, h, d / 2), Vector3.DOWN)
	mb.col = wall
	mb.add_quad(o + Vector3(-w / 2, 0, -d / 2), o + Vector3(w / 2, 0, -d / 2), o + Vector3(w / 2, h, -d / 2), o + Vector3(-w / 2, h, -d / 2), Vector3.BACK)
	mb.add_quad(o + Vector3(-w / 2, 0, d / 2), o + Vector3(w / 2, 0, d / 2), o + Vector3(w / 2, h, d / 2), o + Vector3(-w / 2, h, d / 2), Vector3.FORWARD)
	mb.add_quad(o + Vector3(-w / 2, 0, -d / 2), o + Vector3(-w / 2, 0, d / 2), o + Vector3(-w / 2, h, d / 2), o + Vector3(-w / 2, h, -d / 2), Vector3.RIGHT)
	mb.add_quad(o + Vector3(w / 2, 0, -d / 2), o + Vector3(w / 2, 0, d / 2), o + Vector3(w / 2, h, d / 2), o + Vector3(w / 2, h, -d / 2), Vector3.LEFT)
	# skirting
	mb.col = wall.darkened(0.4)
	col.add_aabb(o + Vector3(-w / 2 - 1, -1, -d / 2 - 1), o + Vector3(w / 2 + 1, 0, d / 2 + 1))
	col.add_aabb(o + Vector3(-w / 2 - 1, 0, -d / 2 - 1), o + Vector3(w / 2 + 1, h, -d / 2))
	col.add_aabb(o + Vector3(-w / 2 - 1, 0, d / 2), o + Vector3(w / 2 + 1, h, d / 2 + 1))
	col.add_aabb(o + Vector3(-w / 2 - 1, 0, -d / 2), o + Vector3(-w / 2, h, d / 2))
	col.add_aabb(o + Vector3(w / 2, 0, -d / 2), o + Vector3(w / 2 + 1, h, d / 2))

static func _box(mb: MeshBuilder, col: StaticCollider, mn: Vector3, mx: Vector3, c: Color, solid := true) -> void:
	mb.col = c
	mb.add_box(mn, mx, false)
	if solid and col:
		col.add_aabb(mn, mx)

static func _light(root: Node3D, p: Vector3, c := Color(1.0, 0.92, 0.8), e := 1.4, r := 14.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	root.add_child(l)
	return l

static func _table_set(mb: MeshBuilder, col: StaticCollider, p: Vector3, npcs: Array, rng: RandomNumberGenerator, anim := "eat") -> void:
	_box(mb, col, p + Vector3(-0.6, 0.72, -0.6), p + Vector3(0.6, 0.78, 0.6), Color(0.55, 0.38, 0.22))
	_box(mb, null, p + Vector3(-0.06, 0, -0.06), p + Vector3(0.06, 0.72, 0.06), Color(0.2, 0.2, 0.2), false)
	for k in 2:
		var s := p + Vector3(0, 0, -1.0 if k == 0 else 1.0)
		_box(mb, null, s + Vector3(-0.25, 0.42, -0.25), s + Vector3(0.25, 0.48, 0.25), Color(0.6, 0.15, 0.12), false)
		_box(mb, null, s + Vector3(-0.25, 0.48, (0.2 if k == 1 else -0.25)), s + Vector3(0.25, 1.0, (0.25 if k == 1 else -0.2)), Color(0.6, 0.15, 0.12), false)
		if rng.randf() < 0.7:
			npcs.append([s + Vector3(0, 0.02, 0) + Vector3(0, 0, 0.1 if k == 0 else -0.1), PI if k == 0 else 0.0, anim if anim != "eat" or rng.randf() < 0.6 else "sit", "diner"])

static func build(type: String, poi: Dictionary) -> Dictionary:
	_slot += 1
	# twelve side by side, twelve rows, then the next floor: all of them stay inside Isles.is_room, however many are seen
	var o := ORIGIN + Vector3((_slot % 12) * 120.0, float((_slot / 144) * 60), float((_slot / 12) % 12) * 80.0)
	var root := Node3D.new()
	root.name = "Interior_" + type
	var mb := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var holder := Node3D.new()
	root.add_child(holder)
	var col := StaticCollider.new(GameWorld.instance.get_world_3d().space, root.get_instance_id(), Layers.WORLD)
	var points := []
	var npcs := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(poi.get("id", type)))
	if type == "metro":
		return Metro.build_interior(o, root, col, poi)
	if LifeInteriors.handles(type):
		return LifeInteriors.build(type, poi, o, root, col)
	if type == "hospital" and poi.get("big", false):
		return _hospital(o, root, holder, mb, glow, col, rng)
	var w := 16.0
	var d := 12.0
	var h := 3.6
	var wall := Color(0.85, 0.82, 0.76)
	var floor_c := Color(0.55, 0.5, 0.45)
	match type:
		"club", "bar":
			w = 22.0; d = 16.0; h = 5.0; wall = Color(0.15, 0.1, 0.2); floor_c = Color(0.12, 0.1, 0.12)
		"dealer", "marina", "hangar":
			w = 30.0; d = 20.0; h = 6.0; wall = Color(0.92, 0.93, 0.95); floor_c = Color(0.82, 0.83, 0.86)
		"hotel", "bank", "tower", "airport":
			w = 24.0; d = 16.0; h = 6.5; wall = Color(0.8, 0.75, 0.65); floor_c = Color(0.45, 0.35, 0.3)
		"mall":
			w = 36.0; d = 14.0; h = 6.0; wall = Color(0.9, 0.9, 0.88); floor_c = Color(0.7, 0.68, 0.65)
		"property":
			w = 18.0; d = 13.0; h = 3.2; wall = Color(0.92, 0.9, 0.86); floor_c = Color(0.5, 0.36, 0.24)
		"hospital":
			wall = Color(0.9, 0.95, 0.95); floor_c = Color(0.75, 0.8, 0.8)
		"police":
			wall = Color(0.75, 0.78, 0.85); floor_c = Color(0.45, 0.46, 0.5)
	_room(mb, col, o, w, d, h, wall, floor_c)
	var door := o + Vector3(0, 0, d / 2 - 1.2)
	_box(mb, null, door + Vector3(-1.0, 0, 1.0), door + Vector3(1.0, 2.4, 1.15), Color(0.3, 0.2, 0.12), false)
	glow.col = Color(0.3, 1.0, 0.4)
	glow.add_box(door + Vector3(-0.4, 2.5, 1.0), door + Vector3(0.4, 2.75, 1.1))
	points.append({"pos": door, "text": "Выйти на улицу", "action": "exit"})
	var counter := o + Vector3(0, 0, -d / 2 + 2.2)
	var clerk_pos := counter + Vector3(0, 0, -1.0)
	var has_counter := true
	match type:
		"store":
			for k in 3:
				var x := -w / 2 + 4.0 + k * 3.5
				_box(mb, col, o + Vector3(x - 0.5, 0, -1.5), o + Vector3(x + 0.5, 2.0, 3.0), Color(0.75, 0.75, 0.78))
				for s in 4:
					for it in 6:
						var c := Color.from_hsv(rng.randf(), 0.7, 0.9)
						mb.col = c
						mb.add_box(o + Vector3(x - 0.55, 0.3 + s * 0.45, -1.4 + it * 0.72), o + Vector3(x - 0.45, 0.6 + s * 0.45, -1.0 + it * 0.72))
			glow.col = Color(0.8, 0.95, 1.0)
			glow.add_box(o + Vector3(w / 2 - 0.4, 0.2, -3.0), o + Vector3(w / 2 - 0.1, 2.2, 3.0))
			points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Купить еду и товары", "action": "shop_store"})
		"food":
			for k in 6:
				_table_set(mb, col, o + Vector3(-w / 2 + 3.0 + (k % 3) * 4.0, 0, 0.5 + (k / 3) * 3.0), npcs, rng)
			glow.col = Color(1.0, 0.85, 0.5)
			glow.add_box(counter + Vector3(-2.0, 2.4, -1.6), counter + Vector3(2.0, 3.2, -1.5))
			points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Сделать заказ", "action": "shop_food"})
		"bar", "club":
			_box(mb, col, o + Vector3(-w / 2 + 1, 0, -d / 2 + 1.5), o + Vector3(-w / 2 + 2, 1.1, d / 2 - 4), Color(0.35, 0.2, 0.12))
			clerk_pos = o + Vector3(-w / 2 + 0.6, 0, 0)
			counter = o + Vector3(-w / 2 + 2.8, 0, 0)
			has_counter = false
			# dance floor
			for i in 5:
				for j in 5:
					glow.col = Color.from_hsv(rng.randf(), 0.8, 0.9)
					glow.add_box(o + Vector3(2 + i * 1.5, 0.01, -3 + j * 1.5), o + Vector3(3.4 + i * 1.5, 0.03, -1.6 + j * 1.5))
			for k in 10:
				npcs.append([o + Vector3(rng.randf_range(2, 9), 0.03, rng.randf_range(-3, 4)), rng.randf() * TAU, "dance", "club"])
			for k in 3:
				npcs.append([o + Vector3(-w / 2 + 3.4, 0, -3 + k * 2.0), PI * 0.5, "lean", "club"])
			_light(holder, o + Vector3(5, h - 0.5, 0), Color(1, 0.2, 0.8), 2.5, 12.0)
			_light(holder, o + Vector3(8, h - 0.5, 2), Color(0.2, 0.4, 1.0), 2.5, 12.0)
			points.append({"pos": counter, "text": "Бар: заказать напиток", "action": "shop_bar"})
			points.append({"pos": o + Vector3(5, 0, 0), "text": "Танцевать", "action": "dance"})
		"clothes":
			for k in 4:
				var x2 := -w / 2 + 3.0 + k * 3.2
				for it in 8:
					mb.col = Color.from_hsv(float(it) / 8.0 + k * 0.1, 0.6, 0.8)
					mb.add_box(o + Vector3(x2 - 0.3, 0.6, -2.0 + it * 0.5), o + Vector3(x2 + 0.3, 1.5, -1.75 + it * 0.5))
				_box(mb, null, o + Vector3(x2 - 0.04, 1.5, -2.2), o + Vector3(x2 + 0.04, 1.6, 2.0), Color(0.7, 0.7, 0.72), false)
			glow.col = Color(0.85, 0.9, 1.0)
			glow.add_box(o + Vector3(w / 2 - 0.2, 0.3, -2.0), o + Vector3(w / 2 - 0.1, 2.3, 0.0))
			points.append({"pos": o + Vector3(w / 2 - 1.5, 0, -1.0), "text": "Примерочная: выбрать одежду", "action": "shop_clothes"})
			points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Парикмахер: причёска", "action": "shop_hair"})
		"guns":
			for k in 8:
				_box(mb, null, o + Vector3(-w / 2 + 1.5 + k * 1.6, 1.4, -d / 2 + 0.1), o + Vector3(-w / 2 + 2.5 + k * 1.6, 1.6, -d / 2 + 0.2), Color(0.1, 0.1, 0.1), false)
			points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Купить оружие и броню", "action": "shop_guns"})
		"dealer", "marina", "hangar":
			has_counter = false
			var desk := o + Vector3(-w / 2 + 3, 0, -d / 2 + 3)
			_box(mb, col, desk + Vector3(-1.2, 0, -0.5), desk + Vector3(1.2, 0.9, 0.5), Color(0.2, 0.2, 0.22))
			clerk_pos = desk + Vector3(0, 0, -1.0)
			counter = desk + Vector3(0, 0, 1.2)
			var models := ["mako", "jetski", "mako"] if type == "marina" else ["kolibri", "albatros", "kolibri"]
			if type == "dealer":
				models = ["ferrari_sf90", "lambo_huracan", "porsche_911"] if String(poi.get("id", "")) == "dealer_midtown" else ["toyota_supra", "vw_gti", "ford_mustang"]
			for k in 3:
				var dm: Dictionary = VehicleCatalog.build(models[k])
				var mi := MeshInstance3D.new()
				mi.mesh = dm["body"]
				mi.set_instance_shader_parameter("paint1", VehicleCatalog.pick_color(models[k], rng))
				mi.position = o + Vector3(-2 + k * 8.0, 0.02 if type != "hangar" else 0.0, 1.0)
				mi.rotation.y = 0.6
				if type == "hangar" and models[k] == "albatros":
					mi.scale = Vector3.ONE * 0.6
				holder.add_child(mi)
				for wdef in dm.get("wheels", []):
					var wm := MeshInstance3D.new()
					wm.mesh = dm["wheel"]
					wm.position = Vector3(float(wdef.get("vx", (wdef["pos"] as Vector3).x)), float(wdef["r"]), (wdef["pos"] as Vector3).z)
					mi.add_child(wm)
			points.append({"pos": counter, "text": "Каталог: купить транспорт", "action": "shop_" + type})
		"hotel", "tower", "bank", "airport", "hospital", "police":
			for k in 4:
				_box(mb, col, o + Vector3(-w / 2 + 3 + k * (w - 6) / 3.0 - 0.4, 0, 2.0), o + Vector3(-w / 2 + 3 + k * (w - 6) / 3.0 + 0.4, h, 2.8), wall.darkened(0.15))
			for k in 4:
				npcs.append([o + Vector3(rng.randf_range(-w / 3, w / 3), 0, rng.randf_range(0, d / 3)), rng.randf() * TAU, ["idle", "phone", "talk"][rng.randi() % 3], "lobby"])
			match type:
				"hotel": points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Ресепшн: снять номер ($250, сохранение)", "action": "hotel"})
				"tower":
					glow.col = Color(0.9, 0.8, 0.5)
					glow.add_box(o + Vector3(w / 2 - 0.2, 0, -2.0), o + Vector3(w / 2 - 0.1, 2.6, 0.0))
					points.append({"pos": o + Vector3(w / 2 - 1.2, 0, -1.0), "text": "Лифт на крышу", "action": "elevator"})
				"bank": points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Банк: счёт и операции", "action": "bank"})
				"hospital": points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Лечение ($150)", "action": "heal"})
				"police":
					points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Дежурный: заплатить штраф", "action": "police_desk"})
					for k in 2:
						npcs.append([o + Vector3(-3 + k * 6, 0, -1), PI, "idle", "cop"])
				"airport": points.append({"pos": counter + Vector3(0, 0, 1.2), "text": "Информация", "action": "info"})
		"mall":
			for k in 6:
				var x3 := -w / 2 + 3 + k * 6.0
				glow.col = Color.from_hsv(float(k) / 6.0, 0.5, 1.0)
				glow.add_box(o + Vector3(x3 - 2.4, 0.2, -d / 2 + 0.1), o + Vector3(x3 + 2.4, 3.0, -d / 2 + 0.2))
			for k in 8:
				npcs.append([o + Vector3(rng.randf_range(-w / 2 + 2, w / 2 - 2), 0, rng.randf_range(-2, 3)), rng.randf() * TAU, ["idle", "phone", "talk", "walk"][rng.randi() % 4], "mall"])
			has_counter = false
			points.append({"pos": o + Vector3(-w / 2 + 3, 0, -d / 2 + 1.5), "text": "Магазин одежды", "action": "shop_clothes"})
			points.append({"pos": o + Vector3(-w / 2 + 9, 0, -d / 2 + 1.5), "text": "Фуд-корт", "action": "shop_food"})
			points.append({"pos": o + Vector3(-w / 2 + 15, 0, -d / 2 + 1.5), "text": "Магазин 24/7", "action": "shop_store"})
			points.append({"pos": o + Vector3(-w / 2 + 21, 0, -d / 2 + 1.5), "text": "Парикмахерская", "action": "shop_hair"})
			points.append({"pos": o + Vector3(-w / 2 + 27, 0, -d / 2 + 1.5), "text": "Банкомат", "action": "atm"})
		"property":
			has_counter = false
			_box(mb, col, o + Vector3(-w / 2 + 1, 0, -d / 2 + 1), o + Vector3(-w / 2 + 3.2, 0.55, -d / 2 + 3.2), Color(0.85, 0.85, 0.9))
			_box(mb, null, o + Vector3(-w / 2 + 1, 0.55, -d / 2 + 1), o + Vector3(-w / 2 + 3.2, 0.75, -d / 2 + 1.5), Color(0.9, 0.9, 0.95), false)
			points.append({"pos": o + Vector3(-w / 2 + 2.1, 0, -d / 2 + 4.0), "text": "Кровать: сохранить и поспать", "action": "bed"})
			_box(mb, col, o + Vector3(w / 2 - 1.0, 0, -d / 2 + 1), o + Vector3(w / 2 - 0.3, 2.2, -d / 2 + 3), Color(0.4, 0.28, 0.18))
			points.append({"pos": o + Vector3(w / 2 - 2.0, 0, -d / 2 + 2), "text": "Гардероб: сменить одежду", "action": "wardrobe"})
			_box(mb, col, o + Vector3(-2.0, 0, 0.5), o + Vector3(2.0, 0.8, 1.5), Color(0.25, 0.3, 0.45))
			_box(mb, null, o + Vector3(-2.0, 0.8, 1.2), o + Vector3(2.0, 1.4, 1.5), Color(0.25, 0.3, 0.45), false)
			_box(mb, col, o + Vector3(-1.5, 0, -3.5), o + Vector3(1.5, 0.1, -3.4), Color(0.1, 0.1, 0.1))
			glow.col = Color(0.3, 0.5, 0.9)
			glow.add_box(o + Vector3(-1.2, 1.0, -d / 2 + 0.05), o + Vector3(1.2, 2.3, -d / 2 + 0.1))
			glow.col = Color(0.7, 0.85, 1.0)
			glow.add_box(o + Vector3(-w / 2 + 0.05, 1.0, -2), o + Vector3(-w / 2 + 0.1, 2.6, 2))
			points.append({"pos": o + Vector3(0, 0, -2.5), "text": "Телевизор: новости", "action": "tv"})
	if has_counter:
		_box(mb, col, counter + Vector3(-2.2, 0, -0.5), counter + Vector3(2.2, 1.05, 0.5), Color(0.4, 0.3, 0.25))
	if type not in ["property", "mall"]:
		# clerk faces the customers (towards the counter)
		var to_counter := counter - clerk_pos
		npcs.append([clerk_pos, atan2(-to_counter.x, -to_counter.z), "idle", "clerk"])
	# ceiling lights
	var nlx := maxi(1, int(w / 9.0))
	for i in nlx:
		var lp := o + Vector3(-w / 2 + (i + 0.5) * w / nlx, h - 0.3, 0)
		_light(holder, lp, Color(1.0, 0.93, 0.82), 1.6, maxf(d, 12.0))
		glow.col = Color(1, 1, 0.95)
		glow.add_box(lp + Vector3(-0.6, 0.15, -0.3), lp + Vector3(0.6, 0.29, 0.3))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	holder.add_child(mi2)
	if not glow.is_empty():
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.emission_enabled = true
		gm.emission = Color(1, 1, 1)
		gm.emission_energy_multiplier = 1.5
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gi := MeshInstance3D.new()
		gi.mesh = glow.commit(null, gm)
		holder.add_child(gi)
	root.set_meta("collider", col)
	return {"root": root, "spawn": door + Vector3(0, 0.1, -1.0), "exit": door, "points": points, "npcs": npcs, "type": type}

static func _bed(mb: MeshBuilder, col: StaticCollider, p: Vector3, yaw_x: bool, npcs: Array, rng: RandomNumberGenerator, occupied_chance := 0.7) -> void:
	var hx := 1.05 if yaw_x else 0.5
	var hz := 0.5 if yaw_x else 1.05
	_box(mb, col, p + Vector3(-hx, 0.0, -hz), p + Vector3(hx, 0.55, hz), Color(0.85, 0.87, 0.9))
	_box(mb, null, p + Vector3(-hx + 0.05, 0.55, -hz + 0.05), p + Vector3(hx - 0.05, 0.65, hz - 0.05), Color(0.95, 0.96, 0.98), false)
	var pil := Vector3(-hx + 0.25, 0, 0) if yaw_x else Vector3(0, 0, -hz + 0.25)
	_box(mb, null, p + pil + Vector3(-0.2, 0.65, -0.2), p + pil + Vector3(0.2, 0.75, 0.2), Color(1, 1, 1), false)
	# drip stand
	var ds := p + (Vector3(-hx, 0, hz + 0.3) if yaw_x else Vector3(hx + 0.3, 0, -hz))
	_box(mb, null, ds + Vector3(-0.03, 0, -0.03), ds + Vector3(0.03, 1.8, 0.03), Color(0.7, 0.7, 0.72), false)
	if rng.randf() < occupied_chance:
		npcs.append([p + Vector3(0, 0.62, 0), PI * 0.5 if yaw_x else 0.0, "dead", "patient"])

## Full hospital (Больница Святой Марии): entrance & lobby with the registration desk, emergency
## department with curtained beds, two examination rooms, a ward corridor with patient rooms; staff and patients.
static func _hospital(o: Vector3, root: Node3D, holder: Node3D, mb: MeshBuilder, glow: MeshBuilder, col: StaticCollider, rng: RandomNumberGenerator) -> Dictionary:
	var w := 34.0
	var d := 26.0
	var h := 4.2
	var wall := Color(0.9, 0.95, 0.95)
	var floor_c := Color(0.72, 0.78, 0.8)
	_room(mb, col, o, w, d, h, wall, floor_c)
	var points := []
	var npcs := []
	var door := o + Vector3(0, 0, d / 2 - 1.2)
	_box(mb, null, door + Vector3(-1.4, 0, 1.0), door + Vector3(1.4, 2.6, 1.15), Color(0.55, 0.75, 0.85), false)
	glow.col = Color(0.3, 1.0, 0.4)
	glow.add_box(door + Vector3(-0.4, 2.7, 1.0), door + Vector3(0.4, 2.95, 1.1))
	points.append({"pos": door, "text": "Выйти на улицу", "action": "exit"})
	# floor guide lines: red → emergency, blue → wards, green → exam rooms
	for gl in [[Color(0.85, 0.2, 0.2), Vector3(-1.0, 0, 9.0), Vector3(-12.0, 0, 9.0)], [Color(0.2, 0.45, 0.9), Vector3(0.0, 0, 8.0), Vector3(0.0, 0, -6.0)],
			[Color(0.2, 0.75, 0.35), Vector3(1.0, 0, 9.0), Vector3(11.0, 0, 9.0)]]:
		var a: Vector3 = o + (gl[1] as Vector3)
		var b: Vector3 = o + (gl[2] as Vector3)
		mb.col = gl[0]
		mb.add_box(Vector3(minf(a.x, b.x) - 0.12, o.y + 0.005, minf(a.z, b.z) - 0.12), Vector3(maxf(a.x, b.x) + 0.12, o.y + 0.015, maxf(a.z, b.z) + 0.12), false)
	# --- lobby: registration desk + waiting chairs
	var desk := o + Vector3(0, 0, 4.0)
	_box(mb, col, desk + Vector3(-3.0, 0, -0.5), desk + Vector3(3.0, 1.1, 0.5), Color(0.35, 0.55, 0.65))
	_box(mb, null, desk + Vector3(-3.1, 1.1, -0.55), desk + Vector3(3.1, 1.16, 0.55), Color(0.92, 0.92, 0.9), false)
	glow.col = Color(0.9, 0.95, 1.0)
	glow.add_box(desk + Vector3(-2.0, 2.6, -1.6), desk + Vector3(2.0, 3.3, -1.5))
	npcs.append([desk + Vector3(-1.2, 0, -1.1), PI, "idle", "nurse"])
	npcs.append([desk + Vector3(1.3, 0, -1.1), PI, "phone", "nurse"])
	points.append({"pos": desk + Vector3(0, 0, 1.3), "text": "Регистратура: лечение и услуги", "action": "hospital_desk"})
	for k in 6:
		var cp := o + Vector3(-4.0 + k * 1.6, 0, 10.4)
		_box(mb, col, cp + Vector3(-0.35, 0.42, -0.3), cp + Vector3(0.35, 0.48, 0.3), Color(0.2, 0.45, 0.65))
		_box(mb, null, cp + Vector3(-0.35, 0.48, 0.25), cp + Vector3(0.35, 1.0, 0.3), Color(0.2, 0.45, 0.65), false)
		if rng.randf() < 0.5:
			npcs.append([cp + Vector3(0, 0.02, 0.05), PI, "sit", "patient"])
	# --- emergency department (west): curtained bays
	var er := o + Vector3(-w / 2 + 5.5, 0, 0)
	_box(mb, col, er + Vector3(3.6, 0, -9.0), er + Vector3(3.8, h, 5.0), wall.darkened(0.08))
	glow.col = Color(1.0, 0.3, 0.25)
	glow.add_box(er + Vector3(3.85, 2.8, 5.6), er + Vector3(3.9, 3.4, 8.0))
	for k in 4:
		var bp := er + Vector3(-1.5, 0, -7.5 + k * 3.4)
		_bed(mb, col, bp, true, npcs, rng, 0.8)
		mb.col = Color(0.55, 0.8, 0.75)
		mb.add_box(bp + Vector3(-1.6, 0.3, 1.45), bp + Vector3(1.8, 2.3, 1.5), false)
	npcs.append([er + Vector3(1.5, 0, -2.0), -PI * 0.5, "talk", "doctor"])
	npcs.append([er + Vector3(1.5, 0, 2.0), -PI * 0.5, "idle", "nurse"])
	points.append({"pos": er + Vector3(2.6, 0, 6.0), "text": "Приёмное отделение: срочная помощь", "action": "hospital_er"})
	# --- examination rooms (east)
	for r in 2:
		var rc := o + Vector3(w / 2 - 5.0, 0, -6.5 + r * 8.0)
		_box(mb, col, rc + Vector3(-4.0, 0, -4.0), rc + Vector3(-3.8, h, 1.2), wall.darkened(0.06))
		_box(mb, col, rc + Vector3(-4.0, 0, 3.8), rc + Vector3(4.8, h, 4.0), wall.darkened(0.06))
		_box(mb, col, rc + Vector3(1.0, 0, -3.0), rc + Vector3(2.6, 0.78, -2.0), Color(0.75, 0.75, 0.78))
		_box(mb, col, rc + Vector3(-2.5, 0, 0.5), rc + Vector3(0.5, 0.7, 1.4), Color(0.9, 0.9, 0.92))
		_box(mb, null, rc + Vector3(3.6, 1.0, -3.9), rc + Vector3(4.6, 2.2, -3.8), Color(0.4, 0.7, 0.9), false)
		npcs.append([rc + Vector3(1.8, 0, -1.3), PI, "idle", "doctor"])
		if r == 0:
			npcs.append([rc + Vector3(-1.0, 0.72, 0.95), 0.0, "sit", "patient"])
		points.append({"pos": rc + Vector3(1.8, 0, 0.2), "text": "Кабинет врача %d: осмотр" % (r + 1), "action": "hospital_exam"})
		glow.col = Color(0.3, 0.9, 0.45)
		glow.add_box(rc + Vector3(-3.75, 2.9, 1.6), rc + Vector3(-3.7, 3.3, 3.2))
	# --- wards corridor (north): rooms with beds
	var wz := o.z - d / 2 + 3.6
	_box(mb, col, Vector3(o.x - 10.0, o.y, wz + 3.0), Vector3(o.x - 1.2, o.y + h, wz + 3.2), wall.darkened(0.05))
	_box(mb, col, Vector3(o.x + 1.2, o.y, wz + 3.0), Vector3(o.x + 10.0, o.y + h, wz + 3.2), wall.darkened(0.05))
	_box(mb, col, Vector3(o.x - 0.1, o.y, wz - 3.6), Vector3(o.x + 0.1, o.y + h, wz + 3.0), wall.darkened(0.05))
	for side in 2:
		for k in 3:
			var bx := o.x + (-8.0 + k * 2.6 if side == 0 else 3.0 + k * 2.6)
			_bed(mb, col, Vector3(bx, o.y, wz - 1.2), false, npcs, rng, 0.75)
	npcs.append([Vector3(o.x - 3.0, o.y, wz + 1.6), 0.0, "idle", "nurse"])
	npcs.append([Vector3(o.x + 6.0, o.y, wz + 1.4), PI, "talk", "doctor"])
	points.append({"pos": Vector3(o.x, o.y, wz + 4.2), "text": "Палаты: навестить пациентов", "action": "hospital_ward"})
	glow.col = Color(0.3, 0.5, 1.0)
	glow.add_box(Vector3(o.x - 1.0, o.y + 3.0, wz + 3.25), Vector3(o.x + 1.0, o.y + 3.5, wz + 3.3))
	# lights
	for lx in 4:
		for lz in 2:
			var lp := o + Vector3(-w / 2 + (lx + 0.5) * w / 4.0, h - 0.3, -5.0 + lz * 10.0)
			_light(holder, lp, Color(0.95, 0.98, 1.0), 1.4, 13.0)
			glow.col = Color(1, 1, 1)
			glow.add_box(lp + Vector3(-0.8, 0.15, -0.25), lp + Vector3(0.8, 0.29, 0.25))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	holder.add_child(mi2)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.emission_enabled = true
	gm.emission = Color(1, 1, 1)
	gm.emission_energy_multiplier = 1.5
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gi := MeshInstance3D.new()
	gi.mesh = glow.commit(null, gm)
	holder.add_child(gi)
	root.set_meta("collider", col)
	return {"root": root, "spawn": door + Vector3(0, 0.1, -1.0), "exit": door, "points": points, "npcs": npcs, "type": "hospital"}
