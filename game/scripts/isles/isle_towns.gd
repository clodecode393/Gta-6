class_name IsleTowns
extends RefCounted
## Streets, blocks, houses, shops, hotels, homes for sale, airports and sights of the archipelago. Runs after everything
## on San Mirado is in place, with its own random numbers: nothing older moves and no number changes.

const D := WorldGen.D
const BS := WorldGen.BS
const RT := WorldGen.RT

## [id, type, name, height, style, colour, extra]
const PLACES := {
	"aurora": [
		["hospital_aurora", "hospital", "Клиника «Аврора»", 34.0, BS.OFFICE, Color(0.92, 0.95, 0.97), {"width": 80.0, "depth": 46.0}],
		["police_aurora", "police", "Полиция Аврора-Сити", 20.0, BS.OFFICE, Color(0.72, 0.78, 0.86), {}],
		["bank_aurora", "bank", "Банк «Полярис»", 70.0, BS.GLASS, Color(0.55, 0.68, 0.8), {"width": 46.0, "cbd": true}],
		["hotel_aurora", "hotel", "Отель «Полярис»", 118.0, BS.GLASS, Color(0.72, 0.8, 0.86), {"width": 44.0, "depth": 34.0, "cbd": true}],
		["hotel_aurora_city", "hotel", "Отель «Бриз-Инн»", 44.0, BS.APARTMENT, Color(0.86, 0.84, 0.78), {"width": 44.0, "depth": 24.0}],
		["mall_aurora", "mall", "ТЦ «Северное сияние»", 20.0, BS.SHOP, Color(0.82, 0.9, 0.95), {"width": 96.0, "depth": 72.0}],
		["clothes_aurora", "clothes", "Бутик «Линия»", 9.0, BS.SHOP, Color(0.95, 0.92, 0.95), {"width": 28.0, "depth": 18.0, "cbd": true}],
		["store_aurora", "store", "Маркет «Аврора 24»", 7.0, BS.SHOP, Color(0.8, 0.92, 0.88), {"width": 26.0, "depth": 16.0}],
		["store_aurora2", "store", "Маркет «Причал»", 7.0, BS.SHOP, Color(0.9, 0.9, 0.8), {"width": 26.0, "depth": 16.0}],
		["food_aurora", "food", "Ресторан «Горизонт»", 9.0, BS.SHOP, Color(0.94, 0.86, 0.74), {"width": 28.0, "depth": 18.0, "menu": "fine", "cbd": true}],
		["food_aurora2", "food", "Лапшичная «Пар»", 7.0, BS.SHOP, Color(0.9, 0.55, 0.42), {"width": 24.0, "depth": 16.0}],
		["food_aurora3", "food", "Кофейня «Маяк-7»", 7.0, BS.SHOP, Color(0.7, 0.6, 0.5), {"width": 22.0, "depth": 15.0, "menu": "coffee"}],
		["club_aurora", "club", "Клуб «Полночь»", 11.0, BS.SHOP, Color(0.25, 0.28, 0.42), {"width": 36.0, "depth": 26.0, "price": 420000, "income": 5200}],
		["fun_aurora", "fun", "Боулинг «Орбита»", 9.0, BS.SHOP, Color(0.5, 0.65, 0.9), {"width": 36.0, "depth": 24.0}],
		["guns_aurora", "guns", "Оружейная «Калибр»", 8.0, BS.PLAIN, Color(0.5, 0.52, 0.56), {"width": 26.0, "depth": 18.0}],
		["autoshop_aurora", "autoshop", "Тюнинг «Вольт»", 8.0, BS.WAREHOUSE, Color(0.35, 0.45, 0.6), {"width": 40.0, "depth": 25.0}],
		["dealer_aurora", "dealer", "Автосалон «Аврора Моторс»", 10.0, BS.SHOP, Color(0.88, 0.92, 0.96), {"width": 70.0, "depth": 30.0}],
		["flat_aurora", "property", "Квартира в Аврора-Сити", 48.0, BS.APARTMENT, Color(0.8, 0.86, 0.9), {"width": 34.0, "depth": 24.0, "price": 260000, "garage": 2, "kind": "flat"}],
		["pent_aurora", "property", "Пентхаус «Полярная звезда»", 168.0, BS.GLASS, Color(0.5, 0.62, 0.74), {"width": 36.0, "depth": 36.0, "price": 1650000, "garage": 4, "kind": "flat", "cbd": true}],
		["office_aurora", "office", "Офис в Аврора-Сити", 90.0, BS.OFFICE, Color(0.64, 0.72, 0.8), {"width": 38.0, "depth": 30.0, "price": 900000, "garage": 3, "kind": "office", "cbd": true}],
	],
	"sapphire": [
		["hospital_sapphire", "hospital", "Медцентр «Сапфир»", 13.0, BS.OFFICE, Color(0.95, 0.97, 0.98), {"width": 50.0, "depth": 28.0}],
		["police_sapphire", "police", "Туристическая полиция", 10.0, BS.PLAIN, Color(0.9, 0.93, 0.97), {"width": 34.0, "depth": 22.0}],
		["hotel_sapphire", "hotel", "Гранд-отель «Сапфир»", 64.0, BS.GLASS, Color(0.75, 0.9, 0.95), {"width": 74.0, "depth": 26.0}],
		["hotel_sapphire2", "hotel", "Отель «Белый парус»", 42.0, BS.APARTMENT, Color(0.98, 0.98, 0.98), {"width": 60.0, "depth": 24.0}],
		["hotel_sapphire3", "hotel", "Спа-отель «Нимфа»", 24.0, BS.APARTMENT, Color(0.92, 0.96, 0.9), {"width": 56.0, "depth": 26.0}],
		["food_sapphire", "food", "Ресторан «Лобстер»", 8.0, BS.SHOP, Color(0.98, 0.93, 0.86), {"width": 28.0, "depth": 18.0, "menu": "fine"}],
		["food_sapphire2", "food", "Пляжное кафе «Манго»", 6.0, BS.SHOP, Color(1.0, 0.84, 0.5), {"width": 24.0, "depth": 16.0}],
		["food_sapphire3", "food", "Рыбный дворик", 6.0, BS.SHOP, Color(0.7, 0.88, 0.92), {"width": 24.0, "depth": 16.0, "menu": "fish"}],
		["store_sapphire", "store", "Маркет «Прибой»", 6.0, BS.SHOP, Color(0.85, 0.95, 0.96), {"width": 24.0, "depth": 16.0}],
		["clothes_sapphire", "clothes", "Бутик «Ривьера»", 7.0, BS.SHOP, Color(0.98, 0.88, 0.9), {"width": 26.0, "depth": 16.0}],
		["club_sapphire", "club", "Казино-клуб «Сапфир»", 14.0, BS.SHOP, Color(0.16, 0.3, 0.55), {"width": 46.0, "depth": 30.0, "price": 780000, "income": 9100}],
		["villa_sapphire", "property", "Вилла «Белый песок»", 9.0, BS.APARTMENT, Color(0.99, 0.99, 0.97), {"width": 34.0, "depth": 22.0, "price": 1900000, "garage": 4, "kind": "mansion"}],
		["flat_sapphire", "property", "Апартаменты «Лазурь»", 32.0, BS.APARTMENT, Color(0.9, 0.96, 0.98), {"width": 32.0, "depth": 22.0, "price": 540000, "garage": 2, "kind": "flat"}],
	],
	"palma": [
		["hospital_palma", "hospital", "Больница Пальмейры", 11.0, BS.PLAIN, Color(0.96, 0.96, 0.92), {"width": 46.0, "depth": 26.0}],
		["police_palma", "police", "Участок Пальмейры", 8.0, BS.PLAIN, Color(0.75, 0.85, 0.92), {"width": 30.0, "depth": 20.0}],
		["hotel_palma", "hotel", "Отель «Тукан»", 26.0, BS.APARTMENT, Color(0.98, 0.9, 0.62), {"width": 48.0, "depth": 24.0}],
		["food_palma", "food", "Кафе «Ананас»", 6.0, BS.SHOP, Color(0.98, 0.86, 0.4), {"width": 24.0, "depth": 16.0}],
		["food_palma2", "food", "Гриль «Старый пират»", 6.0, BS.PLAIN, Color(0.66, 0.42, 0.28), {"width": 24.0, "depth": 16.0, "menu": "fish"}],
		["store_palma", "store", "Лавка «Тропики»", 6.0, BS.SHOP, Color(0.6, 0.86, 0.66), {"width": 24.0, "depth": 16.0}],
		["clothes_palma", "clothes", "Гавайские рубашки «Алоха»", 6.0, BS.SHOP, Color(0.95, 0.6, 0.6), {"width": 24.0, "depth": 16.0}],
		["bar_palma", "bar", "Бар «Кокосовый краб»", 7.0, BS.PLAIN, Color(0.5, 0.36, 0.25), {"width": 26.0, "depth": 18.0}],
		["guns_palma", "guns", "Охотничья лавка", 6.0, BS.PLAIN, Color(0.55, 0.5, 0.4), {"width": 24.0, "depth": 16.0}],
		["house_palma_isle", "property", "Бунгало в Пальмейре", 6.0, BS.PLAIN, Color(0.98, 0.94, 0.8), {"width": 24.0, "depth": 18.0, "price": 145000, "garage": 2, "kind": "house"}],
	],
	"fuego": [
		["hospital_fuego", "hospital", "Больница Порто-Негро", 11.0, BS.PLAIN, Color(0.94, 0.93, 0.9), {"width": 46.0, "depth": 26.0}],
		["police_fuego", "police", "Участок Порто-Негро", 8.0, BS.BRICK, Color(0.6, 0.55, 0.52), {"width": 30.0, "depth": 20.0}],
		["hotel_fuego", "hotel", "Отель «Вулкан»", 24.0, BS.APARTMENT, Color(0.85, 0.5, 0.36), {"width": 46.0, "depth": 24.0}],
		["food_fuego", "food", "Гриль «На лаве»", 6.0, BS.PLAIN, Color(0.4, 0.3, 0.28), {"width": 24.0, "depth": 16.0}],
		["food_fuego2", "food", "Таверна «Чёрный песок»", 6.0, BS.PLAIN, Color(0.95, 0.95, 0.92), {"width": 24.0, "depth": 16.0, "menu": "fish"}],
		["store_fuego", "store", "Маркет «Пепел»", 6.0, BS.SHOP, Color(0.75, 0.72, 0.68), {"width": 24.0, "depth": 16.0}],
		["clothes_fuego", "clothes", "Снаряжение «Восхождение»", 6.0, BS.SHOP, Color(0.85, 0.65, 0.4), {"width": 24.0, "depth": 16.0}],
		["bar_fuego", "bar", "Бар «Магма»", 7.0, BS.BRICK, Color(0.5, 0.2, 0.15), {"width": 26.0, "depth": 18.0}],
		["house_fuego", "property", "Дом с видом на вулкан", 7.0, BS.PLAIN, Color(0.97, 0.97, 0.95), {"width": 24.0, "depth": 18.0, "price": 120000, "garage": 2, "kind": "house"}],
	],
}
const ATMS := {"aurora": 9, "sapphire": 3, "palma": 2, "fuego": 2}
## sights: [island, id, name, place, yaw the visitor looks at it from]
const SIGHTS := [
	["aurora", "sight_tower", "Башня «Аврора»", Vector2(-2400, 11609)], ["aurora", "sight_hill", "Смотровая гора", Vector2(-3620, 12350)],
	["sapphire", "sight_lagoon", "Лагуна с виллами над водой", Vector2(11690, -1120)], ["sapphire", "sight_marina", "Яхтенная гавань", Vector2(13500, -1520)],
	["palma", "sight_temple", "Храм Солнца", Vector2(-11240, 456)], ["palma", "sight_falls", "Водопад Санта-Пальма", Vector2(-10700, 830)],
	["fuego", "sight_crater", "Кратер Фуэго", Vector2(11000, -11300)], ["fuego", "sight_springs", "Горячие источники", Vector2(10560, -10930)],
	["wild", "sight_village", "Заброшенная деревня", Vector2(-11720, -9800)], ["wild", "sight_radar", "Радарная станция", Vector2(-10950, -10350)],
	["wild", "sight_wreck", "Ржавый кит", Vector2(-11280, -8890)], ["wild", "sight_strip", "Старый аэродром", Vector2(-10480, -9330)], ["wild", "sight_bunker", "Бункер «Туман»", Vector2(-10180, -10684)],
]

