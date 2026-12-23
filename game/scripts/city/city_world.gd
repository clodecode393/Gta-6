class_name CityWorld
extends Node3D
## The player's city in the world: puts new streets and blocks up at once, building sites with cranes, what stands in the
## yards (stadium, wind turbines, school yards, bus platforms), the city's buses, the plan at the entrance.

const NEAR := 430.0
const FAR := 950.0

var world: GameWorld
var gen: WorldGen
var kits := {}                       # lot key -> {kit, node, col, ped, lamps, spin, sign}
var _t := 0.0
var _t2 := 0.0
var _want := {}                      # lots to be put up anew
var _hlod := false
var _map := false
var buses: Array = []                # cars of the traffic
var way := {}
var _way_rev := -1
var _gate: Dictionary = {}
var _clock := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	var all := CityGround.chunks(gen)
	for k in all:
		world.builder.chunk_data[k] = all[k]

func _exit_tree() -> void:
	for k in kits.keys():
		_drop(k)

# ------------------------------------------------------------------ something was built
func changed(roads: Array, lots: Array) -> void:
	if gen == null:
		return
	var blocks := {}
	for k: String in lots:
		blocks[OwnCity.lot_ij(k)] = true
	for r: String in roads:
		CityGround.street(gen, r)
		if not OwnCity.has_road(r):
			_clear_street(int(CityGround.edge[r]))
		for q: Vector2i in OwnCity.beside(r):
			blocks[q] = true
	if not roads.is_empty():
		gen._side_roads.clear()
		gen._index_side_roads()
	var hit := {}
	for q2: Vector2i in blocks:
		CityGround.block(gen, q2.x, q2.y)
		_want[OwnCity.lot_key(q2.x, q2.y)] = true
		var c := CityGround.centre(q2.x, q2.y)
		for dx: float in [-66.0, 0.0, 66.0]:
			for dz: float in [-66.0, 0.0, 66.0]:
				hit[gen.chunk_of(c.x + dx, c.z + dz)] = true
	_rebuild(hit)
	_hlod = true
	_map = true
	_t = 0.0
	_make_room(blocks)

func _rebuild(keys: Dictionary) -> void:
	var wb := world.builder
	var all := CityGround.chunks(gen)
	wb._epoch += 1                       # (a square that is being put up in the background starts again)
	wb._in_progress.clear()
	for k: Vector2i in keys:
		if not all.has(k):
			continue
		wb.chunk_data[k] = all[k]
		if wb.built.has(k):
			wb._unload_chunk(k)
			wb._build_chunk(wb.city_root, k, all[k], 0)
		if world.streamer.loaded.has(k):
			world.streamer._unload(k)
			world.streamer._load(k)

## nobody is walled in: the player and the cars standing on the new block go to the street
func _make_room(blocks: Dictionary) -> void:
	var pl := world.player
	for q: Vector2i in blocks:
		var key := CityGround.world_ij(q.x, q.y)
		for p: Ped in world.peds.peds.duplicate():
			if is_instance_valid(p) and p.cell.get("key", Vector2i.ZERO) == key and p.mission_tag == "":
				world.peds.recycle(p)
		var c: Dictionary = gen.cells.get(key, {})
		if c.is_empty():
			continue
		for b: Dictionary in gen.buildings_of(OwnCity.ID):
			if b["cell"] != key:
				continue
			var r := (b["rect"] as Rect2).grow(2.0)
			var at := pl.vehicle.global_position if pl.vehicle != null else pl.global_position
			if r.has_point(Vector2(at.x, at.z)) and at.y < float(b["y0"]) + float(b["h"]) and world.interactions.inside == null:
				var rp := gen.nearest_road_point(at)
				world.teleport((rp[2] as Vector3) + Vector3(0, 0.6, 0), pl.yaw)

func _clear_street(e: int) -> void:
	var tm := world.traffic
	for k in range(tm.cars.size() - 1, -1, -1):
		if int(tm.cars[k]["e"]) == e:
			tm._remove(k, true)

## the skyline seen from afar
func _far_houses() -> void:
	if not world.isle.up.has(OwnCity.ID):
		return
	var got: Dictionary = world.isle.up[OwnCity.ID]
	for m in got["hlod"]:
		world.builder.hlod_instances.erase(m)
		(m as Node).queue_free()
	(got["hlod"] as Array).clear()
	var groups := {}
	for b: Dictionary in gen.buildings_of(OwnCity.ID):
		var c := (b["rect"] as Rect2).get_center()
		var k := Vector2i(floori(c.x / WorldBuilder.SUPER), floori(c.y / WorldBuilder.SUPER))
		if not groups.has(k):
			groups[k] = MeshBuilder.new()
			(groups[k] as MeshBuilder).use_uv2 = true
		var mb: MeshBuilder = groups[k]
		mb.col = b["color"]
		mb.uv2 = Vector2(float(b["seed"]), float(b["style"]))
		for p in WorldBuilder.parts_of(b, gen.cells):
			var r: Rect2 = (p[0] as Rect2).grow(-0.35)
			mb.add_box(Vector3(r.position.x, float(p[1]), r.position.y), Vector3(r.end.x, float(p[2]) - 0.3, r.end.y), false, true, float(p[1]))
	for k2: Vector2i in groups:
		var mi := world.builder._add_mesh(got["root"], groups[k2], Mats.get_mat("building"), Vector3((k2.x + 0.5) * WorldBuilder.SUPER, 0, (k2.y + 0.5) * WorldBuilder.SUPER), false, false)
		if mi:
			(got["hlod"] as Array).append(mi)
			world.builder.hlod_instances.append(mi)
	world.builder.apply_settings()

