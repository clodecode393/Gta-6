class_name FirmBuild
extends RefCounted
## Puts up the buildings of the enterprises (Firm): every part that was bought is to be seen and used. Besides the meshes
## it leaves a net of paths, places where visitors stay and where the staff stands (FirmGuests lets them walk about).
## The buildings of the open air (parks, power, airstrips, marinas) are in FirmYard.

const FY := 0.12
const WHITE := Color(0.95, 0.95, 0.93)
const STEEL := Color(0.62, 0.64, 0.67)
const DARK := Color(0.1, 0.1, 0.12)
const WOOD := Color(0.52, 0.38, 0.25)
const WATER := Color(0.12, 0.55, 0.68, 0.62)

var kit: BuildKit
var b: Dictionary
var p: Dictionary
var own: bool
var id: String
var kind: String
var w: float
var d: float
var hw: float
var hd: float
var wall: Color
var acc: Color
var light: Color
var sea: bool                     # on an island: palms instead of trees
var nav := AStar3D.new()
var spots: Array = []             # {p, yaw, anim, n (node), t (seconds), k}
var staff: Array = []             # {pos, yaw, anim, role, key}
var cars: Array = []              # {key, pos, yaw, rec, far}
var props := {}                   # prop mesh -> [Transform3D]
var info := {}
var rng := RandomNumberGenerator.new()

static func build(k: BuildKit, rec: Dictionary, place: Dictionary, own_: bool, id_: String) -> Dictionary:
	var f: FirmBuild
	match String(rec["kind"]):
		"park", "power", "pad", "strip", "marina": f = Late.of("FirmYard").new()
		"auction", "lab", "workshop", "aqua", "garden", "uni", "film", "tv", "fashion", "tech": f = Late.of("FirmMore").new()
		"port", "yacht": f = Late.of("FirmSea").new()
		"tower": f = Late.of("FirmTower").new()
		"hub": f = Late.of("FirmHub").new()
		"station": f = Late.of("FirmStation").new()
		_: f = FirmBuild.new()
	f.kit = k
	f.b = rec
	f.p = place
	f.own = own_
	f.id = id_
	f.kind = rec["kind"]
	f.w = place["w"]
	f.d = place["d"]
	f.hw = f.w * 0.5
	f.hd = f.d * 0.5
	f.wall = Color(String(rec["look"]["wall"]))
	f.acc = Color(String(rec["look"]["accent"]))
	f.light = Color(String(rec["look"]["light"]))
	f.sea = PrivateIsles.is_site(id_)
	f.rng.seed = hash(id_)
	f.make()
	f.ribbons()
	f._props()
	f.info["nav"] = f.nav
	f.info["spots"] = f.spots
	f.info["staff"] = f.staff
	f.info["cars"] = f.cars
	return f.info

func n(part: String) -> int:
	return Firm.part(b, part)

func has(part: String) -> bool:
	return Firm.part(b, part) > 0

func make() -> void:
	match kind:
		"hotel": _hotel()
		"mall": _mall()
		"museum": _museum()
		"cafe": _cafe()
		"spa": _spa()
		"villas": _villas()
		"beach": _beach()

# ------------------------------------------------------------------ paths, people
func node(q: Vector3) -> int:
	var i := nav.get_point_count()
	nav.add_point(i, q)
	return i

func link(a: int, c: int) -> void:
	nav.connect_points(a, c)

## several points one after the other, each joined with the one before; gives the last
func chain(from: int, list: Array) -> int:
	for q: Vector3 in list:
		var i := node(q)
		if from >= 0:
			link(from, i)
		from = i
	return from

## the street: visitors come from here and go away here
func street() -> int:
	var i := node(Vector3(0, 0.05, hd - 2.0))
	for sd: float in [-1.0, 1.0]:
		link(i, node(Vector3(sd * minf(hw + 2.0, 40.0), 0.05, hd + minf(1.4, float(p["apron"]) - 0.6))))
	info["gate"] = i
	return i

func spot(q: Vector3, yaw: float, anim: String, at: int, k := "", t := 0.0) -> void:
	spots.append({"p": q, "yaw": yaw, "anim": anim, "n": at, "k": k, "t": t})

func man(q: Vector3, yaw: float, anim: String, role: String) -> void:
	if not own:
		return
	if int((b["staff"] as Dictionary).get(role, 0)) > staff.filter(func(e: Dictionary) -> bool: return e["r"] == role).size():
		staff.append({"pos": q, "yaw": yaw, "anim": anim, "role": {"cook": "cleaner", "barman": "barista", "waiter": "barista", "guard": "guard", "clean": "cleaner", "maid": "cleaner", "oper": "worker", "tech": "mech", "master": "cleaner",
			"mech": "mech", "sci": "lab", "garden": "gardener", "zoo": "gardener", "actor": "show", "artist": "show", "model": "show", "prog": "plain", "tailor": "plain"}.get(role, "seller"),
			"r": role, "key": "%s%d" % [role, staff.size()]})

func act(pid: String, q: Vector3, r: float, text: Variant, cb: Callable) -> void:
	kit.point(pid, q, r, text, cb)

## the owner's place: management in the phone, changes in the drawing office
func office(q: Vector3) -> void:
	if own:
		var i := id
		act("office", q, 2.2, "Управлять: «%s»" % b["name"], func() -> void: GameWorld.instance.hud.open_phone("firm", "site_" + i))
		act("plan", q + Vector3(1.6, 0, 0), 1.0, "Перестроить и украсить", func() -> void: BuildPanel.open(GameWorld.instance, i, Land.kind_of(i)))

static func treat(cost: int, heal: float, text: String, emote := "", secs := 3.0) -> void:
	var wd := GameWorld.instance
	if cost > 0 and not Game.spend(cost, text):
		wd.hud.notify("Не хватает денег")
		return
	var got := Game.heal(heal)
	if emote != "":
		wd.player.play_emote(emote, secs)
	wd.hud.notify(text + (": +%d здоровья" % got if got > 0 else ""), 2.5)

## up and down between floors: list [[name, place], …] in the building's frame
func lift(q: Vector3, r: float, list: Array) -> void:
	var f := kit.xf
	act("lift%d" % kit.points.size(), q, r, "Лифт", func() -> void:
		var items := []
		for e: Array in list:
			var to: Vector3 = f * (e[1] as Vector3)
			items.append({"text": e[0], "act": func() -> void:
				var wd := GameWorld.instance
				wd.hud.close_menu()
				Audio.play("ui_click")
				wd.player.velocity = Vector3.ZERO
				wd.player.global_position = to})
		GameWorld.instance.hud.open_menu("Лифт", items))

# ------------------------------------------------------------------ small things
func prop(type: String, q: Vector3, s := 1.0, solid := true) -> void:
	if not props.has(type):
		props[type] = []
	(props[type] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), q))
	if solid and kit.col != null and type in ["palm", "tree"]:
		kit.col.add_box(kit.xf * Transform3D(Basis(), q + Vector3(0, 1.5, 0)), Vector3(0.45, 3.0, 0.45))