static func build(gen: WorldGen, isles: Isles) -> void:
	var n0 := gen.nodes.size()
	var e0 := gen.edges.size()
	for s: Dictionary in Isles.LIST:
		if not (s["town"] as Array).is_empty() or not (s["roads"] as Array).is_empty():          # (the White Mountain has a road but no streets)
			var first := gen.edges.size()
			if String(s["id"]) == OwnCity.ID:
				CityGround.define(gen, isles, s)
			else:
				_streets(gen, isles, s)
			gen.isle_edges[String(s["id"])] = Vector2i(first, gen.edges.size())
		else:
			gen.isle_edges[String(s["id"])] = Vector2i.ZERO
	_join(gen, n0, e0)
	gen._index_side_roads()
	gen.airports.append(Isles.airport({"id": "", "town_name": "Сан-Мирадо", "air": {"o": Vector2(-1820, 1760), "w": 360.0, "run": [-1080.0, 520.0], "code": "SMX"}}))
	for s: Dictionary in Isles.LIST:
		var id := String(s["id"])
		gen.isle_specials[id] = []
		if id == OwnCity.ID:
			CityGround.define_blocks(gen)
		elif not (s["town"] as Array).is_empty():
			_town(gen, s)
		if s.has("air"):
			var a := Isles.airport(s)
			gen.airports.append(a)
			(gen.isle_specials[id] as Array).append({"type": "airport", "id": id})
			gen.add_poi("airport_" + id, "airport", "Аэропорт «%s»" % String(s["town_name"]), a["frame"] * Vector3(0, 0, -30), PI, {"isle": id, "face": Vector2(0, -1)})
		if s.has("port"):
			var pr := IsleBuild.pier(gen, id)
			var q: Vector2 = pr["p"] - (pr["d"] as Vector2) * 5.0
			for k in 12:
				if gen.height_at(q.x, q.y) > 1.0:
					break
				q -= (pr["d"] as Vector2) * 5.0
			gen.add_poi("port_" + id, "marina", ("Порт «%s»" % String(s["town_name"])) if String(s["town_name"]) != "" else "Старый причал", Vector3(q.x, gen.height_at(q.x, q.y), q.y), float(pr["yaw"]) + PI, {"isle": id})
	for g: Array in SIGHTS:
		var p: Vector2 = g[3]
		if String(g[1]) == "sight_wreck":
			p = IsleBuild.wreck_at(gen)
		gen.add_poi(g[1], "sight", g[2], Vector3(p.x, gen.height_at(p.x, p.y), p.y), 0.0, {"isle": g[0]})