# ------------------------------------------------------------------ what stands near the player
func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	_clock += delta
	for k in kits:
		for n: Array in kits[k]["spin"]:
			(n[0] as Node3D).rotate_object_local(Vector3(0, 0, 1), delta * float(n[1]))
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	var p := world.map_pos()
	var here := Isles.land(p) == OwnCity.ID
	if _hlod:
		_hlod = false
		_far_houses()
	if _map and world.hud.overlay == null:
		_map = false
		world.hud.redraw_isle(OwnCity.ID)
	_entrance(here)
	if not here and kits.is_empty():
		return
	if world.interactions.inside != null:
		return
	var lots: Dictionary = OwnCity.st()["lots"] if OwnCity.has() else {}
	var put := false
	for k2: String in lots:
		var ij := OwnCity.lot_ij(k2)
		var c := CityGround.centre(ij.x, ij.y)
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		var big := not OwnCity.ready(lots[k2]) or String(lots[k2]["k"]) in ["sport", "power"]
		var lim := FAR if big else NEAR
		if _want.has(k2) and kits.has(k2):
			_drop(k2)
		_want.erase(k2)
		if kits.has(k2):
			if d > lim + 90.0:
				_drop(k2)
			else:
				_live(k2, d)
		elif d < lim and not put:
			put = true                       # (one at a time)
			_put(k2, lots[k2], ij)
	for k3: String in kits.keys():
		if not lots.has(k3):
			_drop(k3)
	if here:
		_run_buses()

func _drop(k: String) -> void:
	var q: Dictionary = kits[k]
	kits.erase(k)
	for x in q["ped"]:
		if is_instance_valid(x) and world.peds != null:
			world.peds.recycle(x)
	for pt: Dictionary in (q["kit"] as BuildKit).points:
		if world.life != null:
			world.life.remove_point(pt["id"])
	(q["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(q["col"])
	if is_instance_valid(q["node"]):
		(q["node"] as Node).queue_free()

func _live(k: String, d: float) -> void:
	var q: Dictionary = kits[k]
	var kit: BuildKit = q["kit"]
	var burn := world.sky.lights_on > 0.3 and d < 260.0
	if burn != bool(q["lamps"]):
		q["lamps"] = burn
		for l: OmniLight3D in kit.lamps:
			l.visible = burn
	var day := Game.time_hours > 7.5 and Game.time_hours < 21.0
	if d < 110.0 and day and not bool(q["on"]):
		q["on"] = true
		for e: Dictionary in kit.people.slice(0, 5 if Settings.ped_count() > 25 else 3):
			(q["ped"] as Array).append(world.empire.put_person(kit.xf, e))
	elif bool(q["on"]) and (d > 140.0 or not day):
		q["on"] = false
		for x in q["ped"]:
			if is_instance_valid(x):
				world.peds.recycle(x)
		(q["ped"] as Array).clear()
	if d < 170.0 and (q["cars"] as Array).size() < kit.cars.size():          # (one a step)
		var e2: Dictionary = kit.cars[(q["cars"] as Array).size()]
		var rec: Dictionary = {"color": "f2f2f2", "color2": "2a7fb8"}
		rec.merge(e2["rec"], true)
		var n := EmpireWorld.car_node(rec, true)
		n.position = e2["pos"]
		n.rotation.y = float(e2["yaw"])
		(q["node"] as Node).add_child(n)
		(q["cars"] as Array).append(n)
		var sz: Vector3 = VehicleCatalog.build(String(rec["model"]))["size"]
		(q["col"] as StaticCollider).add_box(kit.xf * Transform3D(Basis(Vector3.UP, float(e2["yaw"])), (e2["pos"] as Vector3) + Vector3(0, sz.y * 0.5, 0)), sz)
	if q["sign"] != null:
		var lt := OwnCity.lot(k)
		(q["sign"] as Label3D).text = _left(lt)
		if not OwnCity.ready(lt) and _stage(lt) != int(q["stage"]):
			_want[k] = true

static func _left(q: Dictionary) -> String:
	var m := int(ceilf(float(q["left"]) * 60.0))
	return Lang.t("Готово через %d ч %02d мин") % [m / 60, m % 60]

static func _stage(q: Dictionary) -> int:
	return int((1.0 - float(q["left"]) / maxf(float(q["all"]), 0.01)) * 5.0)

func frame(ij: Vector2i) -> Transform3D:
	var c: Dictionary = gen.cells.get(CityGround.world_ij(ij.x, ij.y), {})
	var f := gen._street_side(c) if not c.is_empty() else Vector2(0, 1)
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), CityGround.centre(ij.x, ij.y) + Vector3(0, 0.15, 0))

