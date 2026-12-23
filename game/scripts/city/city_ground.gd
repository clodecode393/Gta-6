class_name CityGround
extends RefCounted
## Streets and blocks of the player's city as parts of the world itself: the same junctions, roads, pavements and houses as
## everywhere else, so that cars, people, navigator and map know them. define() puts them in when the world is made from a
## save, street() and block() change them while one plays.

const TURF := "turf"                 # a block nobody has a street to
const LOT := "lot"                   # a free block with a pavement

static var edge := {}                # "h3.9" -> number of the road
static var turf := {}                # Vector2i -> block without a street (not in gen.cells: nobody walks there)

static func world_ij(i: int, j: int) -> Vector2i:
	return Vector2i(OwnCity.I0 + i, OwnCity.J0 + j)

static func centre(i: int, j: int) -> Vector3:
	return Vector3((OwnCity.I0 + i + 0.5) * WorldGen.GRID, WorldGen.CITY_Y, (OwnCity.J0 + j + 0.5) * WorldGen.GRID)

static func at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / WorldGen.GRID) - OwnCity.I0, floori(p.z / WorldGen.GRID) - OwnCity.J0)

# ------------------------------------------------------------------ when the world is made
static func define(gen: WorldGen, isles: Isles, s: Dictionary) -> void:
	edge.clear()
	turf.clear()
	var tag := {"west": true, "isle": OwnCity.ID}
	for r: String in OwnCity.all_roads():
		var e: Array = OwnCity.ends(r)
		var a := world_ij(e[0].x, e[0].y)
		var b := world_ij(e[1].x, e[1].y)
		var on := OwnCity.has() and OwnCity.has_road(r)
		var id := gen._add_edge(gen._grid_node(a.x, a.y), gen._grid_node(b.x, b.y), int(OwnCity.st()["roads"][r]) if on else 0, tag)
		edge[r] = id
		if not on:
			_cut(gen, id)
	for rd: Dictionary in isles.paths[OwnCity.ID]:          # the road from the pier
		var prev := -1
		for p: Vector3 in rd["pts"]:
			var g := Vector2i(roundi(p.x / WorldGen.GRID), roundi(p.z / WorldGen.GRID))
			var nd := int(gen.node_grid[g]) if gen.node_grid.has(g) and Vector2(g * int(WorldGen.GRID)).distance_to(Vector2(p.x, p.z)) < 1.5 else gen._add_node(p)
			if prev >= 0 and prev != nd:
				gen._add_edge(prev, nd, int(rd["type"]), {"name": rd["name"], "west": true, "isle": OwnCity.ID})
			prev = nd

static func _cut(gen: WorldGen, id: int) -> void:
	var ed: Dictionary = gen.edges[id]
	ed["dead"] = true
	(gen.node_edges[ed["a"]] as Array).erase(id)
	(gen.node_edges[ed["b"]] as Array).erase(id)

static func define_blocks(gen: WorldGen) -> void:
	for j in OwnCity.H:
		for i in OwnCity.W:
			_block(gen, i, j)

# ------------------------------------------------------------------ while one plays
static func _signal(gen: WorldGen, n: int) -> void:
	gen.node_signal[n] = 1 if (gen.node_edges[n] as Array).size() >= 3 else 0

static func street(gen: WorldGen, r: String) -> void:
	var id: int = edge[r]
	var ed: Dictionary = gen.edges[id]
	var a: int = ed["a"]
	var b: int = ed["b"]
	if OwnCity.has_road(r):
		var t := int(OwnCity.st()["roads"][r])
		ed["type"] = t
		ed["width"] = WorldGen.ROAD_WIDTH[t]
		ed["lanes"] = WorldGen.LANES[t]
		ed["speed"] = WorldGen.ROAD_SPEED[t]
		if ed.get("dead", false):
			ed.erase("dead")
			(gen.node_edges[a] as Array).append(id)
			(gen.node_edges[b] as Array).append(id)
			for n: int in [a, b]:
				if not gen.astar.has_point(n):
					gen.astar.add_point(n, gen.nodes[n])
			gen.astar.connect_points(a, b, true)
	elif not ed.get("dead", false):
		_cut(gen, id)
		gen.astar.disconnect_points(a, b)
		for n2: int in [a, b]:
			if (gen.node_edges[n2] as Array).is_empty():
				gen.astar.remove_point(n2)
	_signal(gen, a)
	_signal(gen, b)