func _props() -> void:
	for t: String in props:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropLib.mesh(t)
		mm.instance_count = (props[t] as Array).size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, props[t][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = PropLib.material(t)
		mi.visibility_range_end = 320.0
		kit.root.add_child(mi)

func trees(x0: float, x1: float, z0: float, z1: float, lawn := true) -> void:
	if x1 - x0 < 2.5 or z1 - z0 < 2.5:
		return
	if lawn:
		kit.paint(Rect2(x0, z0, x1 - x0, z1 - z0), 0.07, Color(0.27, 0.44, 0.21))
	var nx := maxi(1, int((x1 - x0) / 8.5))
	var nz := maxi(1, int((z1 - z0) / 8.5))
	for i in nx:
		for j in nz:
			var q := Vector3(lerpf(x0, x1, (i + 0.5) / nx) + rng.randf_range(-1.2, 1.2), 0.0, lerpf(z0, z1, (j + 0.5) / nz) + rng.randf_range(-1.2, 1.2))
			prop("palm" if sea or (i + j) % 3 == 0 else "tree", q, rng.randf_range(0.75, 1.05))
			if (i + j) % 2 == 0:
				prop("bush", q + Vector3(2.4, 0, 1.3), 0.8, false)

const GRASS := Color(0.3, 0.47, 0.23)
const PAVE := Color(0.66, 0.64, 0.6)
const ASPHALT := Color(0.24, 0.245, 0.26)

func yard(tone := GRASS) -> void:
	DealerBuild.ground(kit, p, acc, tone)
	if tone == GRASS:
		kit.paint(Rect2(-7.0, hd - 4.0, 14.0, 4.0 + float(p["apron"])), 0.062, PAVE)

## paved ways over the lawn wherever people walk outside
func ribbons() -> void:
	if not kind in ["hotel", "tower", "park", "museum", "cafe", "spa", "villas", "garden", "uni", "aqua", "auction", "lab", "tv", "fashion", "tech"]:
		return
	var wide := 7.0 if kind == "park" else 4.4
	for i in nav.get_point_ids():
		var a := nav.get_point_position(i)
		if a.y > 0.09 or a.z > hd - 1.0:
			continue
		kit.cyl(Vector3(a.x, 0.05, a.z), Vector3(a.x, 0.071, a.z), wide * 0.5, PAVE, "matte", 14)
		for j in nav.get_point_connections(i):
			if j < i:
				continue
			var e := nav.get_point_position(j)
			if e.z > hd - 1.0:
				continue
			var dir := Vector3(e.x - a.x, 0, e.z - a.z)
			if dir.length() < 0.3 or e.y > 0.09 and e.y > 0.5:
				continue
			kit.box_t(Transform3D(Basis.looking_at(dir), Vector3((a.x + e.x) * 0.5, 0.06, (a.z + e.z) * 0.5)), Vector3(wide, 0.024, dir.length()), PAVE)
			var k := 1.2
			while k < dir.length():
				var q := a + dir.normalized() * k
				kit.box_t(Transform3D(Basis.looking_at(dir), Vector3(q.x, 0.066, q.z)), Vector3(wide, 0.016, 0.06), PAVE.darkened(0.16))
				k += 2.4

func pylon() -> void:
	DealerBuild.pylon(kit, p, String(b["name"]), String(Firm.KINDS[kind]["name"]).to_upper(), acc)

## the name on the front of a building
func board(q: Vector3, wide: float, size := 1.3) -> void:
	var nm := String(b["name"])
	var bw := clampf(nm.length() * size * 0.72 + 1.4, 5.0, wide)
	kit.box(q + Vector3(-bw * 0.5, -size * 0.72, -0.14), q + Vector3(bw * 0.5, size * 0.72, 0), DARK, false, "gloss")
	kit.glow(q + Vector3(-bw * 0.5, -size * 0.72 - 0.09, -0.14), q + Vector3(bw * 0.5, -size * 0.72, 0.03), acc.lerp(Color.WHITE, 0.25))
	kit.text(nm, q + Vector3(0, 0, 0.03), size, light.lerp(Color.WHITE, 0.6), 0.0, 520.0, true, bw - 0.8)

## an upper part of a building with rows of windows on all four sides
func block(x0: float, x1: float, z0: float, z1: float, y0: float, floors: int, fh: float, balcony := false) -> void:
	kit.box(Vector3(x0, y0, z0), Vector3(x1, y0 + floors * fh, z1), wall)
	var win := Color(0.13, 0.18, 0.25)
	for f in floors:
		var y := y0 + f * fh
		var nx := int((x1 - x0) / 3.4)
		var sx := (x1 - x0) / nx
		for i in nx:
			var x := x0 + (i + 0.5) * sx
			for zz: Array in [[z1, 1.0], [z0, -1.0]]:
				var lit := rng.randf() < 0.22
				kit.box(Vector3(x - sx * 0.36, y + 0.55, float(zz[0]) - 0.05 * float(zz[1])), Vector3(x + sx * 0.36, y + fh - 0.55, float(zz[0]) + 0.05 * float(zz[1])), light * 0.72 if lit else win, false, "glow" if lit else "gloss")
			if balcony:
				kit.box(Vector3(x - sx * 0.44, y - 0.05, z1), Vector3(x + sx * 0.44, y + 0.08, z1 + 1.3), wall.darkened(0.12), false)
				kit.pane(Vector3(x - sx * 0.44, y + 0.08, z1 + 1.24), Vector3(x + sx * 0.44, y + 1.05, z1 + 1.3), Color(0.6, 0.78, 0.86, 0.3), false)
		var nz := int((z1 - z0) / 3.6)
		var sz := (z1 - z0) / nz
		for j in nz:
			var z := z0 + (j + 0.5) * sz
			for xx: Array in [[x1, 1.0], [x0, -1.0]]:
				kit.box(Vector3(float(xx[0]) - 0.05 * float(xx[1]), y + 0.55, z - sz * 0.33), Vector3(float(xx[0]) + 0.05 * float(xx[1]), y + fh - 0.55, z + sz * 0.33), win, false, "gloss")
		kit.box(Vector3(x0 - 0.08, y - 0.1, z0 - 0.08), Vector3(x1 + 0.08, y + 0.1, z1 + 0.08), acc if f == 0 else wall.darkened(0.12), false)

## a room: floor, walls with openings, a roof; holes are {"f": front, "b": back, "l": left, "r": right} -> [[from, to, height]]
func shell(r: Rect2, h: float, holes: Dictionary, floor_c: Color, roof := true, glass_front := true) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	kit.flat(r, FY, floor_c.darkened(0.12), "gloss", 0.6)
	var ln := floor_c.darkened(0.26) if floor_c.get_luminance() > 0.2 else floor_c.lightened(0.09)
	var lx := x0 + 2.0
	while lx < x1 - 0.4:
		kit.paint(Rect2(lx, z0, 0.03, z1 - z0), FY + 0.004, ln, "gloss")
		lx += 2.0
	var lz := z0 + 2.0
	while lz < z1 - 0.4:
		kit.paint(Rect2(x0, lz, x1 - x0, 0.03), FY + 0.004, ln, "gloss")
		lz += 2.0
	# skirting and a thin line of the house's colour round the room
	for y: Array in [[FY, FY + 0.14, 0.03, wall.darkened(0.45)], [h - 0.85, h - 0.78, 0.02, acc]]:
		if (holes.get("b", []) as Array).is_empty() or float(y[0]) > 3.8:
			kit.box(Vector3(x0 + 0.15, y[0], z0 + 0.15), Vector3(x1 - 0.15, y[1], z0 + 0.15 + float(y[2])), y[3], false)
		for sd: Array in [[x0 + 0.15, 1.0, "l"], [x1 - 0.15, -1.0, "r"]]:
			if (holes.get(sd[2], []) as Array).is_empty() or float(y[0]) > 3.8:
				kit.box(Vector3(float(sd[0]), y[0], z0 + 0.15), Vector3(float(sd[0]) + float(sd[1]) * float(y[2]), y[1], z1 - 0.15), y[3], false)
	kit.wall_x(x0, x1, z0, h, wall, holes.get("b", []), 0.3)
	kit.wall_z(z0, z1, x0, h, wall, holes.get("l", []), 0.3)
	kit.wall_z(z0, z1, x1, h, wall, holes.get("r", []), 0.3)
	if glass_front:
		var at := x0
		var hs: Array = (holes.get("f", []) as Array).duplicate()
		hs.append([x1, x1, h])
		for o: Array in hs:
			var step := 2.4
			var x := at
			while x < float(o[0]) - 0.05:
				var e := minf(x + step, float(o[0]))
				kit.pane(Vector3(x, FY, z1 - 0.05), Vector3(e, h - 0.5, z1 + 0.05), Color(0.55, 0.75, 0.85, 0.2))
				kit.box(Vector3(x - 0.05, 0, z1 - 0.1), Vector3(x + 0.05, h, z1 + 0.1), Color(0.18, 0.18, 0.2), false)
				x = e
			if float(o[1]) > float(o[0]):
				kit.pane(Vector3(float(o[0]), float(o[2]), z1 - 0.05), Vector3(float(o[1]), h - 0.5, z1 + 0.05), Color(0.55, 0.75, 0.85, 0.2))
			at = float(o[1])
		kit.box(Vector3(x0, h - 0.5, z1 - 0.2), Vector3(x1, h, z1 + 0.2), wall)
	else:
		kit.wall_x(x0, x1, z1, h, wall, holes.get("f", []), 0.3)
	if roof:
		kit.box(Vector3(x0 - 0.3, h, z0 - 0.3), Vector3(x1 + 0.3, h + 0.35, z1 + 0.3), wall.darkened(0.2))
		kit.box(Vector3(x0 - 0.32, h + 0.02, z1 + 0.28), Vector3(x1 + 0.32, h + 0.33, z1 + 0.36), acc, false)
	kit.inside.append(AABB(Vector3(x0, -0.5, z0), Vector3(x1 - x0, h + 0.5, z1 - z0)))

func doors(x: float, z: float, width := 3.2, h := 2.7) -> void:
	for sd: float in [-1.0, 1.0]:
		kit.slide(Vector3(x, FY, z - 0.04), Vector3(x + sd * width * 0.5, h, z + 0.04), Vector3(sd * width * 0.48, 0, 0), Color(0.6, 0.78, 0.86, 0.32), "glass", 4.5)

func table(q: Vector3, at: int, seats := 2, c := Color(0.93, 0.92, 0.9)) -> void:
	kit.cyl(q + Vector3(0, 0.7, 0), q + Vector3(0, 0.75, 0), 0.52, c, "gloss", 12)
	kit.cyl(q, q + Vector3(0, 0.7, 0), 0.05, STEEL, "metal", 6)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), q + Vector3(0, 0.38, 0)), Vector3(0.7, 0.75, 0.7))
	for k in seats:
		var sd := 1.0 if k % 2 == 0 else -1.0
		var cp := q + Vector3(0.0 if k < 2 else sd * 0.85, 0, sd * 0.85 if k < 2 else 0.0)
		if k < 2:
			DealerBuild.chair(kit, cp, sd)
			spot(cp, 0.0 if sd > 0.0 else PI, "sit", at, "eat", 26.0)
		else:
			DealerBuild.chair(kit, cp, sd)

func counter(x0: float, x1: float, z: float, y := FY, c := Color(0, 0, 0, 0)) -> void:
	var cc := c if c.a > 0.0 else acc
	kit.box(Vector3(x0, y, z - 0.35), Vector3(x1, y + 1.02, z + 0.35), cc.darkened(0.25))
	kit.box(Vector3(x0 - 0.06, y + 1.02, z - 0.42), Vector3(x1 + 0.06, y + 1.1, z + 0.42), WHITE, false, "gloss")
	kit.glow(Vector3(x0, y + 0.06, z + 0.35), Vector3(x1, y + 0.12, z + 0.37), light)

func sofa(q: Vector3, yaw: float, c: Color) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), q)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.22, 0)), Vector3(2.1, 0.44, 0.9), c, true)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.6, 0.38)), Vector3(2.1, 0.6, 0.2), c.darkened(0.1))
	for sx: float in [-1.0, 1.0]:
		kit.box_t(t * Transform3D(Basis(), Vector3(sx * 1.0, 0.35, 0)), Vector3(0.18, 0.6, 0.9), c.darkened(0.1))

## a basin on a raised deck: r is the water, the deck is 2.2 m wider on all sides; steps lead up from the front
func pool(r: Rect2, deep := 1.0) -> void:
	var y := deep + 0.1
	var g := 2.2
	var o := r.grow(g)
	var c := Color(0.82, 0.8, 0.75)
	kit.box(Vector3(o.position.x, 0, o.position.y), Vector3(o.end.x, y, r.position.y), c)
	kit.box(Vector3(o.position.x, 0, r.end.y), Vector3(o.end.x, y, o.end.y), c)
	kit.box(Vector3(o.position.x, 0, r.position.y), Vector3(r.position.x, y, r.end.y), c)
	kit.box(Vector3(r.end.x, 0, r.position.y), Vector3(o.end.x, y, r.end.y), c)
	kit.paint(r, 0.09, Color(0.35, 0.72, 0.8))
	kit.box(Vector3(r.position.x, y - 0.16, r.position.y), Vector3(r.end.x, y - 0.12, r.end.y), WATER, false, "glass")
	for k in 4:
		kit.box(Vector3(o.get_center().x - 1.6, 0, o.end.y + (3 - k) * 0.4), Vector3(o.get_center().x + 1.6, y * (k + 1) / 5.0, o.end.y + (4 - k) * 0.4), c.darkened(0.08))
	# a way out of the water: steps inside, too
	for k2 in 3:
		kit.box(Vector3(r.position.x, 0, r.get_center().y - 1.0), Vector3(r.position.x + 0.45 * (3 - k2), y * (k2 + 1) / 4.0, r.get_center().y + 1.0), c)

func steam(q: Vector3) -> void:
	kit.moving.append({"steam": q})

func parked(x: float, z0: float, count: int, yaw: float) -> void:
	kit.paint(Rect2(x - 2.8 - (6.0 if yaw < 0.0 else 0.0), z0 - 0.6, 11.6, count * 3.0 + 1.2), 0.052, ASPHALT)
	for k in count + 1:
		kit.paint(Rect2(x - 2.6, z0 + k * 3.0 - 0.06, 5.2, 0.12), 0.055, Color(0.88, 0.88, 0.85))
	if not own:
		return
	for k2 in count:
		if rng.randf() < 0.45 and cars.size() < 6:
			var l := Dealers.catalogue()
			cars.append({"key": "g%d" % cars.size(), "pos": Vector3(x, 0.05, z0 + (k2 + 0.5) * 3.0), "yaw": yaw, "far": true,
				"rec": {"model": l[rng.randi() % l.size()], "color": Color.from_hsv(rng.randf(), rng.randf() * 0.7, rng.randf_range(0.2, 0.95)).to_html(false)}})