func _put(k: String, q: Dictionary, ij: Vector2i) -> void:
	var col := world.builder.new_collider(self)
	var kit := BuildKit.new(frame(ij), col)
	var got := {"kit": kit, "col": col, "ped": [], "lamps": false, "on": false, "spin": [], "sign": null, "stage": 0, "node": null, "cars": []}
	var l := int(q["l"])
	if not OwnCity.ready(q):
		got["stage"] = _stage(q)
		_site(kit, q, got)
	else:
		match String(q["k"]):
			"school": _school(kit, l)
			"power": _power(kit, l, got)
			"sport": _stadium(kit, l)
			"station": _station(kit, l, k)
			"park": _park(kit, l, ij)
			"fire": _fire(kit)
			"clinic": _yard(kit, "ambulance", 2, "Больница")
			"police": _yard(kit, "police", 2, "Полиция")
			"works": _works(kit)
			"tower", "flats": _court(kit, l)
			"hotel": _pool(kit)
	for i in kit.points.size():
		kit.points[i]["id"] = "own_%s_%s" % [k, kit.points[i]["id"]]
		var pt: Dictionary = kit.points[i]
		world.life.add_point(pt["id"], pt["pos"], float(pt["r"]), pt["text"], pt["act"], pt["on"])
	for lm: OmniLight3D in kit.lamps:
		lm.visible = false
	var n := kit.finish()
	n.transform = kit.xf
	add_child(n)
	got["node"] = n
	kits[k] = got

const CONC := Color(0.72, 0.72, 0.7)
const YELLOW := Color(0.95, 0.72, 0.12)

func _site(k: BuildKit, q: Dictionary, got: Dictionary) -> void:
	k.flat(Rect2(-46, -46, 92, 92), 0.05, Color(0.5, 0.42, 0.32), "matte", 0.05)
	for s: float in [-1.0, 1.0]:                 # the fence, with a gate to the street
		k.box(Vector3(-48, 0, s * 48.0 - 0.08), Vector3(48.0 if s < 0.0 else -8.0, 2.0, s * 48.0 + 0.08), Color(0.3, 0.55, 0.75))
		k.box(Vector3(s * 48.0 - 0.08, 0, -48), Vector3(s * 48.0 + 0.08, 2.0, 48), Color(0.3, 0.55, 0.75))
	k.box(Vector3(8, 0, 47.92), Vector3(48, 2.0, 48.08), Color(0.3, 0.55, 0.75))
	var tall := String(q["k"]) in ["tower", "sky", "office", "flats", "hotel"]
	var st := int(got["stage"])
	var fl := (st + 1) * (4 if tall else 1)
	var hh := 3.4
	for f in fl:                                 # the frame grows floor by floor
		k.box(Vector3(-20, f * hh, -18), Vector3(20, f * hh + 0.3, 18), CONC, f < 3)
		for x: float in [-19.0, -6.5, 6.5, 19.0]:
			for z: float in [-17.0, 0.0, 17.0]:
				k.box(Vector3(x - 0.35, f * hh + 0.3, z - 0.35), Vector3(x + 0.35, (f + 1) * hh, z + 0.35), CONC, f == 0)
	var top := maxf(fl * hh + 16.0, 34.0)        # the crane
	for s2: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.beam(Vector3(30 + s2.x, 0, -8 + s2.y), Vector3(30 + s2.x, top, -8 + s2.y), 0.22, YELLOW, "matte")
	for y in range(3, int(top), 5):
		k.beam(Vector3(29, y, -9), Vector3(31, y + 4.0, -7), 0.12, YELLOW, "matte")
	k.box(Vector3(28.6, 0, -9.4), Vector3(31.4, 1.0, -6.6), CONC)
	k.beam(Vector3(44, top, -8), Vector3(-22, top, -8), 0.9, YELLOW, "matte")
	k.box(Vector3(38, top - 2.4, -9.2), Vector3(43, top - 0.4, -6.8), CONC, false)
	k.beam(Vector3(-8, top, -8), Vector3(-8, fl * hh + 3.0, -8), 0.08, Color(0.1, 0.1, 0.1))
	k.box(Vector3(-10, fl * hh + 1.8, -9), Vector3(-6, fl * hh + 3.0, -7), Color(0.6, 0.4, 0.25), false)
	for i in 3:
		k.box(Vector3(-40 + i * 9.0, 0, 34), Vector3(-34 + i * 9.0, 2.6, 37), [Color(0.85, 0.85, 0.82), Color(0.2, 0.45, 0.65), Color(0.85, 0.85, 0.82)][i])
	k.box(Vector3(10, 1.2, 48.1), Vector3(24, 5.4, 48.3), Color(0.95, 0.96, 0.98), false)
	k.text(String(OwnCity.KINDS[q["k"]]["name"]), Vector3(17, 4.4, 48.34), 0.95, Color(0.1, 0.25, 0.4), 0.0, 170.0, false, 13.0)
	k.text(OwnCity.title(), Vector3(17, 3.3, 48.34), 0.6, Color(0.3, 0.3, 0.35), 0.0, 130.0, false, 13.0)
	got["sign"] = k.text(_left(q), Vector3(17, 2.2, 48.34), 0.6, Color(0.75, 0.25, 0.1), 0.0, 130.0)
	k.car(Vector3(-28, 0.3, 18), 0.6, {"model": "digger", "color": "f2b21a"})
	k.person(Vector3(2, 0.1, 30), 0.4, "idle", "worker", "w1")
	k.person(Vector3(-16, 0.1, 26), 2.0, "idle", "worker", "w2")
	k.person(Vector3(12, 0.1, 24), -1.0, "idle", "worker", "w3")
	k.lamp(Vector3(0, 9, 30), 34.0, 1.6, Color(1.0, 0.93, 0.8))