# ------------------------------------------------------------------ streets
static func _streets(gen: WorldGen, isles: Isles, s: Dictionary) -> void:
	var t: Array = s["town"]
	var id := String(s["id"])
	var tag := {"west": true, "isle": id}
	for j in range(int(t[2]), int(t[3]) + 1) if not t.is_empty() else []:
		for i in range(int(t[0]), int(t[1]) + 1):
			if i < int(t[1]):
				gen._add_edge(gen._grid_node(i, j), gen._grid_node(i + 1, j), _kind(j - int(t[2])), tag)
			if j < int(t[3]) and not (Isles.AURORA_PARK.has(Vector2i(i, j)) and Isles.AURORA_PARK.has(Vector2i(i - 1, j))):      # (no avenue through the park and its tower)
				gen._add_edge(gen._grid_node(i, j), gen._grid_node(i, j + 1), _kind(i - int(t[0])), tag)
	var known := {}
	for r: Dictionary in isles.paths[id]:
		var prev := -1
		var pts: PackedVector3Array = r["pts"]
		for k in pts.size():
			var p := pts[k]
			var key := Vector2i(roundi(p.x), roundi(p.z))
			var g := Vector2i(roundi(p.x / WorldGen.GRID), roundi(p.z / WorldGen.GRID))
			var nd := -1
			if known.has(key):
				nd = known[key]
			elif gen.node_grid.has(g) and Vector2(g * int(WorldGen.GRID)).distance_to(Vector2(p.x, p.z)) < 1.5:
				nd = gen.node_grid[g]
			else:
				nd = gen._add_node(p)
				known[key] = nd
			if prev >= 0 and prev != nd:
				gen._add_edge(prev, nd, int(r["type"]), {"name": r["name"], "west": true, "isle": id})
			prev = nd