## takes away what stands in the block and puts up what belongs there now
static func block(gen: WorldGen, i: int, j: int) -> void:
	var key := world_ij(i, j)
	for b: Dictionary in gen.buildings_of(OwnCity.ID).duplicate():
		if b["cell"] == key:
			b["gone"] = true
			(gen._by_isle[OwnCity.ID] as Array).erase(b)
	for p: Dictionary in gen.pois.filter(func(q: Dictionary) -> bool: return q.get("own_lot", Vector2i(99, 99)) == Vector2i(i, j)):
		gen.pois.erase(p)
		gen.poi_by_id.erase(p["id"])
	var first := gen.buildings.size()
	_block(gen, i, j)
	if not gen._by_isle.has(OwnCity.ID):
		gen._by_isle[OwnCity.ID] = []
	(gen._by_isle[OwnCity.ID] as Array).append_array(gen.buildings.slice(first))

static func _block(gen: WorldGen, i: int, j: int) -> void:
	var key := world_ij(i, j)
	gen.cells.erase(key)
	turf.erase(key)
	var c := gen._make_cell(key.x, key.y)
	if c.is_empty():
		var full := Rect2(Vector2(key) * WorldGen.GRID, Vector2.ONE * WorldGen.GRID)
		turf[key] = {"key": key, "district": WorldGen.D.NOVA_CITY, "slab": full, "build": full, "roads": [-1, -1, -1, -1], "kind": TURF, "y": WorldGen.CITY_Y, "sloped": false, "sidewalk": 0.0, "isle": OwnCity.ID}
		return
	c["isle"] = OwnCity.ID
	c["kind"] = LOT
	var q := OwnCity.lot(OwnCity.lot_key(i, j)) if OwnCity.has() else {}
	if OwnCity.ready(q):
		_fill(gen, c, q, i, j)

# ------------------------------------------------------------------ what the houses are like
static var _low := 2                 # storeys and style of the street that is being built (see IsleTowns.street)
static var _high := 5
static var _style := WorldGen.BS.APARTMENT

static func storeys(r: RandomNumberGenerator) -> Array:
	return [r.randi_range(_low, _high), _style if _style != WorldGen.BS.SHOP or r.randf() < 0.75 else WorldGen.BS.APARTMENT]

static func paint(r: RandomNumberGenerator) -> Color:
	return [Color(0.93, 0.94, 0.95), Color(0.98, 0.93, 0.84), Color(0.8, 0.87, 0.9), Color(0.88, 0.8, 0.72), Color(0.76, 0.83, 0.77), Color(0.95, 0.86, 0.8)][r.randi() % 6]