func _court(k: BuildKit, l: int) -> void:
	var y := 0.05
	k.flat(Rect2(-9, 6, 18, 13), y, Color(0.75, 0.55, 0.35), "matte", 0.05)           # a playground in the middle
	k.beam(Vector3(-6, 0, 9), Vector3(-6, 2.6, 12), 0.1, Color(0.85, 0.25, 0.2))
	k.beam(Vector3(-6, 0, 15), Vector3(-6, 2.6, 12), 0.1, Color(0.85, 0.25, 0.2))
	k.beam(Vector3(-1, 0, 9), Vector3(-1, 2.6, 12), 0.1, Color(0.85, 0.25, 0.2))
	k.beam(Vector3(-1, 0, 15), Vector3(-1, 2.6, 12), 0.1, Color(0.85, 0.25, 0.2))
	k.beam(Vector3(-6, 2.6, 12), Vector3(-1, 2.6, 12), 0.1, Color(0.85, 0.25, 0.2))
	for x: float in [-4.6, -2.4]:
		k.beam(Vector3(x, 2.6, 12), Vector3(x, 0.6, 12.2), 0.03, Color(0.2, 0.2, 0.2))
		k.box(Vector3(x - 0.3, 0.55, 12.0), Vector3(x + 0.3, 0.62, 12.4), Color(0.2, 0.3, 0.7), false)
	k.box(Vector3(3, 0, 9), Vector3(7, 0.35, 13), Color(0.9, 0.82, 0.6))
	for i in l + 1:
		k.box(Vector3(-8 + i * 5.0, 0, 20.2), Vector3(-6 + i * 5.0, 0.45, 20.8), Color(0.5, 0.35, 0.22))
	k.person(Vector3(-3, 0.1, 17), PI, "idle", "guest", "c1")
	k.person(Vector3(5, 0.1, 15.5), PI, "idle", "guest", "c2")

func _school(k: BuildKit, l: int) -> void:
	k.text("Школа", Vector3(0, 6.2, 37.7), 1.8, Color(0.15, 0.2, 0.35), 0.0, 200.0)
	k.flat(Rect2(-36, -44, 40, 34), 0.06, Color(0.62, 0.28, 0.2), "matte", 0.05)       # running track and field
	k.flat(Rect2(-31, -40, 30, 26), 0.09, Color(0.25, 0.5, 0.24), "matte", 0.05)
	k.flat(Rect2(12, -42, 26, 15), 0.06, Color(0.2, 0.42, 0.62), "matte", 0.05)        # basketball
	for s: float in [-1.0, 1.0]:
		var x := 25.0 + s * 12.4
		k.beam(Vector3(x, 0, -34.5), Vector3(x, 3.6, -34.5), 0.16, Color(0.3, 0.3, 0.33), "metal")
		k.box(Vector3(x - s * 0.9 - 0.05, 2.8, -35.4), Vector3(x - s * 0.9 + 0.05, 3.9, -33.6), Color.WHITE)
	k.beam(Vector3(26, 0, 44), Vector3(26, 9.0, 44), 0.12, Color(0.85, 0.85, 0.88), "metal")
	k.box(Vector3(26.1, 7.4, 43.97), Vector3(28.8, 8.9, 44.03), UIStyle.ACCENT2, false)
	for i in l + 2:
		k.person(Vector3(-26 + i * 7.0, 0.15, -30 + (i % 2) * 8.0), i * 1.3, ["idle", "walk"][0], "guest", "s%d" % i)
	k.person(Vector3(3, 0.1, 42), 0.0, "idle", "office", "t")
	k.lamp(Vector3(0, 5.5, 41), 18.0, 1.4, Color(1, 0.95, 0.85))

func _power(k: BuildKit, l: int, got: Dictionary) -> void:
	for i in l + 1:                              # wind turbines
		var x := -34.0 + i * 24.0
		var hh := 46.0
		k.cyl(Vector3(x, 0, -28), Vector3(x, hh, -28), 1.1, Color(0.94, 0.95, 0.96), "matte", 10, true)
		k.box(Vector3(x - 1.1, hh - 0.9, -31), Vector3(x + 1.1, hh + 1.1, -25), Color(0.94, 0.95, 0.96), false)
		var b := MeshBuilder.new()
		b.col = Color(0.97, 0.97, 0.98)
		for a in 3:
			var dir := Vector3(cos(TAU * a / 3.0), sin(TAU * a / 3.0), 0)
			var side := Vector3(-dir.y, dir.x, 0)
			b.add_quad(dir * 1.0 - side * 1.1, dir * 1.0 + side * 1.1, dir * 21.0 + side * 0.25, dir * 21.0 - side * 0.25, Vector3(0, 0, 1))
			b.add_quad(dir * 1.0 + side * 1.1, dir * 1.0 - side * 1.1, dir * 21.0 - side * 0.25, dir * 21.0 + side * 0.25, Vector3(0, 0, -1))
		(got["spin"] as Array).append([k.part(b, Vector3(x, hh, -24.6)), 1.1 + 0.15 * i])
	for r in 4:                                  # solar panels
		for c in 5:
			var p := Vector3(-34 + c * 13.0, 1.2, -8 + r * 8.0)
			k.box_t(Transform3D(Basis(Vector3.RIGHT, 0.45), p), Vector3(11.0, 0.12, 4.2), Color(0.08, 0.14, 0.34), false, "gloss")
			k.beam(p + Vector3(0, -1.2, 0), p, 0.2, Color(0.6, 0.6, 0.62), "metal")
	k.box(Vector3(30, 0, 8), Vector3(44, 5.0, 26), Color(0.82, 0.84, 0.86))              # the transformer house
	k.box(Vector3(30.0, 5.0, 8), Vector3(44, 5.4, 26), Color(0.25, 0.3, 0.36), false)
	k.text("⚡", Vector3(37, 3.2, 26.1), 1.8, YELLOW, 0.0, 120.0)
	k.text("Энергостанция", Vector3(0, 3.4, 45.4), 1.1, Color(0.95, 0.96, 0.98), 0.0, 160.0)
	k.box(Vector3(-9, 2.4, 45.1), Vector3(9, 4.4, 45.3), Color(0.12, 0.2, 0.32), false)
	for sx: float in [-8.0, 8.0]:
		k.beam(Vector3(sx, 0, 45.2), Vector3(sx, 2.6, 45.2), 0.2, Color(0.3, 0.3, 0.33), "metal")
	k.person(Vector3(24, 0.1, 30), 0.0, "idle", "worker", "p1")
	k.lamp(Vector3(37, 5.0, 29), 18.0, 1.4, Color(1, 0.95, 0.85))