## every fourth street is an avenue
static func _kind(line: int) -> int:
	return RT.AVENUE if posmod(line, 4) == 0 else RT.STREET

static func _join(gen: WorldGen, n0: int, e0: int) -> void:
	gen.node_signal.resize(gen.nodes.size())
	for n in range(n0, gen.nodes.size()):
		var p := gen.nodes[n]
		gen.node_signal[n] = 1 if (gen.node_edges[n] as Array).size() >= 3 and WorldGen.district_at(p.x, p.z) in [D.AURORA_CITY, D.AURORA_CBD, D.NOVA_CITY] else 0
		if not (gen.node_edges[n] as Array).is_empty():
			gen.astar.add_point(n, p)
	for e in range(e0, gen.edges.size()):
		if not gen.live_edge(e):
			continue
		gen.astar.connect_points(int(gen.edges[e]["a"]), int(gen.edges[e]["b"]), true)

# ------------------------------------------------------------------ blocks
static func _town(gen: WorldGen, s: Dictionary) -> void:
	var id := String(s["id"])
	var t: Array = s["town"]
	var cells: Array = []
	for j in range(int(t[2]), int(t[3])):
		for i in range(int(t[0]), int(t[1])):
			var c := gen._make_cell(i, j)
			if not c.is_empty():
				c["isle"] = id
				cells.append(c)
	var r := RandomNumberGenerator.new()
	r.seed = hash("town_" + id) & 0xffffff
	if id == "aurora":
		for pk: Vector2i in Isles.AURORA_PARK:
			gen.cells[pk]["kind"] = "park"
			gen.parks.append(gen.cells[pk]["slab"])
	else:
		# a green square in the middle of the town
		var mid := Vector2i((int(t[0]) + int(t[1])) / 2, (int(t[2]) + int(t[3])) / 2)
		gen.cells[mid]["kind"] = "park"
		gen.parks.append(gen.cells[mid]["slab"])
	var b0 := gen.buildings.size()
	for k in 2 if id == "aurora" else 1:
		var gc := _free(cells, r, func(c: Dictionary) -> bool: return (c["roads"] as Array).any(func(e: int) -> bool: return e >= 0 and int(gen.edges[e]["type"]) == RT.AVENUE) and int(c["district"]) != D.AURORA_CBD)
		gc["kind"] = "gas"
		var face := gen._street_side(gc)
		var gb: Rect2 = gc["build"]
		(gen.isle_specials[id] as Array).append({"type": "gas", "rect": gb, "y": gc["y"], "face": face})
		var c3 := gb.get_center()
		var gid := "gas_%s%s" % [id, "" if k == 0 else str(k + 1)]
		gen.add_poi(gid, "gas", "Заправка «Петро» (%s)" % String(s["town_name"]), Vector3(c3.x, float(gc["y"]) + 0.15, c3.y), atan2(face.x, face.y),
			{"rect": gb, "face": face, "shop": WorldGen.gas_shop_door(gb, face, float(gc["y"]) + 0.15), "isle": id})
	for k in 3 if id == "aurora" else 1:
		var pc := _free(cells, r, func(_c: Dictionary) -> bool: return true)
		pc["kind"] = "parking"
		var pb: Rect2 = pc["build"]
		(gen.isle_specials[id] as Array).append({"type": "parking", "rect": pb, "y": pc["y"]})
		gen.add_poi("parking_%s_%d" % [id, k], "parking", "Парковка", Vector3(pb.get_center().x, float(pc["y"]) + 0.15, pb.get_center().y), 0.0, {"rect": pb, "isle": id})
	for q: Array in PLACES[id]:
		var ex: Dictionary = (q[6] as Dictionary).duplicate()
		var want := bool(ex.get("cbd", false))
		var cell := _free(cells, r, func(c: Dictionary) -> bool: return (int(c["district"]) == D.AURORA_CBD) == want)
		if cell.is_empty():
			push_warning("no block for " + String(q[0]))
			continue
		ex.erase("cbd")
		ex["isle"] = id
		var p := gen._poi_building(cell, q[0], q[1], q[2], q[3], q[4], q[5], ex)
		if String(q[1]) == "property":
			var f: Vector2 = p["face"]
			gen.spawn_points[String(q[0])] = [(p["pos"] as Vector3) + Vector3(f.x, 0.4, f.y) * 2.5, float(p["yaw"])]
	for c in cells:
		if c["kind"] == "block":
			gen._fill_block(c)
	var houses := []
	for i2 in range(b0, gen.buildings.size()):
		houses.append(i2)
	LifePlaces.atms_for(gen, r, houses, int(ATMS[id]), "atm_%s_" % id, id)