static func _fill(gen: WorldGen, c: Dictionary, q: Dictionary, i: int, j: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(q["s"]) + 1
	var l := int(q["l"])
	var b: Rect2 = c["build"]
	var m := b.get_center()
	c["kind"] = "block"
	c["own"] = String(q["k"])
	var n := "%d" % (j * OwnCity.W + i)
	match String(q["k"]):
		"houses": gen._fill_houses(c, r, [19.0, 16.0, 13.6][l - 1], Vector2(10 + l, 12 + l), false)
		"flats":
			for p: Rect2 in gen._split_rect(b, 2, r.randf() < 0.5):
				gen._add_building(c, p.grow(-11.0 + l), [6, 10, 15][l - 1] * 3.3 + r.randi_range(0, 2) * 3.3, WorldGen.BS.APARTMENT, {"color": paint(r), "roof_items": true})
		"tower":
			var h: float = [96.0, 138.0, 190.0][l - 1] + r.randf_range(0.0, 14.0)
			var w := Rect2(m - Vector2(19, 19), Vector2(38, 38))
			gen._add_building(c, w, h, WorldGen.BS.GLASS if r.randf() < 0.5 else WorldGen.BS.APARTMENT, {"color": paint(r), "podium": 7.0, "tiers": [[w.grow(-5.0), h * 0.2]], "helipad": l == 3})
			for sx: float in [-1.0, 1.0]:
				gen._add_building(c, Rect2(m + Vector2(sx * 36.0 - 10.0, -14.0), Vector2(20, 28)), 13.0 + l * 4.0, WorldGen.BS.APARTMENT, {"color": paint(r), "roof_items": true})
		"shops":
			_low = l
			_high = l + 2
			_style = WorldGen.BS.SHOP
			_side(gen, c, r, i, j, [["store", "Маркет «%s»" % ["Рядом", "Корзинка", "Перекрёсток", "24 часа"][r.randi() % 4], {"width": 26.0, "depth": 16.0}]])
			if l >= 1:
				_other(gen, c, r, n, "food", "Кафе «%s»" % ["Лимон", "Утро", "Базилик", "Веранда"][r.randi() % 4], Vector2(26, 16))
		"mall":
			_poi(gen, c, i, j, "mall_own" + n, "mall", "ТЦ «%s»" % OwnCity.title(), 13.0 + l * 6.0, WorldGen.BS.SHOP, Color(0.84, 0.9, 0.95), {"width": 74.0 + l * 6.0, "depth": 58.0 + l * 6.0})
		"office":
			var h2: float = [34.0, 52.0, 74.0][l - 1]
			for p2: Rect2 in gen._split_rect(b, 2, r.randf() < 0.5):
				gen._add_building(c, p2.grow(-9.0), h2 + r.randf_range(-5.0, 9.0), WorldGen.BS.OFFICE if r.randf() < 0.6 else WorldGen.BS.GLASS, {"color": paint(r), "roof_items": true})
		"sky":
			var h3: float = [140.0, 205.0, 285.0][l - 1] + r.randf_range(0.0, 18.0)
			var w3 := Rect2(m - Vector2(24, 24), Vector2(48, 48))
			var t1 := w3.grow(-6.0)
			gen._add_building(c, w3, h3, WorldGen.BS.GLASS, {"color": [Color(0.42, 0.56, 0.68), Color(0.3, 0.42, 0.55), Color(0.5, 0.66, 0.68)][r.randi() % 3], "podium": 10.0, "tiers": [[t1, h3 * 0.22], [t1.grow(-5.0), h3 * 0.12]], "antenna": 26.0})
		"works":
			gen._add_building(c, Rect2(b.position + Vector2(8, 8), Vector2(b.size.x - 16.0, b.size.y * 0.5 - 12.0)), 9.0 + l * 2.0, WorldGen.BS.WAREHOUSE, {"color": Color(0.8, 0.84, 0.88)})
			gen._add_building(c, Rect2(Vector2(b.position.x + 8, m.y + 12.0), Vector2(b.size.x * 0.4, b.size.y * 0.5 - 22.0)), 11.0 + l * 6.0, WorldGen.BS.OFFICE, {"color": Color(0.7, 0.78, 0.86), "roof_items": true})
		"hotel":
			_poi(gen, c, i, j, "hotel_own" + n, "hotel", "Отель «%s»" % OwnCity.title(), [32.0, 52.0, 84.0][l - 1], WorldGen.BS.GLASS if l == 3 else WorldGen.BS.APARTMENT, Color(0.95, 0.94, 0.9), {"width": 62.0, "depth": 24.0})
		"school":
			var f := gen._street_side(c)
			var back := Rect2(m - Vector2(32, 11), Vector2(64, 22)) if absf(f.y) > 0.5 else Rect2(m - Vector2(11, 32), Vector2(22, 64))
			back.position += f * 26.0
			gen._add_building(c, back, 7.0 + l * 3.3, WorldGen.BS.PLAIN, {"color": Color(0.96, 0.86, 0.6), "face": f, "roof_items": true})
		"clinic":
			_poi(gen, c, i, j, "hospital_own" + n, "hospital", "Больница «%s»" % OwnCity.title(), 13.0 + l * 7.0, WorldGen.BS.OFFICE, Color(0.94, 0.96, 0.98), {"width": 66.0, "depth": 34.0})
		"police":
			_poi(gen, c, i, j, "police_own" + n, "police", "Полиция города «%s»" % OwnCity.title(), 8.0 + l * 3.0, WorldGen.BS.PLAIN, Color(0.78, 0.85, 0.94), {"width": 40.0, "depth": 24.0})
		"fire":
			var f2 := gen._street_side(c)
			var g := Rect2(m - Vector2(20, 10), Vector2(40, 20)) if absf(f2.y) > 0.5 else Rect2(m - Vector2(10, 20), Vector2(20, 40))
			g.position -= f2 * 16.0
			gen._add_building(c, g, 7.0 + l * 2.0, WorldGen.BS.BRICK, {"color": Color(0.75, 0.32, 0.27), "face": f2})
		"station":
			var f3 := gen._street_side(c)
			var g3 := Rect2(m - Vector2(26, 8), Vector2(52, 16)) if absf(f3.y) > 0.5 else Rect2(m - Vector2(8, 26), Vector2(16, 52))
			g3.position -= f3 * 34.0
			gen._add_building(c, g3, 6.0 + l * 2.0, WorldGen.BS.GLASS, {"color": Color(0.7, 0.85, 0.9), "face": f3})
		"park":
			c["kind"] = "park"
		_: c["kind"] = LOT          # (the stadium and the wind turbines are put up by CityWorld)

static func _mark(gen: WorldGen, id: String, i: int, j: int) -> void:
	gen.poi_by_id[id]["own_lot"] = Vector2i(i, j)

static func _poi(gen: WorldGen, c: Dictionary, i: int, j: int, id: String, type: String, name: String, h: float, style: int, col: Color, ex: Dictionary) -> void:
	ex["isle"] = OwnCity.ID
	gen._poi_building(c, id, type, name, h, style, col, ex)
	_mark(gen, id, i, j)
	c["kind"] = "block"

## one shop to walk into on the busiest side; round it the ordinary row of houses with shops below
static func _side(gen: WorldGen, c: Dictionary, r: RandomNumberGenerator, i: int, j: int, list: Array) -> void:
	for q: Array in list:
		_poi(gen, c, i, j, "%s_own%d" % [q[0], j * OwnCity.W + i], q[0], q[1], 7.0, WorldGen.BS.SHOP, paint(r), q[2])
	var taken: Rect2 = gen.buildings.back()["rect"]
	var n := gen.buildings.size()
	gen._fill_perimeter(c, r, WorldGen.D.NOVA_CITY)
	for k in range(gen.buildings.size() - 1, n - 1, -1):
		if (gen.buildings[k]["rect"] as Rect2).intersects(taken.grow(1.0)):
			gen.buildings.remove_at(k)

## a second place on another side of the block: takes over one of the houses there
static func _other(gen: WorldGen, c: Dictionary, _r: RandomNumberGenerator, n: String, type: String, name: String, _size: Vector2) -> void:
	var k := gen.buildings.size() - 1
	while k >= 0 and gen.buildings[k]["cell"] == c["key"]:
		var b: Dictionary = gen.buildings[k]
		var rc: Rect2 = b["rect"]
		if String(b["poi"]) == "" and b.has("face") and minf(rc.size.x, rc.size.y) > 13.0:
			var f: Vector2 = b["face"]
			var id := "%s_own%s" % [type, n]
			var m := rc.get_center()
			var d := m + Vector2(f.x * rc.size.x, f.y * rc.size.y) * 0.5 + f * 1.2
			b["poi"] = id
			b["style"] = WorldGen.BS.SHOP
			b["sign"] = name
			var p := gen.add_poi(id, type, name, Vector3(d.x, float(b["y0"]), d.y), atan2(f.x, f.y), {"isle": OwnCity.ID})
			p["building"] = k
			p["lot"] = c["build"]
			p["face"] = f
			var ij: Vector2i = (c["key"] as Vector2i) - Vector2i(OwnCity.I0, OwnCity.J0)
			_mark(gen, id, ij.x, ij.y)
			return
		k -= 1

# ------------------------------------------------------------------ the pieces of the world
## what belongs to the squares the world is put up by (see WorldBuilder.chunk_data)
static func chunks(gen: WorldGen) -> Dictionary:
	var out := {}
	var add := func(p: Vector2, kind: String, v: Variant) -> void:
		var k := gen.chunk_of(p.x, p.y)
		if not out.has(k):
			out[k] = {"edges": [], "nodes": [], "cells": [], "buildings": []}
		(out[k][kind] as Array).append(v)
	var span: Vector2i = gen.isle_edges[OwnCity.ID]
	var seen := {}
	for e in range(span.x, span.y):
		var ed: Dictionary = gen.edges[e]
		var a: Vector3 = gen.nodes[ed["a"]]
		var b: Vector3 = gen.nodes[ed["b"]]
		if gen.live_edge(e):
			add.call(Vector2(a.x + b.x, a.z + b.z) * 0.5, "edges", e)
			for n: int in [ed["a"], ed["b"]]:
				if not seen.has(n):
					seen[n] = true
					add.call(Vector2(gen.nodes[n].x, gen.nodes[n].z), "nodes", n)
	for j in OwnCity.H:
		for i in OwnCity.W:
			var key := world_ij(i, j)
			var c: Dictionary = gen.cells.get(key, turf.get(key, {}))
			if not c.is_empty():
				add.call((c["slab"] as Rect2).get_center(), "cells", c)
	for k2 in range(gen.home_buildings, gen.buildings.size()):
		var q: Dictionary = gen.buildings[k2]
		if not q.has("gone") and gen.cells.has(q["cell"]) and String((gen.cells[q["cell"]] as Dictionary).get("isle", "")) == OwnCity.ID:
			add.call((q["rect"] as Rect2).get_center(), "buildings", k2)
	return out