func _stadium(k: BuildKit, l: int) -> void:
	k.flat(Rect2(-30, -19, 60, 38), 0.08, Color(0.2, 0.52, 0.22), "matte", 0.05)
	for i in 6:
		k.flat(Rect2(-30 + i * 10.0, -19, 5, 38), 0.1, Color(0.24, 0.58, 0.26), "matte", 0.03)
	for q: Rect2 in [Rect2(-29, -18, 58, 0.25), Rect2(-29, 17.75, 58, 0.25), Rect2(-29, -18, 0.25, 36), Rect2(28.75, -18, 0.25, 36), Rect2(-0.12, -18, 0.25, 36)]:
		k.paint(q, 0.125, Color.WHITE)
	var rows := 5 + l * 2
	for r in rows:                               # the stands, with a way in from the street
		var y0 := 0.8 + r * 0.8
		var g := 22.0 + r * 1.5
		var c := Color(0.2, 0.35, 0.7) if r % 2 == 0 else Color(0.86, 0.87, 0.9)
		var ex := 33.0 + r * 1.5
		if g > 46.0 or ex > 48.0:
			break
		k.box(Vector3(-ex, 0, -g - 1.5), Vector3(ex, y0, -g), c)
		k.box(Vector3(-ex, 0, g), Vector3(-5, y0, g + 1.5), c)
		k.box(Vector3(5, 0, g), Vector3(ex, y0, g + 1.5), c)
		k.box(Vector3(-ex - 1.5, 0, -g - 1.5), Vector3(-ex, y0, g + 1.5), c)
		k.box(Vector3(ex, 0, -g - 1.5), Vector3(ex + 1.5, y0, g + 1.5), c)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var m := Vector3(s.x * 50.0, 0, s.y * 47.0)
		k.cyl(m, m + Vector3(0, 30, 0), 0.5, Color(0.7, 0.72, 0.75), "metal", 8, true)
		k.box(m + Vector3(-3, 29, -0.5), m + Vector3(3, 33, 0.5), Color(0.2, 0.2, 0.23), false)
		k.glow(m + Vector3(-2.7, 29.4, -0.55 if s.y > 0.0 else 0.5), m + Vector3(2.7, 32.6, -0.5 if s.y > 0.0 else 0.55), Color(1.0, 0.98, 0.9))
	k.box(Vector3(-13, 5.2, 45.0), Vector3(13, 8.4, 45.6), Color(0.1, 0.12, 0.2), false)
	for sx: float in [-12.5, 12.5]:
		k.box(Vector3(sx - 0.4, 0, 45.0), Vector3(sx + 0.4, 5.4, 45.6), Color(0.1, 0.12, 0.2))
	k.text("Стадион «%s»" % OwnCity.title(), Vector3(0, 6.8, 45.66), 1.6, Color.WHITE, 0.0, 260.0, true, 24.0)
	for i2 in 5:
		k.person(Vector3(-16 + i2 * 8.0, 0.15, -9 + (i2 * 7) % 17), i2 * 1.9, "idle", "guest", "f%d" % i2)
	k.lamp(Vector3(0, 16, 0), 46.0, 2.2, Color(1, 0.98, 0.92))
	k.point("match", Vector3(0, 0, 40), 4.0, func() -> String: return "Билет на матч — $%d" % 60, _match)

func _match() -> void:
	if not Game.spend(60, "Билет на матч"):
		world.hud.notify("Не хватает денег")
		return
	var a := randi() % 4
	var b := randi() % 4
	Game.skip_hours(2.0)
	Progress.add_xp(25)
	world.hud.notify("Матч окончен: «%s» — гости %d : %d" % [OwnCity.title(), a, b], 5.0)