static func _free(cells: Array, r: RandomNumberGenerator, ok: Callable) -> Dictionary:
	var l := cells.filter(func(c: Dictionary) -> bool: return c["kind"] == "block" and ok.call(c))
	return {} if l.is_empty() else l[r.randi() % l.size()]

# ------------------------------------------------------------------ what stands in a block
static func fill(gen: WorldGen, cell: Dictionary, r: RandomNumberGenerator) -> void:
	var d := int(cell["district"])
	var b: Rect2 = cell["build"]
	match d:
		D.AURORA_CBD:
			var tall := clampf(1.0 - b.get_center().distance_to(Vector2(-2400, 10920)) / 620.0, 0.15, 1.0)
			var parts := [b] if r.randf() < 0.5 else (gen._split_rect(b, 2, r.randf() < 0.5) if r.randf() < 0.7 else gen._quarter(b))
			for p in parts:
				var pr := (p as Rect2).grow(-r.randf_range(2.0, 7.0))
				var hh := r.randf_range(50.0, 90.0) + tall * tall * r.randf_range(70.0, 210.0)
				var bd := gen._add_building(cell, pr, hh, BS.GLASS if r.randf() < 0.75 else BS.OFFICE, {"color": gen._palette(d, r)})
				if hh > 80.0 and r.randf() < 0.75:
					var t1 := pr.grow(-pr.size.x * r.randf_range(0.1, 0.18))
					bd["tiers"] = [[t1, hh * r.randf_range(0.15, 0.3)]]
				if r.randf() < 0.45:
					bd["podium"] = r.randf_range(6.0, 12.0)
				if hh > 130.0 and r.randf() < 0.3:
					bd["helipad"] = true
				if r.randf() < 0.4:
					bd["antenna"] = r.randf_range(8.0, 34.0)
		D.AURORA_CITY:
			if r.randf() < 0.28:
				# slab blocks in a green yard
				for p in gen._split_rect(b, 2, r.randf() < 0.5):
					gen._add_building(cell, (p as Rect2).grow(-r.randf_range(8.0, 13.0)), r.randi_range(12, 26) * 3.3, BS.APARTMENT if r.randf() < 0.6 else BS.GLASS, {"color": gen._palette(d, r), "roof_items": true})
			else:
				gen._fill_perimeter(cell, r, d)
		D.SAPPHIRE_TOWN:
			if r.randf() < 0.55:
				gen._fill_houses(cell, r, 38.0, Vector2(19, 22), true)
			else:
				gen._fill_perimeter(cell, r, d)
		_: gen._fill_perimeter(cell, r, d)