# ================================================================== the hotel
func _hotel() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 8.0
	var z1 := z0 + 18.0
	var g := 5.2
	var x := 22.0
	var floors := maxi(Firm.floors(b), 1)
	var top := g + floors * 3.3
	# the ground floor: hall, restaurant to the right, spa to the left
	var tile := Color(0.86, 0.84, 0.8)
	shell(Rect2(-x, z0, x * 2, 18.0), g, {"f": [[-1.6, 1.6, 2.8]]}, tile, false)
	doors(0, z1)
	kit.wall_z(z0, z1, -12.0, g, wall.lightened(0.2), [[z0 + 8.0, z0 + 11.0, 2.7]] if has("spa") else [])
	kit.wall_z(z0, z1, 12.0, g, wall.lightened(0.2), [[z0 + 8.0, z0 + 12.0, 2.9]] if has("rest") else [])
	# canopy and the drive in front
	kit.box(Vector3(-6, 3.7, z1), Vector3(6, 4.05, z1 + 6.5), acc)
	kit.glow(Vector3(-5.9, 3.66, z1 + 0.1), Vector3(5.9, 3.7, z1 + 6.4), light)
	for sx: float in [-5.4, 5.4]:
		kit.cyl(Vector3(sx, 0, z1 + 5.9), Vector3(sx, 3.7, z1 + 5.9), 0.2, STEEL, "metal", 10, true)
	kit.paint(Rect2(-1.8, z1, 3.6, 6.4), 0.075, Color(0.55, 0.1, 0.13))
	kit.lamp(Vector3(0, 3.4, z1 + 3.0), 14.0, 1.6, light)
	var out := chain(gate, [Vector3(0, 0.05, z1 + 26.0), Vector3(-9.0, 0.05, z1 + 17.0), Vector3(0, 0.05, z1 + 8.0), Vector3(0, FY, z1 - 2.0)])
	var hall := chain(out, [Vector3(0, FY, z0 + 7.5)])
	# reception
	counter(-3.4, 3.4, z0 + 3.2)
	kit.box(Vector3(-5, FY, z0 + 0.2), Vector3(5, 3.6, z0 + 0.35), acc.darkened(0.2), false)
	kit.text(String(b["name"]), Vector3(0, 2.75, z0 + 0.4), 0.6, WHITE, 0.0, 60.0, true, 7.0)
	for k in 2:
		man(Vector3(-1.4 + k * 2.8, FY, z0 + 2.2), PI, "idle", "admin")
		spot(Vector3(-1.4 + k * 2.8, FY, z0 + 4.6), 0.0, "talk", hall, "desk", 9.0)
	office(Vector3(0, FY, z0 + 4.4))
	for sd: float in [-1.0, 1.0]:
		sofa(Vector3(sd * 8.4, FY, z1 - 3.2), 0.0, acc)
		kit.box(Vector3(sd * 8.4 - 0.6, FY, z1 - 5.4), Vector3(sd * 8.4 + 0.6, FY + 0.42, z1 - 4.7), WOOD)
		sofa(Vector3(sd * 8.4, FY, z1 - 6.9), PI, acc)
		spot(Vector3(sd * 8.0, FY, z1 - 3.3), 0.0, "sit", hall, "rest", 30.0)
		spot(Vector3(sd * 8.9, FY, z1 - 6.8), PI, "sit", hall, "rest", 24.0)
		kit.plant(Vector3(sd * 11.2, FY, z1 - 1.0), true)
		kit.plant(Vector3(sd * 4.6, FY, z0 + 0.9))
	kit.lamp(Vector3(0, 4.6, z0 + 9.0), 15.0, 1.5, light)
	kit.cyl(Vector3(0, 4.0, z0 + 10.0), Vector3(0, 4.15, z0 + 10.0), 1.5, light, "glow", 20)
	# lifts
	var lx := 9.0
	kit.box(Vector3(lx - 1.5, FY, z0 + 0.15), Vector3(lx + 1.5, 2.6, z0 + 0.32), STEEL, false, "metal")
	kit.box(Vector3(lx - 0.02, FY, z0 + 0.32), Vector3(lx + 0.02, 2.5, z0 + 0.34), DARK, false)
	kit.text("ЛИФТ", Vector3(lx, 2.85, z0 + 0.35), 0.3, DARK, 0.0, 30.0)
	var lnode := chain(hall, [Vector3(lx, FY, z0 + 2.0)])
	spot(Vector3(lx, FY, z0 + 1.0), 0.0, "idle", lnode, "gone", 3.0)
	var room := Vector3(0, top - 3.3 + 0.15, z0 + 2.0)
	var stops := [["Холл", Vector3(lx, FY + 0.05, z0 + 1.8)], ["Ваш люкс на последнем этаже", room]]
	if has("bar"):
		stops.append(["Бар на крыше", Vector3(8.0, top + 0.4, z0 + 4.4)])
	lift(Vector3(lx, FY, z0 + 1.6), 1.7, stops)
	lift(room, 1.6, stops)
	kit.box(Vector3(-x + 0.2, g - 0.16, z0 + 0.2), Vector3(x - 0.2, g - 0.11, z1 - 0.2), WHITE, false)
	# floors of rooms, the last one with the owner's suite in the middle
	if floors > 1:
		block(-x, x, z0, z1, g, floors - 1, 3.3, has("lux"))
	block(-x, -7.0, z0, z1, top - 3.3, 1, 3.3, has("lux"))
	block(7.0, x, z0, z1, top - 3.3, 1, 3.3, has("lux"))
	_suite(top - 3.3, z0, z1)
	# the roof
	kit.box(Vector3(-x, top, z0), Vector3(x, top + 0.3, z1), wall.darkened(0.2))
	for q: Array in [[Vector3(-x, top, z1 - 0.15), Vector3(x, top + 1.2, z1)], [Vector3(-x, top, z0), Vector3(x, top + 1.2, z0 + 0.15)], [Vector3(-x, top, z0), Vector3(-x + 0.15, top + 1.2, z1)], [Vector3(x - 0.15, top, z0), Vector3(x, top + 1.2, z1)]]:
		kit.box(q[0], q[1], wall)
	board(Vector3(0, top + 2.6, z1 - 0.2), 34.0, 2.1)
	for sx2: float in [-9.0, 9.0]:
		kit.beam(Vector3(sx2, top, z1 - 2.0), Vector3(sx2, top + 2.6, z1 - 0.4), 0.12, STEEL)
	if has("bar"):
		_roof_bar(top + 0.3, z0, z1, stops)
	if has("rest"):
		_dining(Rect2(12.0, z0, 10.0, 18.0), hall)
	if has("spa"):
		_spa_room(Rect2(-22.0, z0, 10.0, 18.0), hall)
	if has("conf"):
		_conference(z0)
	# in front: cars to the left, the pool to the right, a fountain in the middle
	parked(-hw + 5.0, z1 + 6.0, 9, PI * 0.5)
	parked(-hw + 17.0, z1 + 6.0, 9, -PI * 0.5)
	for tz in 5:
		for tx: float in [-11.5, 11.5]:
			var tq := z1 + 34.0 + tz * 9.0
			if tq < hd - 6.0:
				prop("tree", Vector3(tx, 0, tq), 0.9)
	kit.paint(Rect2(-8.0, z1, 16.0, hd - z1), 0.058, ASPHALT.lightened(0.12))
	kit.cyl(Vector3(0, 0.03, z1 + 17.0), Vector3(0, 0.064, z1 + 17.0), 12.5, ASPHALT.lightened(0.12), "matte", 32)
	kit.paint(Rect2(-hw + 2.0, z1 + 33.0, hw - 2.0, 6.0), 0.056, ASPHALT.lightened(0.12))
	prop("fountain", Vector3(0, 0.04, z1 + 17.0), 1.0, false)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, 0.5, z1 + 17.0)), Vector3(7.2, 1.0, 7.2))
	if has("pool"):
		_pool_yard(Rect2(hw - 32.0, z1 + 12.0, 24.0, 12.0), out - 1)
	else:
		trees(hw - 34.0, hw - 2.0, z1 + 4.0, hd - 4.0)
	trees(-hw + 1.5, -hw + 6.0 if has("conf") else -x - 2.0, -hd + 2.0, z1)
	trees(x + 2.0, hw - 1.5, -hd + 2.0, z1)
	trees(-hw + 22.0, -13.0, z1 + 5.0, z1 + 31.0)

## the owner's rooms: a bed with a view over the city, a bath, a terrace
func _suite(y: float, z0: float, z1: float) -> void:
	kit.box(Vector3(-7, y - 0.05, z0), Vector3(7, y + 0.1, z1 + 2.4), WOOD.lightened(0.25))
	kit.box(Vector3(-7, y, z0), Vector3(7, y + 3.3, z0 + 0.25), wall)
	kit.box(Vector3(-7, y + 3.0, z0), Vector3(7, y + 3.3, z1), wall)
	for x0: float in [-7.0, 2.4]:
		kit.pane(Vector3(x0, y + 0.1, z1 - 0.05), Vector3(x0 + 4.6, y + 3.0, z1 + 0.05))
	kit.pane(Vector3(-7, y + 0.1, z1 + 2.32), Vector3(7, y + 1.15, z1 + 2.4), Color(0.6, 0.78, 0.86, 0.25))
	for sd: float in [-1.0, 1.0]:
		kit.pane(Vector3(sd * 7.0 - 0.04, y + 0.1, z1), Vector3(sd * 7.0 + 0.04, y + 1.15, z1 + 2.4), Color(0.6, 0.78, 0.86, 0.25))
	# bed
	kit.box(Vector3(-6.6, y + 0.1, z0 + 8.6), Vector3(-4.2, y + 0.55, z0 + 11.4), Color(0.3, 0.22, 0.17))
	kit.box(Vector3(-6.4, y + 0.55, z0 + 8.7), Vector3(-4.1, y + 0.75, z0 + 11.3), WHITE, false)
	kit.box(Vector3(-5.4, y + 0.75, z0 + 8.7), Vector3(-4.1, y + 0.8, z0 + 11.3), acc, false)
	kit.box(Vector3(-6.85, y + 0.1, z0 + 8.3), Vector3(-6.65, y + 1.7, z0 + 11.7), acc.darkened(0.35), false)
	# sitting corner, screen, bath behind glass
	sofa(Vector3(3.6, y + 0.1, z1 - 2.6), 0.0, Color(0.85, 0.83, 0.78))
	kit.box(Vector3(2.0, y + 0.1, z0 + 9.6), Vector3(5.4, y + 0.5, z0 + 10.1), DARK)
	kit.glow(Vector3(2.3, y + 0.8, z0 + 9.72), Vector3(5.1, y + 2.3, z0 + 9.8), Color(0.2, 0.35, 0.55))
	kit.pane(Vector3(2.2, y + 0.1, z0 + 6.4), Vector3(7, y + 3.0, z0 + 6.5), Color(0.8, 0.9, 0.95, 0.35))
	kit.box(Vector3(4.4, y + 0.1, z0 + 1.2), Vector3(6.6, y + 0.7, z0 + 5.2), WHITE)
	kit.box(Vector3(4.6, y + 0.66, z0 + 1.4), Vector3(6.4, y + 0.72, z0 + 5.0), WATER, false, "glass")
	kit.plant(Vector3(-6.2, y + 0.1, z1 - 0.9), true)
	kit.lamp(Vector3(0, y + 2.7, z0 + 9.0), 9.0, 1.3, light)
	for lz: float in [z0 + 5.0, z0 + 12.0]:
		kit.cyl(Vector3(0, y + 2.94, lz), Vector3(0, y + 3.0, lz), 0.6, light, "glow", 16)
	for sl: float in [-1.6, 1.6]:
		IsleBuild._lounger(kit, Vector3(sl - 3.0, y + 0.1, z1 + 1.3), PI * 0.5)
	if own:
		act("bed", Vector3(-3.4, y + 0.1, z0 + 10.0), 1.8, "Лечь спать (до 8 утра)", func() -> void:
			var h := fposmod(8.0 - Game.time_hours, 24.0)
			Game.skip_hours(maxf(h, 1.0))
			FirmBuild.treat(0, 100.0, "Вы отлично выспались"))
		act("bath", Vector3(3.6, y + 0.1, z0 + 3.2), 1.6, "Принять ванну", func() -> void: FirmBuild.treat(0, 40.0, "Горячая ванна с пеной"))