func _station(k: BuildKit, l: int, key: String) -> void:
	for i in l + 1:                              # platforms with roofs
		var z := -14.0 + i * 13.0
		k.box(Vector3(-32, 0, z - 1.8), Vector3(32, 0.18, z + 1.8), Color(0.7, 0.7, 0.68))
		k.box(Vector3(-30, 3.6, z - 2.6), Vector3(30, 3.8, z + 2.6), Color(0.3, 0.62, 0.72), false, "gloss")
		for x: float in [-26.0, -9.0, 9.0, 26.0]:
			k.beam(Vector3(x, 0.18, z), Vector3(x, 3.6, z), 0.22, Color(0.85, 0.87, 0.9), "metal")
		for x2: float in [-18.0, 0.0, 18.0]:
			k.box(Vector3(x2 - 1.4, 0.18, z - 0.25), Vector3(x2 + 1.4, 0.65, z + 0.25), Color(0.5, 0.35, 0.22))
		k.flat(Rect2(-38, z + 2.6, 76, 7.8), 0.04, Color(0.25, 0.25, 0.27), "matte", 0.04)
		if i < int(OwnCity.st()["buses"]):
			k.car(Vector3(-12 + i * 9.0, 0.3, z + 6.4), PI * 0.5, {"model": "ebus", "color": "1f9eb8", "color2": "f2f5fa"})
		k.person(Vector3(-14 + i * 11.0, 0.2, z), 0.0, "idle", "guest", "b%d" % i)
	k.text("Транспортный узел", Vector3(0, 5.2, -25.8), 1.5, Color.WHITE, 0.0, 200.0, true)
	k.lamp(Vector3(0, 4.5, 0), 26.0, 1.5, Color(1, 0.96, 0.88))
	k.point("ride", Vector3(0, 0.2, -14), 5.0, func() -> String: return "Автобусы города: куда поедем?", _ride.bind(key))

## to another station by the city's bus
func _ride(from: String) -> void:
	var items := []
	if int(OwnCity.st()["buses"]) <= 0:
		world.hud.notify("Автобусов ещё нет: купите их в плане города.")
		return
	for k: String in OwnCity.st()["lots"]:
		var q := OwnCity.lot(k)
		if k == from or not OwnCity.ready(q) or String(q["k"]) != "station":
			continue
		var ij := OwnCity.lot_ij(k)
		var to := frame(ij) * Vector3(4, 0.4, -14)
		items.append({"text": "%s, квартал %d-%d" % [Lang.t(OwnCity.zone_name(OwnCity.zone_of(ij.x, ij.y))), ij.x + 1, ij.y + 1], "act": func() -> void:
			world.hud.close_menu()
			_go(to)})
	items.append({"text": "Пристань", "act": func() -> void:
		world.hud.close_menu()
		_go(pier())})
	world.hud.open_menu("Куда поедем? Билет $%d" % int(OwnCity.st()["fare"]), items)

func _go(to: Vector3) -> void:
	Game.skip_hours(0.15)
	world.fade_teleport(to, world.player.yaw)
	Progress.count("city_rides")

func _park(k: BuildKit, l: int, ij: Vector2i) -> void:
	if l >= 2:
		k.flat(Rect2(-38, 14, 22, 20), 0.05, Color(0.75, 0.6, 0.4), "matte", 0.05)
		k.box(Vector3(-36, 0, 16), Vector3(-31, 2.8, 20), Color(0.95, 0.6, 0.3))
		k.box(Vector3(-36.5, 2.8, 15.5), Vector3(-30.5, 3.0, 20.8), Color(0.98, 0.95, 0.9), false)
		k.text("Мороженое", Vector3(-33.5, 2.4, 20.06), 0.55, Color.WHITE, 0.0, 60.0)
		k.point("ice", Vector3(-33.5, 0, 22), 2.6, func() -> String: return "Мороженое — $%d" % 6, func() -> void:
			if Game.spend(6, "Мороженое"):
				Game.set_health(minf(Game.health + 25.0, Game.max_health), Game.armor)
				world.hud.notify("Вкусно! Здоровье восстановлено."))
	if l >= 3:                                   # a pavilion on columns
		for a in 8:
			var p := Vector3(cos(TAU * a / 8.0) * 5.0 + 27.0, 0, sin(TAU * a / 8.0) * 5.0 + 24.0)
			k.cyl(p, p + Vector3(0, 4.2, 0), 0.3, Color(0.95, 0.94, 0.9), "matte", 8, true)
		k.cyl(Vector3(27, 4.2, 24), Vector3(27, 4.8, 24), 6.0, Color(0.95, 0.94, 0.9), "matte", 16)
		k.ball(Vector3(27, 4.8, 24), Vector3(5.2, 2.6, 5.2), Color(0.35, 0.6, 0.55))
	for i in l + 1:
		var a2 := TAU * (i + ij.x * 0.3) / (l + 1)
		k.person(Vector3(cos(a2) * 15.0, 0.1, sin(a2) * 15.0), a2, "idle", "guest", "g%d" % i)

func _fire(k: BuildKit) -> void:
	k.text("Пожарная часть", Vector3(0, 5.6, -5.7), 1.2, Color.WHITE, 0.0, 180.0)
	for i in 3:
		k.box(Vector3(-15 + i * 10.0, 0, -5.98), Vector3(-7 + i * 10.0, 4.4, -5.84), Color(0.9, 0.9, 0.9), false)
	k.flat(Rect2(-20, -5, 40, 50), 0.04, Color(0.42, 0.42, 0.43), "matte", 0.04)
	k.car(Vector3(-11, 0.3, 4), 0.0, {"model": "fire", "color": "c1121f", "color2": "f2f2f2"})
	k.car(Vector3(0, 0.3, 4), 0.0, {"model": "ladder", "color": "c1121f", "color2": "f2f2f2"})
	k.person(Vector3(9, 0.1, 4), 0.0, "idle", "worker", "f1")
	k.lamp(Vector3(0, 5.5, 0), 20.0, 1.4, Color(1, 0.95, 0.85))