## how high and in which style the houses of a street are
static func street(d: int, r: RandomNumberGenerator) -> Array:
	match d:
		D.NOVA_CITY: return CityGround.storeys(r)
		D.AURORA_CITY: return [r.randi_range(5, 14) if r.randf() < 0.75 else r.randi_range(15, 24), BS.SHOP if r.randf() < 0.45 else (BS.APARTMENT if r.randf() < 0.7 else BS.OFFICE)]
		D.SAPPHIRE_TOWN: return [r.randi_range(3, 7) if r.randf() < 0.8 else r.randi_range(9, 16), BS.SHOP if r.randf() < 0.5 else BS.APARTMENT]
		D.PALMA_TOWN: return [r.randi_range(1, 3), BS.SHOP if r.randf() < 0.45 else BS.PLAIN]
		D.FUEGO_TOWN: return [r.randi_range(1, 3), BS.SHOP if r.randf() < 0.35 else (BS.PLAIN if r.randf() < 0.75 else BS.BRICK)]
	return []

static func palette(d: int, r: RandomNumberGenerator) -> Color:
	match d:
		D.NOVA_CITY: return CityGround.paint(r)
		D.AURORA_CBD: return [Color(0.42, 0.56, 0.68), Color(0.3, 0.42, 0.55), Color(0.62, 0.72, 0.78), Color(0.25, 0.36, 0.42), Color(0.5, 0.66, 0.68)][r.randi() % 5]
		D.AURORA_CITY: return [Color(0.86, 0.89, 0.91), Color(0.72, 0.79, 0.84), Color(0.93, 0.9, 0.84), Color(0.66, 0.74, 0.72), Color(0.82, 0.74, 0.66), Color(0.95, 0.96, 0.97)][r.randi() % 6]
		D.SAPPHIRE_TOWN: return [Color(0.99, 0.98, 0.95), Color(0.9, 0.97, 0.98), Color(0.99, 0.93, 0.84), Color(0.84, 0.94, 0.95), Color(1.0, 0.97, 0.9)][r.randi() % 5]
		D.PALMA_TOWN: return [Color(0.98, 0.78, 0.42), Color(0.55, 0.84, 0.78), Color(0.98, 0.62, 0.52), Color(0.72, 0.88, 0.55), Color(0.98, 0.93, 0.75), Color(0.6, 0.76, 0.92)][r.randi() % 6]
		D.FUEGO_TOWN: return [Color(0.97, 0.96, 0.94), Color(0.92, 0.9, 0.86), Color(0.42, 0.38, 0.37), Color(0.8, 0.45, 0.33), Color(0.96, 0.95, 0.9)][r.randi() % 5]
	return Color.WHITE