func _roof_bar(y: float, z0: float, z1: float, stops: Array) -> void:
	kit.box(Vector3(6.4, y, z0 + 0.6), Vector3(9.6, y + 2.7, z0 + 3.2), wall)
	kit.box(Vector3(7.2, y, z0 + 3.2), Vector3(8.8, y + 2.3, z0 + 3.26), STEEL, false, "metal")
	lift(Vector3(8, y, z0 + 4.0), 1.6, stops)
	kit.paint(Rect2(-20, z0 + 1, 24, 16), y + 0.01, WOOD)
	counter(-16.0, -9.0, z0 + 3.4, y)
	man(Vector3(-12.5, y, z0 + 2.4), PI, "idle", "barman")
	kit.box(Vector3(-16.4, y, z0 + 0.8), Vector3(-8.6, y + 2.6, z0 + 1.2), acc.darkened(0.5))
	for k in 9:
		kit.cyl(Vector3(-15.6 + k * 0.8, y + 1.5, z0 + 1.35), Vector3(-15.6 + k * 0.8, y + 1.85, z0 + 1.35), 0.07, Color.from_hsv(k * 0.11, 0.7, 0.8), "gloss", 6)
	act("rbar", Vector3(-12.5, y, z0 + 4.6), 2.4, "Коктейль без градуса" + ("" if own else " — $18"), func() -> void: FirmBuild.treat(0 if own else 18, 20.0, "Освежает! И какой вид…", "eat", 2.0))
	for k2 in 3:
		var q := Vector3(-16.0 + k2 * 6.4, y, z1 - 4.0)
		IsleBuild._umbrella(kit, q, acc)
		table(q, -1, 2)
		spots.resize(spots.size() - 2)
		kit.person(q + Vector3(0, 0, 0.85), 0.0, "sit", "guest", "rb%d" % k2)
	kit.lamp(Vector3(-10, y + 3.0, z0 + 8.0), 16.0, 1.2, light)

func _dining(r: Rect2, hall: int) -> void:
	var x0 := r.position.x
	var z0 := r.position.y
	var door := chain(hall, [Vector3(9.0, FY, z0 + 10.0), Vector3(x0 + 1.6, FY, z0 + 10.0)])
	kit.wall_x(x0, r.end.x, z0 + 4.4, 5.2, wall.lightened(0.15), [[x0 + 2.6, x0 + 7.4, 2.2]], 0.2)
	counter(x0 + 2.6, x0 + 7.4, z0 + 4.4)
	for k in 2:
		man(Vector3(x0 + 4.0 + k * 2.2, FY, z0 + 2.6), PI, "work", "cook")
		man(Vector3(x0 + 2.0 + k * 6.4, FY, z0 + 7.0 + k * 5.0), PI, "idle", "waiter")
	kit.box(Vector3(x0 + 1.0, FY, z0 + 0.3), Vector3(x0 + 9.0, 1.0, z0 + 1.1), STEEL, true, "metal")
	for i in 2:
		for j in 3:
			table(Vector3(x0 + 3.4 + i * 3.8, FY, z0 + 7.4 + j * 3.4), door)
	kit.lamp(Vector3(x0 + 5.0, 4.4, z0 + 10.0), 10.0, 1.2, light)
	act("dine", Vector3(x0 + 5.0, FY, z0 + 5.6), 2.2, "Поесть: блюдо дня" + ("" if own else " — $45"), func() -> void: FirmBuild.treat(0 if own else 45, 60.0, "Очень вкусно", "eat", 3.0))

func _spa_room(r: Rect2, hall: int) -> void:
	var x0 := r.position.x
	var z0 := r.position.y
	var at := chain(hall, [Vector3(-9.0, FY, z0 + 9.5), Vector3(-13.6, FY, z0 + 9.5)])
	kit.paint(Rect2(x0 + 0.2, z0 + 0.2, 9.6, 17.6), FY + 0.01, Color(0.45, 0.6, 0.58), "gloss")
	# sauna of wood, massage beds
	kit.box(Vector3(x0 + 0.4, FY, z0 + 0.4), Vector3(x0 + 5.0, 2.8, z0 + 4.6), WOOD)
	kit.pane(Vector3(x0 + 5.0, FY, z0 + 1.2), Vector3(x0 + 5.06, 2.4, z0 + 3.8), Color(1.0, 0.7, 0.35, 0.4), false)
	for k in 2:
		var q := Vector3(x0 + 3.0, FY, z0 + 8.4 + k * 4.4)
		kit.box(q + Vector3(-1.0, 0, -0.4), q + Vector3(1.0, 0.7, 0.4), WHITE)
		kit.box(q + Vector3(-1.0, 0.7, -0.38), q + Vector3(-0.5, 0.82, 0.38), acc, false)
		man(q + Vector3(0, 0, -0.9), PI, "work", "master")
		spot(q + Vector3(0.2, 0.0, 1.2), PI * 0.5, "idle", at, "spa", 16.0)
	act("spa", Vector3(x0 + 6.0, FY, z0 + 9.5), 2.4, "Массаж и сауна" + ("" if own else " — $120"), func() -> void: FirmBuild.treat(0 if own else 120, 100.0, "Как заново родились"))
	kit.plant(Vector3(x0 + 9.0, FY, z0 + 17.0), true)
	kit.lamp(Vector3(x0 + 5, 4.4, z0 + 9.0), 9.0, 0.9, Color(0.7, 1.0, 0.9))

func _conference(z0: float) -> void:
	var r := Rect2(-38.0, z0, 16.0, 14.0)
	shell(r, 4.4, {"r": []}, Color(0.4, 0.42, 0.5))
	kit.box(Vector3(-37.6, 1.2, z0 + 0.3), Vector3(-22.4, 3.6, z0 + 0.4), Color(0.9, 0.92, 0.95), false)
	kit.glow(Vector3(-33.5, 1.4, z0 + 0.41), Vector3(-26.5, 3.4, z0 + 0.44), Color(0.25, 0.4, 0.6))
	for i in 4:
		for j in 3:
			DealerBuild.chair(kit, Vector3(-34.5 + i * 3.0, FY, z0 + 6.0 + j * 2.4), 1.0)
			if (i + j) % 2 == 0:
				kit.person(Vector3(-34.5 + i * 3.0, FY, z0 + 6.0 + j * 2.4), 0.0, "sit", "seller", "cf%d%d" % [i, j])
	kit.person(Vector3(-30, FY, z0 + 2.0), PI, "talk", "manager", "cfs")
	kit.lamp(Vector3(-30, 3.8, z0 + 7.0), 10.0, 1.0, light)
	kit.text("КОНФЕРЕНЦ-ЗАЛ", Vector3(-30, 4.05, z0 + 14.35), 0.5, WHITE, 0.0, 90.0, true, 14.0)

func _pool_yard(r: Rect2, from: int) -> void:
	pool(r)
	var y := 1.1
	var o := r.grow(2.2)
	var at := chain(from, [Vector3(o.position.x - 3.2, 0.05, o.position.y - 2.0), Vector3(o.position.x - 3.2, 0.05, o.end.y + 3.0), Vector3(o.get_center().x, 0.05, o.end.y + 3.0), Vector3(o.get_center().x, y, o.end.y - 1.0)])
	for k in 5:
		var q := Vector3(r.position.x + 2.0 + k * (r.size.x - 4.0) / 4.0, y, o.position.y - 1.6)
		kit.box(q + Vector3(-2.7, -1.1, -1.6), q + Vector3(2.7, 0.0, 1.6), Color(0.82, 0.8, 0.75))
		IsleBuild._lounger(kit, q + Vector3(-0.9, 0, -0.2), 0.0)
		IsleBuild._lounger(kit, q + Vector3(0.9, 0, -0.2), 0.0)
		if k % 2 == 0:
			IsleBuild._umbrella(kit, q + Vector3(0, 0, -0.6), acc)
			kit.person(q + Vector3(0.9, 0.0, -0.2), PI, "lie", "beach", "pl%d" % k)
	var side := chain(at, [Vector3(o.end.x - 1.0, y, o.end.y - 1.0), Vector3(o.end.x - 1.0, y, r.position.y)])
	spot(Vector3(o.end.x - 1.0, y, r.get_center().y), PI * 0.5, "idle", side, "pool", 14.0)
	spot(Vector3(o.get_center().x + 4.0, y, o.end.y - 1.0), 0.0, "talk", at, "pool", 14.0)
	man(Vector3(o.position.x + 1.0, y, r.end.y), -PI * 0.5, "idle", "guard")
	act("swim", Vector3(o.get_center().x, y, r.end.y + 0.9), 2.6, "Поплавать", func() -> void: FirmBuild.treat(0, 30.0, "Водичка отличная!"))
	kit.lamp(Vector3(r.get_center().x, 1.6, r.get_center().y), 14.0, 1.0, Color(0.4, 0.9, 1.0))

# ================================================================== the mall
const UNITS := ["food", "clothes", "tech", "toys", "court", "jewel", "sport", ""]

func _mall() -> void:
	yard(Color(0.24, 0.245, 0.26))
	pylon()
	var gate := street()
	var x := 27.0
	var z0 := -hd + 5.0
	var z1 := minf(z0 + 74.0, hd - 16.0)
	var h := 7.0
	var cz := z0 + 18.0                 # the cinema is behind this line
	shell(Rect2(-x, z0, x * 2, z1 - z0), h, {"f": [[-3.0, 3.0, 3.2]]}, Color(0.9, 0.89, 0.86), false)
	for dx: float in [-1.55, 1.55]:
		doors(dx, z1, 2.9, 3.1)
	board(Vector3(0, h + 1.5, z1 + 1.9), 40.0, 2.0)
	kit.box(Vector3(-12, h - 1.8, z1), Vector3(12, h + 0.2, z1 + 1.7), acc)
	kit.glow(Vector3(-12, h - 1.86, z1 + 0.1), Vector3(12, h - 1.8, z1 + 1.72), light)
	# roof: solid over the shops, glass over the street in the middle
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3(sd * 7.0, h, z0), Vector3(sd * (x + 0.4), h + 0.5, z1 + 0.4), wall.darkened(0.25))
	kit.box(Vector3(-7, h, z0), Vector3(7, h + 0.5, cz), wall.darkened(0.25))
	kit.pane(Vector3(-7, h + 1.2, cz), Vector3(7, h + 1.3, z1 + 0.4), Color(0.6, 0.82, 0.92, 0.22))
	var zz := cz
	while zz < z1:
		kit.beam(Vector3(-7, h + 0.5, zz), Vector3(7, h + 1.2, zz), 0.14, STEEL)
		kit.beam(Vector3(-7, h + 1.25, zz), Vector3(7, h + 1.25, zz), 0.12, STEEL)
		zz += 5.0
	var way := chain(gate, [Vector3(0, 0.05, z1 + 4.0), Vector3(0, FY, z1 - 3.0)])
	var ln := (z1 - 4.0 - cz) / 4.0
	for i in 8:
		var sd2 := -1.0 if i < 4 else 1.0
		var k := i % 4
		var zb := z1 - 4.0 - (k + 1) * ln
		var at := way
		if i < 4:
			at = chain(way, [Vector3(0, FY, zb + ln * 0.5)])
			way = at
			info["m%d" % k] = at
		else:
			at = info["m%d" % k]
		_unit(String(UNITS[i]), sd2, zb, ln, h, at)
	var last: int = info["m3"]
	# in the middle: benches, plants, a fountain
	for k2 in 3:
		var q := Vector3(0, FY, z1 - 10.5 - k2 * ln)
		kit.cyl(q, q + Vector3(0, 0.45, 0), 1.0, WOOD, "matte", 14, true)
		kit.plant(q + Vector3(0, 0.3, 0), true)
		spot(q + Vector3(1.9, 0, 0), -PI * 0.5, "phone", info["m%d" % k2], "rest", 12.0)
	for k3 in 5:
		kit.lamp(Vector3(0, h - 0.6, cz + 5.0 + k3 * 11.0), 15.0, 1.1, light)
	if has("cinema"):
		_cinema(Rect2(-x, z0, x * 2, cz - z0), h, last)
	else:
		kit.wall_x(-7.0, 7.0, cz, h, WHITE)
		kit.text("Здесь будет кинотеатр", Vector3(0, 3.4, cz + 0.2), 0.8, acc, 0.0, 70.0, false, 12.0)
	man(Vector3(3.6, FY, z1 - 2.0), 0.0, "idle", "guard")
	man(Vector3(-4.6, FY, cz + 12.0), PI * 0.5, "idle", "guard")
	for k4 in 2:
		man(Vector3(3.5 - k4 * 7.0, FY, cz + 7.0 + k4 * 20.0), 0.6, "mop", "clean")
	parked(-hw + 4.5, z0 + 4.0, 16, PI * 0.5)
	parked(hw - 4.5, z0 + 4.0, 16, -PI * 0.5)
	for tx: float in [-20.0, 20.0]:
		trees(tx - 5.0, tx + 5.0, z1 + 4.0, hd - 3.0)