func _yard(k: BuildKit, model: String, n: int, _name: String) -> void:
	k.flat(Rect2(-40, -44, 80, 26), 0.04, Color(0.42, 0.42, 0.43), "matte", 0.04)
	for i in 8:
		k.paint(Rect2(-36 + i * 9.0, -42, 0.15, 11), 0.085, Color.WHITE)
	for i2 in n:
		k.car(Vector3(-31.5 + i2 * 9.0, 0.3, -36.5), 0.0, {"model": model})
	k.lamp(Vector3(0, 6, -28), 26.0, 1.3, Color(1, 0.96, 0.9))

func _works(k: BuildKit) -> void:
	k.text("Технопарк", Vector3(-20, 8.0, 40.0), 1.3, Color(0.2, 0.3, 0.45), 0.0, 180.0)
	for i in 3:
		k.box(Vector3(6 + i * 13.0, 0, 20), Vector3(16 + i * 13.0, 3.0, 23), [Color(0.2, 0.45, 0.65), Color(0.8, 0.45, 0.2), Color(0.35, 0.55, 0.35)][i])
	k.car(Vector3(20, 0.3, 32), PI * 0.5, {"model": "hauler"})
	k.person(Vector3(8, 0.1, 30), 1.0, "idle", "worker", "k1")
	k.person(Vector3(30, 0.1, 27), 2.0, "idle", "worker", "k2")

func _pool(k: BuildKit) -> void:
	k.flat(Rect2(-24, -34, 48, 26), 0.05, Color(0.88, 0.84, 0.76), "matte", 0.05)
	k.box(Vector3(-16, 0, -28), Vector3(12, 0.25, -14), Color(0.92, 0.93, 0.94), false)
	k.flat(Rect2(-15.3, -27.3, 26.6, 12.6), 0.3, Color(0.2, 0.68, 0.85), "gloss", 0.04)
	for i in 5:
		k.box(Vector3(-19 + i * 8.0, 0.2, -12.4), Vector3(-18.2 + i * 8.0, 0.4, -10.4), Color.WHITE, false)
	k.person(Vector3(17, 0.1, -20), 1.0, "idle", "beach", "h1")
	k.person(Vector3(-20, 0.1, -20), -1.0, "idle", "beach", "h2")

# ------------------------------------------------------------------ the entrance and the pier
func pier() -> Vector3:
	var q := IsleBuild.pier(gen, OwnCity.ID)
	var p: Vector2 = (q["p"] as Vector2) - (q["d"] as Vector2) * 18.0
	return Vector3(p.x, gen.height_at(p.x, p.y) + 0.4, p.y)

func _entrance(here: bool) -> void:
	if here == not _gate.is_empty():
		if here:
			(_gate["label"] as Label3D).text = OwnCity.title()
		return
	if not here:
		for id: String in ["own_gate", "own_boat"]:
			world.life.remove_point(id)
		(_gate["col"] as StaticCollider).free_all()
		world.builder.colliders.erase(_gate["col"])
		(_gate["node"] as Node).queue_free()
		_gate = {}
		return
	var c := Vector3((OwnCity.I0 + OwnCity.GATE.x) * WorldGen.GRID, WorldGen.CITY_Y, (OwnCity.J0 + OwnCity.GATE.y) * WorldGen.GRID + 46.0)
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), c), col)
	var white := Color(0.95, 0.96, 0.98)
	for s: float in [-1.0, 1.0]:                 # an arch over the road
		k.box(Vector3(s * 9.5 - 0.7, 0, -0.7), Vector3(s * 9.5 + 0.7, 9.0, 0.7), white)
	k.box(Vector3(-11, 8.2, -0.9), Vector3(11, 11.0, 0.9), Color(0.08, 0.3, 0.42), false)
	var lb := k.text(OwnCity.title(), Vector3(0, 9.6, 0.96), 1.7, Color.WHITE, 0.0, 300.0, true, 20.0)
	k.text("Счастливого пути!", Vector3(0, 9.6, -0.96), 1.2, Color.WHITE, PI, 200.0, true, 20.0)
	k.box(Vector3(15, 0, 3), Vector3(21, 3.4, 3.5), Color(0.12, 0.16, 0.24))              # the plan of the city
	k.text("План города", Vector3(18, 2.8, 3.56), 0.6, Color(0.4, 0.9, 1.0), 0.0, 90.0, true)
	for x in 6:
		for z in 3:
			k.glow(Vector3(15.7 + x * 0.8, 0.8 + z * 0.55, 3.52), Vector3(16.3 + x * 0.8, 1.2 + z * 0.55, 3.56), [Color(0.3, 0.8, 0.5), Color(0.9, 0.7, 0.3), Color(0.35, 0.6, 0.95)][(x + z) % 3])
	k.lamp(Vector3(18, 4.4, 6), 12.0, 1.5, Color(0.8, 0.95, 1.0))
	var n := k.finish()
	n.position = c
	add_child(n)
	for l: OmniLight3D in k.lamps:
		l.visible = true
	_gate = {"node": n, "col": col, "label": lb}
	world.life.add_point("own_gate", c + Vector3(18, 0, 5), 3.5, "План города", func() -> void: open_plan())
	world.life.add_point("own_boat", pier(), 6.0, "Катер на другие острова", func() -> void: FirmTravel.menu("boat", OwnCity.ID))

