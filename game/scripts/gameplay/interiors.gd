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
	var o := ORIGIN + Vector3(_slot * 120.0, 0, 0)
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
			var models := ["vesper", "phantom", "grizzly"] if type == "dealer" else (["mako", "jetski", "mako"] if type == "marina" else ["kolibri", "albatros", "kolibri"])
			for k in 3:
				var dm: Dictionary = VehicleCatalog.build(models[k])
				var mi := MeshInstance3D.new()
				mi.mesh = dm["body"]
				mi.set_instance_shader_parameter("paint1", VehicleCatalog.PALETTE[(k * 3 + 1) % VehicleCatalog.PALETTE.size()])
				mi.position = o + Vector3(-2 + k * 8.0, 0.02 if type != "hangar" else 0.0, 1.0)
				mi.rotation.y = 0.6
				if type == "hangar" and models[k] == "albatros":
					mi.scale = Vector3.ONE * 0.6
				holder.add_child(mi)
				for wdef in dm.get("wheels", []):
					var wm := MeshInstance3D.new()
					wm.mesh = dm["wheel"]
					wm.position = Vector3((wdef["pos"] as Vector3).x, float(wdef["r"]), (wdef["pos"] as Vector3).z)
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