func _unit(u: String, sd: float, zb: float, ln: float, h: float, at: int) -> void:
	var xa := sd * 7.0
	var xb := sd * 27.0
	var mid := zb + ln * 0.5
	kit.wall_x(minf(xa, xb), maxf(xa, xb), zb, h, WHITE, [], 0.2)
	if not (has(u) or u == ""):
		kit.wall_z(zb, zb + ln, xa, h, Color(0.86, 0.86, 0.84), [], 0.2)
		kit.text("Свободное помещение", Vector3(xa - sd * 0.12, 2.6, mid), 0.55, Color(0.4, 0.4, 0.42), -sd * PI * 0.5, 40.0, false, ln - 2.0)
		return
	var nm := String(Firm.PARTS["mall"][u][0]) if u != "" else "Администрация"
	var c: Color = {"food": Color("2e9e4f"), "clothes": Color("d9488b"), "tech": Color("2563eb"), "toys": Color("f59e0b"), "court": Color("e4572e"), "jewel": Color("7c5cbf"), "sport": Color("0891b2")}.get(u, acc)
	# the front: glass, the opening in the middle, the name above
	for z2: Array in [[zb + 0.1, mid - 2.2], [mid + 2.2, zb + ln]]:
		kit.pane(Vector3(xa - 0.05, FY, float(z2[0])), Vector3(xa + 0.05, 3.4, float(z2[1])))
	kit.box(Vector3(xa - 0.2, 3.4, zb), Vector3(xa + 0.2, h, zb + ln), c.darkened(0.15))
	kit.text(nm.to_upper(), Vector3(xa - sd * 0.24, 4.6, mid), 0.95, WHITE, -sd * PI * 0.5, 90.0, true, ln - 1.5)
	kit.glow(Vector3(xa - sd * 0.22 - 0.02, 3.4, zb + 0.1), Vector3(xa - sd * 0.22 + 0.02, 3.52, zb + ln - 0.1), light)
	var cx := sd * 17.0
	kit.paint(Rect2(minf(xa, xb), zb, 20.0, ln), FY + 0.008, c.lerp(Color(0.9, 0.9, 0.88), 0.82), "gloss")
	kit.lamp(Vector3(cx, h - 1.4, mid), 12.0, 0.9, Color.WHITE)
	var inn := chain(at, [Vector3(sd * 9.0, FY, mid)])
	var w0 := GameWorld.instance
	match u:
		"court":
			for k in 3:
				counter(minf(sd * 24.0, sd * 26.4), maxf(sd * 24.0, sd * 26.4), zb + 2.0 + k * (ln - 3.0) / 2.6, FY, Color.from_hsv(k * 0.3, 0.7, 0.8))
				man(Vector3(sd * 25.2, FY, zb + 1.2 + k * (ln - 3.0) / 2.6), PI, "work", "cook")
			for i in 3:
				for j in 2:
					table(Vector3(sd * (11.5 + i * 4.0), FY, zb + ln * (0.27 + 0.46 * j)), inn, 2)
			act("eat", Vector3(sd * 22.6, FY, mid), 2.6, "Фуд-корт: пообедать" + ("" if own else " — $16"), func() -> void: FirmBuild.treat(0 if own else 16, 45.0, "Сытно и вкусно", "eat", 2.5))
		"food":
			var back := chain(inn, [Vector3(sd * 9.4, FY, zb + ln - 1.1)])
			for i2 in 4:
				back = chain(back, [Vector3(sd * (13.3 + i2 * 3.6), FY, zb + ln - 1.1)])
				_shelf(Vector3(sd * (11.5 + i2 * 3.6), FY, mid), ln - 4.6, i2)
				spot(Vector3(sd * (13.3 + i2 * 3.6), FY, mid + rng.randf_range(-2, 2)), sd * PI * 0.5, "idle", back, "shop", 12.0)
			counter(minf(sd * 8.2, sd * 10.6), maxf(sd * 8.2, sd * 10.6), zb + 1.6, FY, c)
			man(Vector3(sd * 9.4, FY, zb + 0.8), PI, "work", "seller")
			act("food", Vector3(sd * 9.4, FY, zb + 2.8), 1.9, "Купить еды в дорогу" + ("" if own else " — $25"), func() -> void: FirmBuild.treat(0 if own else 25, 50.0, "Продукты куплены"))
		"clothes":
			for i3 in 5:
				var rx := sd * (11.0 + i3 * 3.0)
				kit.beam(Vector3(rx, 1.5, zb + 1.5), Vector3(rx, 1.5, zb + ln - 4.8), 0.05, STEEL)
				for z3: float in [zb + 1.5, zb + ln - 4.8]:
					kit.cyl(Vector3(rx, FY, z3), Vector3(rx, 1.5, z3), 0.04, STEEL, "metal", 6)
				var hz := zb + 1.8
				while hz < zb + ln - 5.0:
					kit.box(Vector3(rx - 0.25, 0.6, hz), Vector3(rx + 0.25, 1.45, hz + 0.1), Color.from_hsv(rng.randf(), rng.randf_range(0.1, 0.7), rng.randf_range(0.25, 0.95)), false)
					hz += 0.24
				spot(Vector3(rx + sd * 1.4, FY, zb + ln - 4.0), PI, "idle", inn, "shop", 11.0)
			counter(minf(sd * 22.0, sd * 25.0), maxf(sd * 22.0, sd * 25.0), zb + ln - 3.0, FY, c)
			man(Vector3(sd * 23.5, FY, zb + ln - 3.9), PI, "idle", "seller")
			act("wear", Vector3(sd * 23.0, FY, zb + ln - 1.8), 2.2, "Примерить одежду", func() -> void: w0.interactions._clothes_menu({"id": "own_mall", "name": "Одежда", "type": "clothes"}))
		"tech":
			for i4 in 3:
				for j4 in 2:
					var q := Vector3(sd * (12.0 + i4 * 4.6), FY, zb + ln * (0.28 + 0.44 * j4))
					kit.box(q + Vector3(-1.5, 0, -0.6), q + Vector3(1.5, 0.85, 0.6), WOOD.lightened(0.3))
					for t in 3:
						DealerBuild._screen(kit, q + Vector3(-0.95 + t * 0.95, 0.85, 0.0), PI if t % 2 == 0 else 0.0)
					spot(q + Vector3(0.4, 0, 1.2), 0.0, "idle", inn, "shop", 13.0)
			kit.glow(Vector3(sd * 26.8 - 0.02, 1.0, mid - 3.6), Vector3(sd * 26.8 + 0.02, 5.0, mid + 3.6), Color(0.2, 0.45, 0.75))
			man(Vector3(sd * 24.5, FY, mid), sd * -PI * 0.5, "idle", "seller")
			act("game", Vector3(sd * 12.0, FY, mid), 1.9, "Попробовать новую приставку", func() -> void: w0.hud.open_phone("snake"))
		"toys":
			for i5 in 3:
				_shelf(Vector3(sd * (12.0 + i5 * 4.4), FY, mid), ln - 5.0, i5 + 7, true)
				spot(Vector3(sd * (10.4 + i5 * 4.4), FY, zb + ln - 1.8), PI, "idle", inn, "shop", 10.0)
			kit.ball(Vector3(sd * 24.0, 1.2, mid), Vector3(0.9, 1.1, 0.8), Color(0.55, 0.36, 0.2))
			kit.ball(Vector3(sd * 24.0, 2.6, mid), Vector3(0.62, 0.6, 0.6), Color(0.6, 0.4, 0.24))
			for e: float in [-0.45, 0.45]:
				kit.ball(Vector3(sd * 24.0, 3.1, mid + e), Vector3(0.22, 0.22, 0.22), Color(0.55, 0.36, 0.2))
			man(Vector3(sd * 9.6, FY, zb + 1.6), 0.3, "idle", "seller")
			act("toy", Vector3(sd * 23.0, FY, mid), 2.2, "Обнять медведя", func() -> void: FirmBuild.treat(0, 5.0, "Мягкий!"))
		"jewel":
			for i6 in 3:
				var cz2 := zb + 2.6 + i6 * (ln - 5.0) * 0.5
				counter(minf(sd * 13.0, sd * 22.0), maxf(sd * 13.0, sd * 22.0), cz2, FY, Color(0.2, 0.16, 0.26))
				for g in 8:
					kit.ball(Vector3(sd * (13.6 + g * 1.05), FY + 1.17, cz2), Vector3(0.08, 0.08, 0.08), [Color(1.0, 0.85, 0.4), Color(0.8, 0.95, 1.0), Color(0.95, 0.3, 0.4)][g % 3], "gloss")
				spot(Vector3(sd * (14.5 + i6 * 2.6), FY, cz2 + 1.1), 0.0, "idle", inn, "shop", 14.0)
			man(Vector3(sd * 17.0, FY, zb + 1.6), PI, "idle", "seller")
			man(Vector3(sd * 8.4, FY, zb + 1.4), PI * 0.5, "idle", "guard")
		"sport":
			for i7 in 5:
				kit.box(Vector3(sd * 26.6 - 0.3, FY, zb + 1.0 + i7 * (ln - 2.0) / 5.0), Vector3(sd * 26.6 + 0.3, 2.6, zb + 0.8 + (i7 + 1) * (ln - 2.0) / 5.0), WOOD.lightened(0.2))
			for g2 in 14:
				kit.ball(Vector3(sd * (12.0 + (g2 % 7) * 1.1), FY + 0.35 + 0.5 * (g2 / 7), zb + 2.4), Vector3(0.24, 0.24, 0.24), [Color(0.95, 0.5, 0.15), WHITE, Color(0.85, 0.9, 0.2)][g2 % 3], "gloss")
			kit.box(Vector3(minf(sd * 11.4, sd * 19.4), FY, zb + 1.9), Vector3(maxf(sd * 11.4, sd * 19.4), FY + 0.14, zb + 2.9), STEEL)
			for g3 in 3:
				var bk := Vector3(sd * (12.0 + g3 * 3.4), FY, zb + ln - 3.0)
				for wz: float in [-0.55, 0.55]:
					kit.cyl(bk + Vector3(-0.03, 0.36, wz), bk + Vector3(0.03, 0.36, wz), 0.35, DARK, "matte", 14)
				kit.beam(bk + Vector3(0, 0.36, -0.55), bk + Vector3(0, 0.85, 0.1), 0.05, c)
				kit.beam(bk + Vector3(0, 0.85, 0.1), bk + Vector3(0, 0.36, 0.55), 0.05, c)
				spot(bk + Vector3(sd * 1.6, 0, -1.6), PI, "idle", inn, "shop", 10.0)
			man(Vector3(sd * 22.0, FY, mid), sd * -PI * 0.5, "idle", "seller")
		_:
			DealerBuild.desk(kit, Vector3(sd * 16.0, FY, mid), acc)
			man(Vector3(sd * 16.0, FY, mid - 0.85), PI, "sit", "admin")
			office(Vector3(sd * 13.6, FY, mid))
			sofa(Vector3(sd * 22.0, FY, mid + 1.5), 0.0, acc)
			kit.plant(Vector3(sd * 25.6, FY, zb + 1.2), true)