func open_plan() -> void:
	world.hud.open_city()

## "" when one can leave for the island now
func can_travel() -> String:
	if world.is_there(OwnCity.ID):
		return "Вы уже на острове."
	if world.missions.active != null or world.jobs.active() or Game.wanted > 0 or world.player.vehicle != null or world.interactions.inside != null or world.player.ride != null or world.player.train_car != null:
		return "Сейчас нельзя: закончите дела и выйдите на улицу."
	return ""

func travel() -> String:
	var e := can_travel()
	if e != "":
		return e
	if not Game.spend(180, "Катер на остров"):
		return "Нужно $%s." % "180"
	FirmTravel.go(pier(), 0.6, "Катер прибыл на остров Надежды")
	return ""

# ------------------------------------------------------------------ the city's buses in the streets
func _route() -> Dictionary:
	if _way_rev == OwnCity.shape:
		return way
	_way_rev = OwnCity.shape
	var stops := []
	for k: String in OwnCity.st()["lots"]:
		var q := OwnCity.lot(k)
		if OwnCity.ready(q) and String(q["k"]) == "station":
			var ij := OwnCity.lot_ij(k)
			for r: String in OwnCity.around(ij.x, ij.y):
				if OwnCity.has_road(r) and OwnCity.linked(ij.x, ij.y) and not int(CityGround.edge[r]) in stops:
					stops.append(int(CityGround.edge[r]))
					break
	if stops.is_empty():
		way = {}
		return way
	var g := gen
	var more := []
	for r2: String in OwnCity.st()["roads"]:          # and the street that is farthest off, if one gets back from it
		var e: int = CityGround.edge[r2]
		if not e in stops:
			more.append([g.nodes[g.edges[e]["a"]].distance_to(g.nodes[g.edges[stops[0]]["a"]]), e])
	more.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	way = {}
	for q2: Array in more.slice(0, 14):
		way = _loop(stops + [q2[1]])
		if not way.is_empty():
			return way
	way = _loop(stops)
	return way

func _loop(stops: Array) -> Dictionary:
	var g := gen
	if stops.size() < 2:
		return {}
	var a0: int = g.edges[stops[0]]["a"]
	var es := [stops[0]]
	var fr := [a0]
	var at := {0: 0}
	var cur := g.edge_other(stops[0], a0)
	var prev := a0
	for i in range(1, stops.size() + 1):
		var last := i == stops.size()
		var e: int = stops[0] if last else stops[i]
		var ways := [int(g.edges[e]["a"]), int(g.edges[e]["b"])] if not last else [a0]
		var best := PackedInt64Array()
		var bl := 1e12
		for n: int in ways:
			var l := Transit._go(cur, n, prev)
			if l.is_empty() or l.size() > 1 and l[l.size() - 2] == g.edge_other(e, n):
				continue
			var ln := Transit._length(l) if l.size() > 1 else 0.0
			if ln < bl:
				bl = ln
				best = l
		if best.is_empty():
			return {}
		for k in best.size() - 1:
			var x := Transit.edge_between(best[k], best[k + 1])
			if x < 0 or x == int(es.back()):
				return {}                    # (a blind alley: no bus can turn there)
			es.append(x)
			fr.append(int(best[k]))
		if last:
			break
		if e == int(es.back()):
			return {}
		at[es.size()] = i
		es.append(e)
		fr.append(int(best[best.size() - 1]))
		prev = int(best[best.size() - 1])
		cur = g.edge_other(e, prev)
	if es.size() < 3 or int(es.back()) == int(es[0]):
		return {}
	var tt := PackedFloat32Array()
	var s := 0.0
	for e2: int in es:
		tt.append(s / Transit.VS)
		s += float(g.edges[e2]["len"])
	return {"edges": es, "from": fr, "at": at, "tt": tt, "len": s, "time": s / Transit.VS}

func _run_buses() -> void:
	buses = buses.filter(func(c: Dictionary) -> bool:
		return is_instance_valid(c["v"]) and c.has("plan") and c["plan"] == way and world.traffic.cars.has(c))
	var n := mini(int(OwnCity.st()["buses"]), 6)
	var w := _route()
	if w.is_empty() or n <= 0 or buses.size() >= n or world.traffic.closed:
		return
	var cam := get_viewport().get_camera_3d()
	for i in n:
		var t := fposmod(_clock + float(w["time"]) * i / n, float(w["time"]))
		var tt: PackedFloat32Array = w["tt"]
		var k := clampi(tt.bsearch(t, false) - 1, 0, tt.size() - 1)
		var c := world.streets.place_car(w, k, (t - tt[k]) * Transit.VS, cam, "ebus", Color(0.12, 0.62, 0.72), Color(0.95, 0.96, 0.98))
		if not c.is_empty():
			c["mybus"] = true
			world.streets._dress(c["v"], str(i + 1), OwnCity.title())
			buses.append(c)
			return