func _shelf(q: Vector3, ln: float, seed_: int, toys := false) -> void:
	kit.box(q + Vector3(-0.45, 0, -ln * 0.5), q + Vector3(0.45, 0.18, ln * 0.5), STEEL)
	kit.box(q + Vector3(-0.04, 0, -ln * 0.5), q + Vector3(0.04, 1.9, ln * 0.5), STEEL)
	for y: float in [0.18, 0.75, 1.32]:
		kit.box(q + Vector3(-0.45, y - 0.03, -ln * 0.5), q + Vector3(0.45, y, ln * 0.5), WHITE, false)
		for sd: float in [-1.0, 1.0]:
			var z := -ln * 0.5 + 0.1
			var r := RandomNumberGenerator.new()
			r.seed = seed_ * 77 + int(y * 10.0) + int(sd)
			while z < ln * 0.5 - 0.5:
				var l := r.randf_range(0.35, 0.8)
				kit.box(q + Vector3(sd * 0.1, y, z), q + Vector3(sd * 0.4, y + r.randf_range(0.22, 0.46), z + l - 0.06), Color.from_hsv(r.randf(), 0.75 if toys else 0.55, r.randf_range(0.55, 0.95)), false)
				z += l

func _cinema(r: Rect2, h: float, last: int) -> void:
	var z0 := r.position.y
	var z1 := r.end.y
	var dark := Color(0.13, 0.1, 0.16)
	kit.wall_x(-27.0, 27.0, z1, h, dark.lightened(0.1), [[-2.0, 2.0, 2.8]], 0.3)
	for sd: float in [-1.0, 1.0]:
		kit.wall_z(z0, z1, sd * 12.0, h, dark, [])
	kit.paint(Rect2(-12, z0, 24, z1 - z0), FY + 0.01, Color(0.32, 0.07, 0.1))
	kit.glow(Vector3(-5.5, 3.3, z1 + 0.16), Vector3(5.5, 5.3, z1 + 0.2), Color(0.25, 0.05, 0.1))
	kit.text("КИНОТЕАТР", Vector3(0, 4.3, z1 + 0.24), 1.2, Color(1.0, 0.85, 0.4), 0.0, 120.0, true, 10.0)
	# the screen on the back wall and rows that look at it
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(15.0, 5.6)
	scr.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cinema.gdshader")
	scr.material_override = sm
	scr.position = Vector3(0, 3.7, z0 + 0.4)
	scr.visibility_range_end = 60.0
	kit.root.add_child(scr)
	info["film"] = kit.xf * scr.position
	kit.box(Vector3(-7.8, 0.75, z0 + 0.2), Vector3(7.8, 6.65, z0 + 0.36), Color.BLACK, false)
	var inn := chain(last, [Vector3(0, FY, z1 + 1.6), Vector3(0, FY, z1 - 1.2)])
	for row in 4:
		var z := z1 - 3.2 - row * 1.9
		var y := FY + 0.24 * (3 - row)
		if row < 3:
			kit.box(Vector3(-10.5, FY, z - 0.95), Vector3(-1.3, y, z + 0.95), dark.lightened(0.05))
			kit.box(Vector3(1.3, FY, z - 0.95), Vector3(10.5, y, z + 0.95), dark.lightened(0.05))
		for s in 12:
			var x := (1.9 + (s / 2) * 1.35) * (1.0 if s % 2 == 0 else -1.0)
			kit.box(Vector3(x - 0.42, y + 0.1, z - 0.25), Vector3(x + 0.42, y + 0.46, z + 0.3), Color(0.55, 0.08, 0.13), false)
			kit.box(Vector3(x - 0.42, y + 0.3, z + 0.3), Vector3(x + 0.42, y + 1.05, z + 0.42), Color(0.45, 0.06, 0.1), false)
			if (s * 7 + row * 5) % 9 == 0:
				kit.person(Vector3(x, y, z), 0.0, "sit", "guest", "ci%d_%d" % [row, s])
	counter(2.6, 6.4, z1 + 1.6, FY, Color(0.5, 0.1, 0.15))
	man(Vector3(4.5, FY, z1 + 0.75), PI, "idle", "cash")
	act("pop", Vector3(4.5, FY, z1 + 2.8), 1.6, "Попкорн" + ("" if own else " — $8"), func() -> void: FirmBuild.treat(0 if own else 8, 12.0, "Хрустит", "eat", 2.0))
	var seat := kit.xf * Vector3(-1.9, FY + 0.24, z1 - 7.0)
	var to: Vector3 = info["film"]
	act("film", Vector3(0, FY, z1 - 5.0), 3.0, "Смотреть фильм" + ("" if own else " — $15"), func() -> void:
		if not own and not Game.spend(15, "Кино"):
			GameWorld.instance.hud.notify("Не хватает денег")
			return
		FirmSeat.watch(seat, to))

# ================================================================== the car museum
## how far from the middle the free way through the halls is
const AISLE := 9.3

func _museum() -> void:
	yard()
	pylon()
	var gate := street()
	var halls := maxi(n("hall"), 1)
	var hx := 25.0
	var hz := 19.0
	var h := 5.6
	var z1 := -hd + 6.0 + (12.0 if has("rare") else 0.0) + (2.0 if halls > 2 else 1.0) * hz + 12.0
	var zl := z1 - 12.0                    # the hall for tickets is in front of this line
	var tile := Color(0.2, 0.2, 0.23)
	shell(Rect2(-9, zl, 18, 12), h, {"f": [[-1.6, 1.6, 2.8]], "b": [[-8.7, -5.7, 3.4]] + ([[5.7, 8.7, 3.4]] if halls > 1 else [])}, Color(0.85, 0.83, 0.8))
	doors(0, z1)
	board(Vector3(0, h + 1.5, z1 + 0.6), 26.0, 1.5)
	for c4 in 4:
		kit.cyl(Vector3(-7.5 + c4 * 5.0, 0, z1 + 2.4), Vector3(-7.5 + c4 * 5.0, h, z1 + 2.4), 0.3, WHITE, "matte", 12, true)
	kit.box(Vector3(-9.4, h, z1), Vector3(9.4, h + 0.4, z1 + 3.0), acc)
	var foyer := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 3.0)])
	counter(-1.8, 1.8, zl + 2.4)
	man(Vector3(0, FY, zl + 1.5), PI, "idle", "cash")
	spot(Vector3(0.8, FY, zl + 3.6), 0.0, "talk", foyer, "desk", 6.0)
	office(Vector3(-0.6, FY, zl + 3.6))
	kit.lamp(Vector3(0, 4.8, zl + 6.0), 12.0, 1.3, light)
	if has("cafe"):
		counter(4.4, 8.4, zl + 9.8)
		man(Vector3(6.4, FY, zl + 10.8), 0.0, "idle", "barman")
		table(Vector3(6.4, FY, zl + 6.2), foyer)
		act("cafe", Vector3(6.4, FY, zl + 8.6), 1.7, "Кофе" + ("" if own else " — $6"), func() -> void: FirmBuild.treat(0 if own else 6, 15.0, "Отличный кофе", "eat", 2.0))
	if has("gift"):
		_shelf(Vector3(-7.6, FY, zl + 7.0), 5.0, 3, true)
		man(Vector3(-5.6, FY, zl + 9.8), PI * 0.5, "idle", "seller")
		spot(Vector3(-6.2, FY, zl + 6.4), PI * 0.5, "idle", foyer, "shop", 8.0)
	var show := Firm.shown(b)
	var free := 0
	var mids := []
	for i in halls:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var rowz := i / 2
		var r := Rect2(-hx if sd < 0 else 0.0, zl - (rowz + 1) * hz, hx, hz)
		var holes := {}
		if i == 1 or i == 3:
			holes["l"] = [[r.get_center().y - 3.0, r.get_center().y + 3.0, 3.8]]
		if i == 0 and halls > 1 or i == 2 and halls > 3:
			holes["r"] = [[r.get_center().y - 3.0, r.get_center().y + 3.0, 3.8]]
		if i < 2:
			holes["f"] = [[-8.7, -5.7, 3.4]] if sd < 0 else [[5.7, 8.7, 3.4]]
		if i + 2 < halls:
			holes["b"] = [[sd * AISLE - 2.2, sd * AISLE + 2.2, 3.8]]
		elif i >= 2:
			holes["f"] = [[sd * AISLE - 2.2, sd * AISLE + 2.2, 3.8]]
		if i >= 2 and i + 2 < halls or i >= 2:
			holes["f"] = [[sd * AISLE - 2.2, sd * AISLE + 2.2, 3.8]]
		var vip := has("rare") and (i == 0 and halls < 3 or i == 2)
		if vip:
			holes["b"] = [[sd * AISLE - 1.6, sd * AISLE + 1.6, 3.0]]
		shell(r, h, holes, tile, true, false)
		var from := foyer
		if i >= 2:
			from = mids[i - 2]
		var mid := chain(from, [Vector3(sd * 7.4, FY, zl + 1.4), Vector3(sd * AISLE, FY, zl - 2.4), Vector3(sd * AISLE, FY, r.get_center().y)] if i < 2 else [Vector3(sd * AISLE, FY, r.end.y), Vector3(sd * AISLE, FY, r.get_center().y)])
		mids.append(mid)
		if i % 2 == 1:
			link(mid, mids[i - 1])
		for k in 6:
			var q := Vector3(sd * float([3.6, 15.0, 21.4][k % 3]), FY, r.position.y + (4.3 if k < 3 else hz - 4.3))
			_podium(q, show, free, mid, Vector3(q.x, FY, r.get_center().y), 0.6 if k < 3 else PI - 0.6)
			free += 1
		kit.lamp(Vector3(sd * 12.5, h - 0.8, r.get_center().y), 17.0, 1.4, light)
		for lx: float in [-6.0, 0.0, 6.0]:
			kit.glow(Vector3(sd * 12.5 + lx - 0.12, h - 0.06, r.position.y + 1.0), Vector3(sd * 12.5 + lx + 0.12, h - 0.01, r.end.y - 1.0), light)
		if i == 0:
			man(Vector3(sd * 22.0, FY, r.get_center().y), -sd * PI * 0.5, "idle", "guide")
		man(Vector3(sd * 1.6, FY, r.position.y + 1.2), PI, "idle", "guard")
		if vip:
			_vip(sd * AISLE, r.position.y, show, mid)
	if has("light"):
		info["show"] = kit.lamps.duplicate()
	trees(-hw + 2.0, -hx - 3.0, -hd + 3.0, hd - 4.0)
	trees(hx + 3.0, hw - 2.0, -hd + 3.0, hd - 4.0)
	parked(-14.5, z1 + 6.0, int((hd - 4.0 - z1 - 6.0) / 3.0), PI * 0.5)

func _podium(q: Vector3, show: Array, i: int, at: int, stand: Vector3, yaw: float) -> void:
	kit.cyl(q, q + Vector3(0, 0.2, 0), 3.1, Color(0.9, 0.9, 0.92), "gloss", 28)
	kit.cyl(q + Vector3(0, 0.02, 0), q + Vector3(0, 0.1, 0), 3.16, acc.lerp(light, 0.4), "glow", 28)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), q + Vector3(0, 0.1, 0)), Vector3(4.4, 0.2, 4.4))
	if i >= show.size():
		kit.text("Место для машины", q + Vector3(0, 1.3, 0), 0.34, Color(0.75, 0.76, 0.8), 0.0 if q.z < stand.z else PI, 24.0)
		return
	var m := String(show[i])
	cars.append({"key": "m%d" % i, "pos": q + Vector3(0, 0.2, 0), "yaw": yaw, "far": false, "rec": exhibit(b, m)})
	var fz := signf(stand.z - q.z)
	var bp := q + Vector3(0, 0, fz * 3.7)
	kit.beam(bp, bp + Vector3(0, 0.9, 0), 0.06, STEEL)
	kit.box_t(Transform3D(Basis(Vector3.RIGHT, fz * 0.5), bp + Vector3(0, 0.98, 0)), Vector3(1.3, 0.05, 0.6), DARK)
	var t := kit.text("%s\n%s" % [CarMarket.title({"model": m}), Firm.car_line(m)], bp + Vector3(0, 1.07, fz * 0.02), 0.15, WHITE, 0.0, 12.0, true, 1.2)
	t.basis = Basis(Vector3.UP, 0.0 if fz > 0.0 else PI) * Basis(Vector3.RIGHT, -0.5 * 1.0 - 0.5)
	spot(stand + Vector3(rng.randf_range(-0.8, 0.8), 0, fz * -0.6), 0.0 if fz > 0.0 else PI, ["idle", "talk", "phone"][i % 3], at, "look", 11.0)

## the paint of a car in the museum: its own when it is the player's
static func exhibit(b_: Dictionary, m: String) -> Dictionary:
	for r: Dictionary in Game.owned_vehicles:
		if String(r["model"]) == m:
			return r
	var g := RandomNumberGenerator.new()
	g.seed = hash(m + String(b_["name"]))
	return {"model": m, "color": Color.from_hsv(g.randf(), g.randf_range(0.0, 0.85), g.randf_range(0.25, 0.95)).to_html(false)}

func _vip(x: float, z: float, show: Array, from: int) -> void:
	var r := Rect2(x - 12.0, z - 12.0, 24.0, 12.0)
	var keep := wall
	wall = Color(0.09, 0.08, 0.11)
	shell(r, 5.0, {"f": [[x - 1.6, x + 1.6, 3.0]]}, Color(0.05, 0.05, 0.07), true, false)
	wall = keep
	kit.text("VIP", Vector3(x, 3.6, z + 0.2), 0.8, Color(1.0, 0.82, 0.35), 0.0, 60.0, true)
	var at := chain(from, [Vector3(x, FY, z + 1.6), Vector3(x, FY, z - 2.0)])
	for k in 3:
		_podium(Vector3(x - 7.8 + k * 7.8, FY, z - 7.4), show, n("hall") * 6 + k, at, Vector3(x - 7.8 + k * 7.8, FY, z - 2.4), 0.6)
		if n("hall") * 6 + k < show.size():
			(cars.back() as Dictionary)["turn"] = true
		kit.lamp(Vector3(x - 7.8 + k * 7.8, 4.4, z - 6.0), 6.5, 2.2, light)
	for k2 in 2:
		man(Vector3(x - 2.6 + k2 * 5.2, FY, z + 1.0), PI, "idle", "guard")

# ================================================================== on the islands: restaurant, spa, villas, beach club
func _cafe() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 4.0
	var z1 := z0 + 18.0
	shell(Rect2(-14, z0, 28, 18), 4.4, {"f": [[-1.6, 1.6, 2.8]]}, WOOD.lightened(0.15))
	doors(0, z1)
	board(Vector3(0, 5.6, z1 + 0.6), 22.0, 1.3)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 3.0), Vector3(0, FY, z1 - 2.5)])
	kit.wall_x(-14, 14, z0 + 5.4, 4.4, wall.lightened(0.15), [[-6, 6, 2.3]], 0.2)
	counter(-6, 6, z0 + 5.4)
	kit.box(Vector3(-8, FY, z0 + 0.3), Vector3(8, 1.0, z0 + 1.2), STEEL, true, "metal")
	for k in 3:
		man(Vector3(-4 + k * 4.0, FY, z0 + 2.6), PI, "work", "cook")
		kit.box(Vector3(-4.4 + k * 4, 1.0, z0 + 0.5), Vector3(-3.6 + k * 4, 1.25, z0 + 1.1), DARK, false, "metal")
	for i in 5:
		for j in 2:
			if i != 2 or j == 1:
				table(Vector3(-11 + i * 5.5, FY, z0 + 9.0 + j * 5.2), inn)
	man(Vector3(3.0, FY, z0 + 7.2), PI, "idle", "waiter")
	man(Vector3(-8.4, FY, z0 + 11.4), -PI * 0.5, "idle", "waiter")
	act("eat", Vector3(0, FY, z0 + 6.8), 2.4, "Пообедать" + ("" if own else " — $55"), func() -> void: FirmBuild.treat(0 if own else 55, 80.0, "Свежая рыба с лимоном", "eat", 3.0))
	office(Vector3(11.6, FY, z0 + 7.0))
	kit.lamp(Vector3(-6, 3.8, z0 + 11.0), 12.0, 1.1, light)
	kit.lamp(Vector3(7, 3.8, z0 + 11.0), 12.0, 1.1, light)
	if has("bar"):
		counter(-13.4, -9.6, z0 + 7.0)
		man(Vector3(-11.5, FY, z0 + 6.2), PI, "idle", "barman")
		act("bar", Vector3(-11.5, FY, z0 + 8.2), 1.8, "Сок из манго" + ("" if own else " — $9"), func() -> void: FirmBuild.treat(0 if own else 9, 15.0, "Холодный, свежий", "eat", 2.0))
	if has("terrace"):
		kit.box(Vector3(-22, 0, z1 + 2.6), Vector3(-3, 0.16, z1 + 16.0), WOOD)
		kit.box(Vector3(3, 0, z1 + 2.6), Vector3(22, 0.16, z1 + 16.0), WOOD)
		for sd: float in [-1.0, 1.0]:
			var tn := chain(gate, [Vector3(sd * 4.0, 0.1, z1 + 9.0)])
			for i2 in 3:
				for j2 in 2:
					var q := Vector3(sd * (7.0 + i2 * 5.6), 0.16, z1 + 5.6 + j2 * 6.6)
					table(q, tn)
					IsleBuild._umbrella(kit, q, acc if (i2 + j2) % 2 == 0 else WHITE)
		man(Vector3(4.4, 0.16, z1 + 5.0), PI, "idle", "waiter")
	if has("music"):
		kit.cyl(Vector3(0, 0, hd - 9.0), Vector3(0, 0.45, hd - 9.0), 2.8, WOOD.darkened(0.3), "matte", 18, true)
		man(Vector3(0, 0.45, hd - 9.0), PI, "dance", "artist")
		kit.beam(Vector3(0, 0.45, hd - 9.9), Vector3(0, 1.9, hd - 9.9), 0.04, STEEL)
		kit.lamp(Vector3(0, 3.0, hd - 9.0), 9.0, 1.4, acc.lerp(Color.WHITE, 0.4))
		info["music"] = kit.xf * Vector3(0, 1.5, hd - 9.0)
	trees(-hw + 1.5, -16.5, -hd + 1.5, z1)
	trees(16.5, hw - 1.5, -hd + 1.5, z1)
	trees(-hw + 1.5, -23.0, z1 + 2.0, hd - 3.0)
	trees(23.0, hw - 1.5, z1 + 2.0, hd - 3.0)

func _spa() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 4.0
	var z1 := z0 + 16.0
	shell(Rect2(-14, z0, 28, 16), 4.2, {"f": [[-1.6, 1.6, 2.8]]}, Color(0.75, 0.72, 0.66))
	doors(0, z1)
	board(Vector3(0, 5.4, z1 + 0.6), 22.0, 1.3)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 3.0), Vector3(0, FY, z1 - 2.5)])
	counter(-2.0, 2.0, z0 + 6.4)
	man(Vector3(0, FY, z0 + 5.5), PI, "idle", "admin")
	spot(Vector3(0.8, FY, z0 + 7.7), 0.0, "talk", inn, "desk", 8.0)
	office(Vector3(-1.0, FY, z0 + 7.7))
	kit.wall_z(z0, z1, -5.0, 4.2, wall, [[z1 - 5.0, z1 - 2.6, 2.6]], 0.2)
	kit.wall_z(z0, z1, 5.0, 4.2, wall, [[z1 - 5.0, z1 - 2.6, 2.6]], 0.2)
	var li := chain(inn, [Vector3(-4.0, FY, z1 - 3.8), Vector3(-7.0, FY, z1 - 3.8)])
	var ri := chain(inn, [Vector3(4.0, FY, z1 - 3.8), Vector3(7.0, FY, z1 - 3.8)])
	for k in (4 if has("massage") else 1):
		var q := Vector3(-11.5 + (k % 2) * 3.6, FY, z0 + 3.6 + (k / 2) * 5.0)
		kit.box(q + Vector3(-0.4, 0, -1.0), q + Vector3(0.4, 0.7, 1.0), WHITE)
		man(q + Vector3(0.9, 0, 0), PI * 0.5, "work", "master")
		spot(q + Vector3(-0.9, 0, 1.4), PI, "idle", li, "spa", 18.0)
	act("massage", Vector3(-9.0, FY, z1 - 3.8), 2.4, "Массаж" + ("" if own else " — $90"), func() -> void: FirmBuild.treat(0 if own else 90, 100.0, "Как заново родились"))
	if has("sauna"):
		for k2 in 3:
			var qx := Vector3(9.6, 0, z0 + 2.6 + k2 * 3.6)
			kit.box(qx + Vector3(-1.4, FY, -1.6), qx + Vector3(4.2, 2.7, 1.6), [WOOD, Color(0.35, 0.5, 0.55), WOOD.darkened(0.25)][k2])
			kit.pane(qx + Vector3(-1.46, FY, -0.6), qx + Vector3(-1.4, 2.2, 0.6), Color(1.0, 0.65, 0.3, 0.55), false)
			steam(Vector3(9.0, 2.7, z0 + 2.6 + k2 * 3.6))
		act("sauna", Vector3(7.0, FY, z0 + 6.0), 2.4, "Сауна" + ("" if own else " — $40"), func() -> void: FirmBuild.treat(0 if own else 40, 60.0, "Жарко! Зато бодрит"))
		spot(Vector3(6.6, FY, z0 + 7.6), PI * 0.5, "idle", ri, "spa", 10.0)
	kit.lamp(Vector3(0, 3.6, z0 + 9.0), 12.0, 1.0, light)
	if has("pools"):
		for k3 in 3:
			var c := Vector3(-16.0 + k3 * 16.0, 0, z1 + 13.0)
			var rr: float = [3.6, 4.6, 3.6][k3]
			pool(Rect2(c.x - rr, c.z - rr * 0.8, rr * 2, rr * 1.6), 0.8)
			steam(c + Vector3(0, 1.2, 0))
			var pn := chain(gate, [Vector3(c.x, 0.05, c.z + rr * 0.8 + 5.4), Vector3(c.x, 0.9, c.z + rr * 0.8 + 1.2)])
			spot(Vector3(c.x + 1.6, 0.9, c.z + rr * 0.8 + 1.2), 0.0, "talk", pn, "pool", 14.0)
			kit.person(Vector3(c.x - rr * 0.4, 0.1, c.z), PI * 0.5, "idle", "beach", "th%d" % k3)
			act("dip%d" % k3, Vector3(c.x, 0.9, c.z + rr * 0.8 + 0.8), 2.0, "Окунуться", func() -> void: FirmBuild.treat(0, 50.0, "Тёплая вода снимает усталость"))
	if has("garden"):
		kit.paint(Rect2(-hw + 2, -hd + 3, 12, 20), 0.08, Color(0.82, 0.79, 0.7))
		for k4 in 7:
			var g := Vector3(-hw + 3.6 + (k4 % 3) * 3.6, 0.1, -hd + 5.0 + k4 * 2.5)
			kit.ball(g, Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.4, 0.9), rng.randf_range(0.5, 1.0)), Color(0.42, 0.43, 0.42))
	else:
		trees(-hw + 1.5, -16.5, -hd + 1.5, z1)
	trees(16.5, hw - 1.5, -hd + 1.5, z1)

func _villas() -> void:
	yard()
	pylon()
	var gate := street()
	var hub := chain(gate, [Vector3(0, 0.05, 4.0), Vector3(0, 0.05, -10.0)])
	for i in maxi(n("villa"), 1):
		var sd := -1.0 if i % 2 == 0 else 1.0
		var c := Vector3(sd * 16.5, 0, -14.5 if i < 2 else 9.5)
		_one_villa(c, sd, i, hub if i < 2 else hub - 1)
	kit.box(Vector3(-2.2, 0, -hd + 3.0), Vector3(2.2, 3.0, -hd + 7.0), wall)
	kit.box(Vector3(-2.6, 3.0, -hd + 2.6), Vector3(2.6, 3.3, -hd + 7.6), acc)
	kit.text("ПРИЁМ ГОСТЕЙ", Vector3(0, 2.6, -hd + 7.05), 0.4, DARK, 0.0, 50.0, false, 4.0)
	man(Vector3(1.4, 0.05, -hd + 8.0), PI, "idle", "admin")
	office(Vector3(-0.8, 0.05, -hd + 8.4))
	for k in 5:
		prop("palm", Vector3(-3.6 + (k % 2) * 7.2, 0, -hd + 13.0 + k * 7.0), 0.9)
	kit.lamp(Vector3(0, 3.0, 0), 14.0, 0.8, light)

func _one_villa(c: Vector3, sd: float, i: int, at: int) -> void:
	var x0 := c.x - 6.0
	var x1 := c.x + 6.0
	var z0 := c.z - 5.0
	var z1 := c.z + 4.0
	var side := x0 if sd > 0.0 else x1          # the side with the terrace looks at the middle of the plot
	kit.flat(Rect2(x0, z0, 12, 9), FY, WOOD.lightened(0.2), "gloss", 0.6)
	kit.wall_x(x0, x1, z0, 3.3, wall, [], 0.25)
	kit.wall_x(x0, x1, z1, 3.3, wall, [], 0.25)
	kit.wall_z(z0, z1, x1 if sd > 0.0 else x0, 3.3, wall, [], 0.25)
	for q: Array in [[z0, z0 + 3.4], [z0 + 5.8, z1]]:
		kit.pane(Vector3(side - 0.05, FY, float(q[0])), Vector3(side + 0.05, 3.3, float(q[1])))
	IsleBuild._roof(kit, Vector3(c.x, 3.3, c.z - 0.5), 7.2, 5.8, 1.9, acc if i % 2 == 0 else acc.darkened(0.2))
	kit.inside.append(AABB(Vector3(x0, -0.5, z0), Vector3(12, 3.8, 9)))
	var dx := -sd
	kit.box(Vector3(side, 0, z0), Vector3(side + dx * 3.4, FY, z1), WOOD)
	# bed, sofa, bath
	var bx := c.x + sd * 3.6
	kit.box(Vector3(bx - 1.2, FY, z0 + 0.4), Vector3(bx + 1.2, 0.55, z0 + 3.0), Color(0.3, 0.22, 0.17))
	kit.box(Vector3(bx - 1.1, 0.55, z0 + 0.5), Vector3(bx + 1.1, 0.72, z0 + 3.0), WHITE, false)
	kit.box(Vector3(bx - 1.1, 0.72, z0 + 1.7), Vector3(bx + 1.1, 0.77, z0 + 3.0), acc, false)
	sofa(Vector3(c.x, FY, z1 - 0.9), 0.0, Color(0.85, 0.82, 0.76))
	kit.plant(Vector3(c.x + sd * 5.2, FY, z1 - 0.9))
	kit.lamp(Vector3(c.x, 2.8, c.z), 8.0, 0.9, light)
	var t := chain(at, [Vector3(side + dx * 4.4, 0.05, c.z - 0.4), Vector3(side + dx * 1.8, FY, c.z - 0.4)])
	spot(Vector3(side + dx * 1.8, FY, z1 - 1.2), sd * PI * 0.5, "phone", t, "rest", 26.0)
	spot(Vector3(side - dx * 2.0, FY, c.z - 0.4), sd * PI * 0.5, "idle", t, "gone", 20.0)
	IsleBuild._lounger(kit, Vector3(side + dx * 1.8, FY, z0 + 1.2), PI)
	if has("butler"):
		man(Vector3(side + dx * 0.9, FY, z0 + 3.0), sd * PI * 0.5, "idle", "butler")
	if has("pool"):
		pool(Rect2(c.x - 3.6, z1 + 3.4, 7.2, 3.4), 0.8)
	if own:
		act("nap%d" % i, Vector3(c.x + sd * 1.6, FY, z0 + 2.0), 1.6, "Отдохнуть в вилле", func() -> void:
			Game.skip_hours(3.0)
			FirmBuild.treat(0, 100.0, "Шум волн, тишина… Прошло три часа"))

func _beach() -> void:
	DealerBuild.ground(kit, p, acc, Color(0.86, 0.78, 0.6))
	pylon()
	var gate := street()
	var way := chain(gate, [Vector3(0, 0.05, 8.0), Vector3(0, 0.05, -2.0), Vector3(0, 0.05, -13.0)])
	for i in 6:
		for j in 3:
			if i == 2 or i == 3:
				continue
			var q := Vector3(-24.0 + i * 9.6, 0.05, -9.0 + j * 7.0)
			IsleBuild._umbrella(kit, q, [acc, WHITE, acc.lightened(0.35)][(i + j) % 3])
			for sx: float in [-1.0, 1.0]:
				IsleBuild._lounger(kit, q + Vector3(sx * 1.1, 0, 0), PI)
			if (i * 3 + j) % 2 == 0:
				kit.person(q + Vector3(1.1, 0, 0), 0.0, "lie", "beach", "bl%d%d" % [i, j])
			spot(q + Vector3(-2.2, 0, 0.6), 0.0, ["sit_ground", "talk", "idle"][j], way - 1, "sun", 22.0)
	# the house of the club
	kit.box(Vector3(-5, 0, -hd + 3.0), Vector3(5, 3.2, -hd + 9.0), wall)
	IsleBuild._roof(kit, Vector3(0, 3.2, -hd + 6.0), 6.4, 4.4, 1.8, IsleBuild.THATCH)
	board(Vector3(0, 2.6, -hd + 9.2), 9.0, 0.8)
	office(Vector3(-1.0, 0.05, -hd + 10.4))
	man(Vector3(3.0, 0.05, -hd + 10.0), PI, "idle", "waiter")
	if has("bar"):
		var bc := Vector3(-17.0, 0, -hd + 7.0)
		counter(bc.x - 3.4, bc.x + 3.4, bc.z + 1.8, 0.05, IsleBuild.DARKWOOD)
		IsleBuild._roof(kit, bc + Vector3(0, 2.9, 0), 5.4, 3.6, 1.8, IsleBuild.THATCH)
		for sx2: float in [-4.4, 4.4]:
			for sz: float in [-2.6, 2.6]:
				kit.cyl(bc + Vector3(sx2, 0, sz), bc + Vector3(sx2, 3.0, sz), 0.1, IsleBuild.DARKWOOD, "matte", 6, true)
		man(bc + Vector3(0, 0.05, 0.8), PI, "idle", "barman")
		var bn := chain(way, [bc + Vector3(4.0, 0.05, 4.4)])
		spot(bc + Vector3(-1.6, 0.05, 2.9), 0.0, "talk", bn, "drink", 14.0)
		spot(bc + Vector3(1.6, 0.05, 2.9), 0.0, "idle", bn, "drink", 12.0)
		act("cocos", bc + Vector3(0, 0.05, 3.0), 2.2, "Кокос со льдом" + ("" if own else " — $9"), func() -> void: FirmBuild.treat(0 if own else 9, 20.0, "Освежает", "eat", 2.0))
	if has("lounge"):
		for k in 3:
			var lc := Vector3(hw - 6.0, 0, -hd + 8.0 + k * 9.0)
			for sx3: float in [-2.0, 2.0]:
				for sz3: float in [-2.0, 2.0]:
					kit.cyl(lc + Vector3(sx3, 0, sz3), lc + Vector3(sx3, 2.6, sz3), 0.08, WHITE, "matte", 6, true)
			kit.box(lc + Vector3(-2.2, 2.6, -2.2), lc + Vector3(2.2, 2.72, 2.2), WHITE, false)
			kit.box(lc + Vector3(-1.9, 0, -1.9), lc + Vector3(1.9, 0.16, 1.9), WOOD)
			sofa(lc + Vector3(0.9, 0.16, 0), -PI * 0.5, acc)
			var ln := chain(way - 1, [lc + Vector3(-3.6, 0.05, 0)])
			spot(lc + Vector3(0.8, 0.16, 0.5), -PI * 0.5, "sit", ln, "rest", 30.0)
	if has("stage"):
		kit.box(Vector3(8.0, 0, -hd + 3.0), Vector3(18.0, 0.9, -hd + 10.0), DARK)
		for sx4: float in [8.2, 17.8]:
			kit.beam(Vector3(sx4, 0.9, -hd + 9.6), Vector3(sx4, 5.6, -hd + 9.6), 0.25, STEEL)
			kit.box(Vector3(sx4 - 0.7, 0.9, -hd + 8.0), Vector3(sx4 + 0.7, 3.2, -hd + 9.0), DARK)
		kit.beam(Vector3(8.2, 5.6, -hd + 9.6), Vector3(17.8, 5.6, -hd + 9.6), 0.25, STEEL)
		for k2 in 5:
			kit.ball(Vector3(9.4 + k2 * 1.9, 5.3, -hd + 9.6), Vector3(0.22, 0.22, 0.22), Color.from_hsv(k2 * 0.2, 0.8, 1.0), "glow")
		for k3 in 2:
			man(Vector3(12.0 + k3 * 2.4, 0.9, -hd + 7.0), PI, "dance", "artist")
		kit.lamp(Vector3(13, 4.6, -hd + 10.0), 13.0, 1.6, Color(1.0, 0.6, 0.9))
		var sn := chain(way, [Vector3(11.0, 0.05, -hd + 14.0)])
		for k4 in 4:
			spot(Vector3(9.6 + k4 * 2.2, 0.05, -hd + 13.0 + (k4 % 2) * 1.6), 0.0, "dance", sn, "dance", 24.0)
		act("dance", Vector3(13, 0.05, -hd + 12.6), 2.6, "Танцевать", func() -> void: GameWorld.instance.player.play_emote("dance", 12.0))
		info["music"] = kit.xf * Vector3(13, 2.0, -hd + 8.0)
	if has("sport"):
		for k5 in 5:
			kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(-hw + 4.0 + k5 * 0.9, 1.2, 14.0)), Vector3(0.6, 2.4, 0.09), Color.from_hsv(k5 * 0.17, 0.7, 0.9))
		kit.beam(Vector3(-hw + 3.0, 1.4, 13.8), Vector3(-hw + 8.6, 1.4, 13.8), 0.08, WOOD)
		for k6 in 2:
			var jp := Vector3(-hw + 11.0 + k6 * 2.4, 0.05, 14.0)
			kit.box(jp + Vector3(-0.5, 0.1, -1.4), jp + Vector3(0.5, 0.65, 1.4), [acc, WHITE][k6], true, "gloss")
			kit.box(jp + Vector3(-0.25, 0.65, -0.2), jp + Vector3(0.25, 0.95, 1.1), DARK, false)
			kit.beam(jp + Vector3(-0.4, 1.1, -0.5), jp + Vector3(0.4, 1.1, -0.5), 0.06, DARK)
	man(Vector3(-3.2, 0.05, 2.0), 0.4, "idle", "guard")
	for k7 in 8:
		prop("palm", Vector3((-1.0 if k7 % 2 == 0 else 1.0) * (hw - 2.4), 0, -hd + 6.0 + (k7 / 2) * 12.0), 1.0)
	kit.lamp(Vector3(0, 3.0, 0), 16.0, 0.8, light)
