class_name IsleBuild
extends RefCounted
## What is built by hand on the islands: harbours, the tower of Аврора, villas over the lagoon, the temple in the jungle,
## the crater and the hot springs, and the ruins on the island where nobody lives. Every part is one BuildKit.

const WOOD := Color(0.5, 0.37, 0.25)
const DARKWOOD := Color(0.33, 0.23, 0.16)
const STONE := Color(0.55, 0.53, 0.47)
const MOSS := Color(0.36, 0.42, 0.27)
const RUST := Color(0.42, 0.22, 0.13)
const WHITE := Color(0.95, 0.95, 0.93)
const THATCH := Color(0.68, 0.55, 0.33)

static func parts(id: String) -> Array:
	match id:
		"aurora": return ["port", "tower", "hill", "beach:-3000:13260", "beach:-1700:13230"]
		"sapphire": return ["port", "lagoon", "club", "beach:12200:560", "beach:13000:530"]
		"palma": return ["port", "temple", "falls", "beach:-11900:2540", "beach:-10700:2500"]
		"fuego": return ["port", "crater", "springs", "beach:11000:-9010"]
		"wild": return ["port", "village", "radar", "wreck", "strip", "bunker"]
	return ["port", "roads"] if PrivateIsles.DATA.has(id) else ["port"]

static func build(isle: String, part: String, gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var q := part.split(":")
	match q[0]:
		"port": return _port(isle, gen, world, col)
		"roads": return _roads(isle, gen, col)
		"tower": return _tower(gen, world, col)
		"hill": return _hill(gen, col)
		"lagoon": return _lagoon(gen, world, col)
		"club": return _club(gen, col)
		"beach": return _beach(gen, col, Vector2(float(q[1]), float(q[2])))
		"temple": return _temple(gen, col)
		"falls": return _falls(gen, col)
		"crater": return _crater(gen, col)
		"springs": return _springs(gen, world, col)
		"village": return _village(gen, world, col)
		"radar": return _radar(gen, world, col)
		"wreck": return _wreck(gen, world, col)
		"strip": return _strip(gen, col)
		"bunker": return _bunker(gen, world, col)
	return BuildKit.new(Transform3D.IDENTITY, col)

## the roads of an island that can be bought: asphalt over the ground, lines, lamps; the one to the sea ends at the pier
static func _roads(isle: String, gen: WorldGen, col: StaticCollider) -> BuildKit:
	var c: Vector2 = Isles.by_id(isle)["c"]
	var k := BuildKit.new(Transform3D(Basis(), Vector3(c.x, 0, c.y)), col)
	var end := (pier(gen, isle)["p"] as Vector2) - c
	var w := PrivateIsles.ROAD_W
	var seen := {}
	for pl: Array in PrivateIsles.DATA[isle]["roads"]:
		for i in pl.size() - 1:
			var a: Vector2 = pl[i]
			var b: Vector2 = pl[i + 1]
			if absf(b.x - end.x) < 1.0 and b.y > end.y - 5.0:
				b.y = end.y - 5.0
			var d := (b - a).normalized()
			var ln := a.distance_to(b)
			var t := -w * 0.5
			while t < ln + w * 0.5 - 0.1:
				var n := minf(t + 8.0, ln + w * 0.5)
				var p := a + d * t
				var q := a + d * n
				var p3 := Vector3(p.x, gen.height_at(c.x + p.x, c.y + p.y), p.y)
				var q3 := Vector3(q.x, gen.height_at(c.x + q.x, c.y + q.y), q.y)
				var xf := Transform3D(Basis.looking_at(q3 - p3), (p3 + q3) * 0.5)
				k.box_t(xf.translated_local(Vector3(0, 0.0, 0)), Vector3(w, 0.13, p3.distance_to(q3) + 0.05), Color(0.2, 0.205, 0.215))
				if t > 6.0 and n < ln - 6.0:
					k.box_t(xf.translated_local(Vector3(0, 0.063, 0)), Vector3(0.16, 0.014, 3.6), Color(0.86, 0.86, 0.82))
				t = n
			var s := 20.0
			while s < ln - 8.0:
				var at := a + d * s + Vector2(-d.y, d.x) * (w * 0.5 + 0.7)
				var key := Vector2i(at / 14.0)
				if not seen.has(key):
					seen[key] = true
					var y := gen.height_at(c.x + at.x, c.y + at.y)
					k.cyl(Vector3(at.x, y, at.y), Vector3(at.x, y + 4.6, at.y), 0.07, Color(0.16, 0.17, 0.19), "metal", 6, true)
					k.ball(Vector3(at.x, y + 4.75, at.y), Vector3(0.26, 0.26, 0.26), Color(1.0, 0.9, 0.7), "glow")
				s += 44.0
	return k

static func _kit(gen: WorldGen, p: Vector2, yaw: float, col: StaticCollider, y := NAN) -> BuildKit:
	return BuildKit.new(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gen.height_at(p.x, p.y) if is_nan(y) else y, p.y)), col)

## the ground under a point of the kit, in the kit's own height
static func _g(k: BuildKit, gen: WorldGen, x: float, z: float) -> float:
	var w := k.xf * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - k.xf.origin.y

## metres from p along d to the place where the beach is `lvl` high
static func shore(gen: WorldGen, p: Vector2, d: Vector2, lvl := 1.6) -> float:
	var s := -200.0
	while s < 700.0:
		var q := p + d * s
		if gen.height_at(q.x, q.y) < lvl and s > -199.0:
			return s
		s += 4.0
	return 0.0

## smoke over the crater, steam over the springs, the mist of the waterfall
static func puffs(kind: String, p: Vector3) -> GPUParticles3D:
	var big := kind == "smoke"
	var g := GPUParticles3D.new()
	g.amount = 26 if big else 14
	g.lifetime = 14.0 if big else 3.6
	g.preprocess = g.lifetime
	g.position = p
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 30.0 if big else (4.0 if kind == "steam" else 3.0)
	pm.direction = Vector3(0.25 if big else 0.0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 7.0 if big else 0.4
	pm.initial_velocity_max = 13.0 if big else 1.1
	pm.gravity = Vector3(1.2, 0.3, 0.5) if big else Vector3.ZERO
	pm.scale_min = 0.7
	pm.scale_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	var gr := Gradient.new()
	var c := Color(0.33, 0.3, 0.3) if big else Color(0.95, 0.97, 1.0)
	gr.set_color(0, Color(c, 0.0))
	gr.set_color(1, Color(c, 0.0))
	gr.add_point(0.25, Color(c, 0.4 if big else 0.22))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (46.0 if big else 3.2)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if not big else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var rt := GradientTexture2D.new()
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	rt.width = 64
	rt.height = 64
	var rg := Gradient.new()
	rg.set_color(0, Color.WHITE)
	rg.set_color(1, Color(1, 1, 1, 0))
	rt.gradient = rg
	m.albedo_texture = rt
	q.material = m
	g.draw_pass_1 = q
	g.visibility_range_end = 5000.0 if big else 160.0
	g.visibility_aabb = AABB(Vector3(-90, -20, -90), Vector3(260, 260, 260)) if big else AABB(Vector3(-8, -3, -8), Vector3(16, 12, 16))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

# ------------------------------------------------------------------ harbours
## where the pier of an island begins, which way it points and how long it is
static func pier(gen: WorldGen, isle: String) -> Dictionary:
	var s := Isles.by_id(isle)
	if s.is_empty():
		return {}
	var p := Vector2.ZERO
	var d := Vector2.ZERO
	if s.has("port"):
		p = s["port"][0]
		d = (s["port"][1] as Vector2).normalized()
	else:
		p = s["c"]
		d = Vector2(0, 1)
	var a := shore(gen, p, d, 2.3) if s.has("port") else shore(gen, p + d * float((s["r"] as Vector2).y) * 0.6, d, 2.3) + float((s["r"] as Vector2).y) * 0.6
	var b := a
	while b < a + 260.0 and gen.height_at((p + d * b).x, (p + d * b).y) > -5.0:
		b += 5.0
	return {"p": p + d * (a - 6.0), "d": d, "len": clampf(b - a + 46.0, 70.0, 250.0), "yaw": atan2(d.x, d.y)}

static func _port(isle: String, gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var q := pier(gen, isle)
	var k := _kit(gen, q["p"], float(q["yaw"]), col, 0.0)
	var ln: float = q["len"]
	var big := isle in ["aurora", "sapphire", "palma", "fuego"]
	var old := isle == "wild"
	var w := 9.0 if big else 4.0
	var y := 2.2
	var c := WOOD if not old else DARKWOOD
	var first := _g(k, gen, 0, 0)
	# the way up on to the deck
	k.box_t(Transform3D(Basis(Vector3.RIGHT, atan2(first - y, 7.0)), Vector3(0, (first + y) * 0.5 - 0.2, 0.5)), Vector3(w, 0.4, 7.6), c, true)
	k.box(Vector3(-w * 0.5, y - 0.4, 4.0), Vector3(w * 0.5, y, ln), c)
	for z in range(6, int(ln), 1 if big else 2):
		k.paint(Rect2(-w * 0.5, z, w, 0.05), y + 0.006, c * 0.6)
	for z2 in range(8, int(ln), 12):
		for x: float in [-w * 0.5 + 0.4, w * 0.5 - 0.4]:
			k.cyl(Vector3(x, minf(_g(k, gen, x, z2), -1.0) - 1.0, z2), Vector3(x, y + (0.9 if z2 % 24 == 8 else 0.0), z2), 0.22, DARKWOOD)
	if big:
		for z3 in range(16, int(ln), 24):
			for x2: float in [-w * 0.5 + 0.5, w * 0.5 - 0.5]:
				k.beam(Vector3(x2, y, z3), Vector3(x2, y + 4.2, z3), 0.12, Color(0.2, 0.24, 0.27))
				k.glow(Vector3(x2 - 0.2, y + 4.2, z3 - 0.2), Vector3(x2 + 0.2, y + 4.5, z3 + 0.2), Color(1.0, 0.93, 0.75))
		# side jetties with boats
		var n := 0
		for z4 in range(36, int(ln) - 20, 26):
			for sd: float in [-1.0, 1.0]:
				k.box(Vector3(sd * w * 0.5, y - 0.9, z4 - 1.2), Vector3(sd * (w * 0.5 + 16.0), y - 0.6, z4 + 1.2), c)
				k.box_t(Transform3D(Basis(Vector3(0, 0, 1), -sd * 0.29), Vector3(sd * (w * 0.5 + 1.0), y - 0.45, z4)), Vector3(2.4, 0.2, 2.4), c, true)
				for x3 in [6.0, 15.0]:
					k.cyl(Vector3(sd * (w * 0.5 + x3), minf(_g(k, gen, sd * (w * 0.5 + x3), z4), -1.0) - 1.0, z4 + 1.0), Vector3(sd * (w * 0.5 + x3), y, z4 + 1.0), 0.18, DARKWOOD)
				var at := Vector3(sd * (w * 0.5 + 10.0), 0.4, z4 + 6.0)
				if _g(k, gen, at.x, at.z) < -1.6 and n < (6 if isle == "sapphire" else 3):
					n += 1
					k.moving.append({"model": ["mako", "jetski"][n % 2] if isle != "palma" else "mako", "pos": k.xf * at, "yaw": float(q["yaw"]) + PI * 0.5 * sd})
		# the harbour office with its big sign
		var gy := maxf(_g(k, gen, 14.0, -16.0), _g(k, gen, 24.0, -10.0))
		k.box(Vector3(10, gy - 2.0, -20), Vector3(26, gy + 0.2, -8), Color(0.6, 0.6, 0.58))
		k.box(Vector3(11, gy + 0.2, -19), Vector3(25, gy + 4.0, -9), WHITE)
		k.box(Vector3(10.4, gy + 4.0, -19.6), Vector3(25.6, gy + 4.4, -8.4), Color(0.15, 0.35, 0.5))
		for x4 in 4:
			k.pane(Vector3(12.2 + x4 * 3.2, gy + 1.2, -8.98), Vector3(14.2 + x4 * 3.2, gy + 3.0, -8.92), Color(0.2, 0.35, 0.45, 0.8), false)
		k.text("ПОРТ «%s»" % String(Isles.by_id(isle)["town_name"]).to_upper(), Vector3(18, gy + 5.2, -9.0), 1.3, WHITE, 0.0, 400.0, true)
		k.text("ПОРТ «%s»" % String(Isles.by_id(isle)["town_name"]).to_upper(), Vector3(18, gy + 5.2, -9.1), 1.3, WHITE, PI, 400.0, true)
	else:
		var at2 := Vector3(w * 0.5 + 3.0, 0.4, ln - 12.0)
		if not old:
			k.moving.append({"model": "mako", "pos": k.xf * at2, "yaw": float(q["yaw"])})
	return k

# ------------------------------------------------------------------ Аврора
const TOWER_Y := 142.0

static func _tower(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-2400, 11580), 0.0, col)
	var m := k.mb("matte")
	var c := Color(0.9, 0.93, 0.95)
	k.cyl(Vector3(0, -1, 0), Vector3(0, 0.5, 0), 26.0, Color(0.72, 0.74, 0.75), "matte", 40)
	k.col.add_cyl(k.xf.origin + Vector3(0, -1, 0), 26.0, 1.5)
	# three legs that grow together, a slim shaft, the disc, the needle
	for i in 3:
		var a := TAU * i / 3.0
		var foot := Vector3(cos(a) * 15.0, 0.4, sin(a) * 15.0)
		m.col = c
		m.add_cylinder(foot, Vector3(cos(a) * 3.0, 52.0, sin(a) * 3.0), 2.4, 1.6, 12, false)
		k.col.add_box(k.xf * Transform3D(Basis(), foot + Vector3(0, 2.0, 0)), Vector3(4.2, 4.0, 4.2))
	m.add_cylinder(Vector3(0, 0.5, 0), Vector3(0, 130.0, 0), 4.4, 3.0, 20, false)
	k.col.add_cyl(k.xf.origin + Vector3(0, 0.5, 0), 4.4, 130.0)
	var y := TOWER_Y
	m.add_cylinder(Vector3(0, 128.0, 0), Vector3(0, y - 0.6, 0), 3.4, 15.0, 32, false)
	k.cyl(Vector3(0, y - 0.6, 0), Vector3(0, y, 0), 15.0, Color(0.5, 0.52, 0.55), "matte", 32)
	k.col.add_cyl(k.xf.origin + Vector3(0, y - 0.8, 0), 15.0, 0.8)
	k.cyl(Vector3(0, y, 0), Vector3(0, y + 9.0, 0), 4.0, c, "matte", 20)
	k.col.add_cyl(k.xf.origin + Vector3(0, y, 0), 4.0, 9.0)
	k.cyl(Vector3(0, y + 9.0, 0), Vector3(0, y + 9.8, 0), 13.0, c, "matte", 32)
	m.col = c
	m.add_cylinder(Vector3(0, y + 9.8, 0), Vector3(0, y + 62.0, 0), 1.5, 0.15, 10, false)
	k.glow(Vector3(-0.3, y + 62.0, -0.3), Vector3(0.3, y + 62.6, 0.3), Color(1.0, 0.2, 0.15))
	for i2 in 32:
		var a2 := TAU * i2 / 32.0
		var b2 := TAU * (i2 + 1) / 32.0
		var p0 := Vector3(cos(a2) * 14.6, y, sin(a2) * 14.6)
		var p1 := Vector3(cos(b2) * 14.6, y, sin(b2) * 14.6)
		var mid := (p0 + p1) * 0.5
		var bs := Basis(Vector3.UP, -(a2 + b2) * 0.5)
		k.box_t(Transform3D(bs, mid + Vector3(0, 0.75, 0)), Vector3(0.06, 1.5, 2.88), Color(0.5, 0.75, 0.85, 0.22), true, "glass")
		k.beam(p0 + Vector3(0, 1.52, 0), p1 + Vector3(0, 1.52, 0), 0.08, Color(0.8, 0.83, 0.86))
		k.glow(p0 * Vector3(0.97, 1, 0.97) + Vector3(-0.1, 8.7, -0.1), p0 * Vector3(0.97, 1, 0.97) + Vector3(0.1, 8.95, 0.1), Color(0.6, 0.85, 1.0))
	for i3 in 4:
		var a3 := TAU * (i3 + 0.5) / 4.0
		var q := Vector3(cos(a3) * 12.8, y, sin(a3) * 12.8)
		k.cyl(q, q + Vector3(0, 1.3, 0), 0.09, Color(0.25, 0.27, 0.3), "metal")
		k.box_t(Transform3D(Basis(Vector3.UP, -a3), q + Vector3(0, 1.42, 0)), Vector3(0.5, 0.2, 0.3), Color(0.75, 0.6, 0.2), false, "metal")
	k.text("БАШНЯ «АВРОРА»", Vector3(0, 5.2, 4.7), 1.2, Color(0.75, 0.95, 1.0), 0.0, 260.0, true)
	k.box(Vector3(-1.2, 0.5, 4.2), Vector3(1.2, 3.4, 4.7), Color(0.2, 0.24, 0.28), false, "metal")
	var up := k.xf * Vector3(0, y + 0.3, 6.5)
	var down := k.xf * Vector3(0, 0.9, 7.5)
	k.point("up", Vector3(0, 0.5, 5.8), 2.6, "[E] Лифт на смотровую площадку — $15", func() -> void:
		if Game.spend(15, "Башня «Аврора»"):
			world.fade_teleport(up, PI)
		else:
			world.hud.notify("Не хватает денег: билет стоит $15"))
	k.point("down", Vector3(0, y, 5.2), 2.6, "[E] Лифт вниз", func() -> void: world.fade_teleport(down, PI))
	return k

static func _hill(gen: WorldGen, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-3620, 12350), 0.0, col)
	k.flat(Rect2(-9, -9, 18, 18), 0.35, Color(0.66, 0.6, 0.5), "matte", 2.0)
	k.box(Vector3(-9, -1.6, -9), Vector3(9, 0.34, 9), STONE)
	for sd: float in [-1.0, 1.0]:
		for h: float in [0.75, 1.25]:
			k.beam(Vector3(sd * 8.8, h, -8.8), Vector3(sd * 8.8, h, 8.8), 0.08, DARKWOOD, "matte")
		k.col.add_box(k.xf * Transform3D(Basis(), Vector3(sd * 8.8, 0.9, 0)), Vector3(0.15, 1.2, 17.6))
	for h2: float in [0.75, 1.25]:
		k.beam(Vector3(-8.8, h2, -8.8), Vector3(8.8, h2, -8.8), 0.08, DARKWOOD, "matte")
	k.col.add_box(k.xf * Transform3D(Basis(), Vector3(0, 0.9, -8.8)), Vector3(17.6, 1.2, 0.15))
	for x in [-5.0, 5.0]:
		k.box(Vector3(x - 1.0, 0.35, -4), Vector3(x + 1.0, 0.85, -3.4), WOOD)
		k.cyl(Vector3(x, 0.35, -8.0), Vector3(x, 1.6, -8.0), 0.09, Color(0.25, 0.27, 0.3), "metal")
		k.box(Vector3(x - 0.16, 1.6, -8.3), Vector3(x + 0.16, 1.82, -7.7), Color(0.75, 0.6, 0.2), false, "metal")
	return k

# ------------------------------------------------------------------ beaches
static func _umbrella(k: BuildKit, p: Vector3, c: Color) -> void:
	k.cyl(p, p + Vector3(0, 2.3, 0), 0.04, WHITE, "matte", 6)
	var m := k.mb("matte")
	m.col = c
	m.add_cylinder(p + Vector3(0, 2.0, 0), p + Vector3(0, 2.55, 0), 1.5, 0.05, 10, false)

static func _lounger(k: BuildKit, p: Vector3, yaw: float, c := WHITE) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	k.box_t(t * Transform3D(Basis(), Vector3(0, 0.3, 0.3)), Vector3(0.66, 0.1, 1.3), c)
	k.box_t(t * Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, 0.55, -0.6)), Vector3(0.66, 0.1, 0.8), c)
	for z: float in [-0.3, 0.8]:
		k.box_t(t * Transform3D(Basis(), Vector3(0, 0.14, z)), Vector3(0.6, 0.28, 0.06), Color(0.6, 0.6, 0.6))

static func _beach(gen: WorldGen, col: StaticCollider, p: Vector2) -> BuildKit:
	var s := Isles.at(p.x, p.y)
	var d := (p - (s["c"] as Vector2)).normalized()
	var a := shore(gen, p - d * 150.0, d, 1.5) - 150.0
	var at := p + d * (a - 14.0)
	var k := _kit(gen, at, atan2(d.x, d.y), col, 0.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash(p)
	var cs := [Color(0.95, 0.4, 0.3), Color(0.2, 0.6, 0.85), Color(0.98, 0.8, 0.25), Color(0.3, 0.75, 0.55), WHITE]
	for i in 14:
		var x := -62.0 + i * 9.5 + r.randf_range(-1.5, 1.5)
		var z := r.randf_range(-6.0, 3.0)
		var y := _g(k, gen, x, z)
		if y < 0.7 or y > 5.0:
			continue
		_umbrella(k, Vector3(x, y - 0.1, z), cs[r.randi() % 5])
		_lounger(k, Vector3(x - 1.1, y, z), PI + r.randf_range(-0.2, 0.2))
		_lounger(k, Vector3(x + 1.1, y, z), PI + r.randf_range(-0.2, 0.2))
		if r.randf() < 0.3:
			k.person(Vector3(x + 2.6, y, z + r.randf_range(-2, 2)), r.randf_range(-0.6, 0.6), ["idle", "talk", "sit_ground", "phone"][r.randi() % 4], "beach", "b%d" % i)
		elif r.randf() < 0.6:
			k.person(Vector3(x - 1.1, y, z), 0.0, "lie", "beach", "b%d" % i)
	# the bar on the beach
	var by := _g(k, gen, 0, -20)
	k.box(Vector3(-4, by - 1.5, -22), Vector3(4, by + 0.15, -16), WOOD)
	k.box(Vector3(-3.4, by + 0.15, -17.2), Vector3(3.4, by + 1.2, -16.6), DARKWOOD)
	for x2: float in [-3.6, 3.6]:
		for z2: float in [-21.6, -16.4]:
			k.cyl(Vector3(x2, by, z2), Vector3(x2, by + 3.0, z2), 0.1, DARKWOOD, "matte", 6, true)
	_roof(k, Vector3(0, by + 2.9, -19), 5.4, 4.2, 1.9, THATCH)
	k.person(Vector3(0, by + 0.15, -18.4), PI, "idle", "barista", "bar")
	k.point("bar", Vector3(0, by + 0.15, -15.6), 2.4, "[E] Кокос со льдом — $9", func() -> void:
		if Game.spend(9, "Пляжный бар"):
			Game.heal(15)
			GameWorld.instance.hud.notify("Освежает! Здоровье +15")
		else:
			GameWorld.instance.hud.notify("Не хватает денег"))
	return k

## a four-sided roof
static func _roof(k: BuildKit, p: Vector3, hx: float, hz: float, h: float, c: Color) -> void:
	var m := k.mb("matte")
	m.col = c
	var top := p + Vector3(0, h, 0)
	var q := [p + Vector3(-hx, 0, -hz), p + Vector3(hx, 0, -hz), p + Vector3(hx, 0, hz), p + Vector3(-hx, 0, hz)]
	for i in 4:
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % 4]
		var n := (b - a).cross(top - a).normalized()
		if n.y < 0.0:
			n = -n
		m.add_tri(a, b, top, n)
		m.col = c * 0.7
		m.add_tri(b, a, top - Vector3(0, 0.12, 0), -n)
		m.col = c

# ------------------------------------------------------------------ Сапфир
static func _lagoon(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	# a boardwalk out over the lagoon with ten villas on stilts
	var from := Vector2(11760, -1130)
	var d := Vector2(-1, 0)
	var a := shore(gen, from, d, 1.0)
	var k := _kit(gen, from + d * (a - 5.0), atan2(d.x, d.y), col, 0.0)
	var y := 2.4
	var g0 := _g(k, gen, 0, 0)
	k.box_t(Transform3D(Basis(Vector3.RIGHT, atan2(g0 - y, 6.0)), Vector3(0, (g0 + y) * 0.5 - 0.15, 0.4)), Vector3(3.2, 0.3, 6.6), WOOD, true)
	k.box(Vector3(-1.6, y - 0.3, 3.4), Vector3(1.6, y, 210), WOOD)
	for z in range(6, 210, 9):
		for x: float in [-1.4, 1.4]:
			k.cyl(Vector3(x, minf(_g(k, gen, x, z), -0.5) - 1.0, z), Vector3(x, y + 0.95, z), 0.13, DARKWOOD, "matte", 6)
		k.glow(Vector3(-1.5, y + 0.95, z - 0.08), Vector3(-1.3, y + 1.15, z + 0.08), Color(1.0, 0.9, 0.7))
	for i in 10:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var z2 := 34.0 + (i / 2) * 36.0
		_villa(k, gen, Vector3(sd * 15.0, y, z2), sd, i)
	return k

static func _villa(k: BuildKit, gen: WorldGen, p: Vector3, sd: float, i: int) -> void:
	var y := p.y
	k.box(Vector3(minf(sd * 1.6, sd * 8.0), y - 0.3, p.z - 1.1), Vector3(maxf(sd * 1.6, sd * 8.0), y, p.z + 1.1), WOOD)
	k.box(Vector3(p.x - 7, y - 0.35, p.z - 6), Vector3(p.x + 7, y + 0.02, p.z + 6), WOOD)
	for x: float in [-6.5, 0.0, 6.5]:
		for z: float in [-5.5, 5.5]:
			k.cyl(Vector3(p.x + x, minf(_g(k, gen, p.x + x, p.z + z), -0.5) - 1.0, p.z + z), Vector3(p.x + x, y - 0.3, p.z + z), 0.2, DARKWOOD, "matte", 6)
	# the house: door to the boardwalk, glass to the sea
	var inn := -sd * 6.0 + p.x          # the side of the boardwalk
	var out := sd * 2.0 + p.x
	k.wall_z(p.z - 4.4, p.z + 4.4, inn, y + 3.1, Color(0.96, 0.94, 0.89), [[p.z - 0.7, p.z + 0.7, y + 2.3]], 0.2, y)
	k.wall_x(minf(inn, out), maxf(inn, out), p.z - 4.4, y + 3.1, Color(0.96, 0.94, 0.89), [], 0.2, y)
	k.wall_x(minf(inn, out), maxf(inn, out), p.z + 4.4, y + 3.1, Color(0.96, 0.94, 0.89), [], 0.2, y)
	k.pane(Vector3(out - 0.04, y, p.z - 4.4), Vector3(out + 0.04, y + 2.8, p.z - 1.2))
	k.pane(Vector3(out - 0.04, y, p.z + 1.2), Vector3(out + 0.04, y + 2.8, p.z + 4.4))
	_roof(k, Vector3((inn + out) * 0.5, y + 3.0, p.z), 6.0, 6.0, 3.0, THATCH)
	var bx := (inn + out) * 0.5
	k.box(Vector3(bx - 1.0, y, p.z + 2.0), Vector3(bx + 1.0, y + 0.55, p.z + 4.1), WHITE)
	k.box(Vector3(bx - 1.0, y + 0.55, p.z + 3.5), Vector3(bx + 1.0, y + 0.72, p.z + 4.0), Color(0.55, 0.8, 0.85), false)
	k.box(Vector3(bx - 1.0, y, p.z - 4.2), Vector3(bx + 1.0, y + 0.8, p.z - 3.6), DARKWOOD)
	k.lamp(Vector3(bx, y + 2.5, p.z), 9.0, 0.9, Color(1.0, 0.88, 0.68))
	_lounger(k, Vector3(p.x + sd * 4.6, y + 0.02, p.z - 2.0), PI * 0.5 * sd)
	_lounger(k, Vector3(p.x + sd * 4.6, y + 0.02, p.z + 0.2), PI * 0.5 * sd)
	_umbrella(k, Vector3(p.x + sd * 4.2, y, p.z + 2.0), [Color(0.2, 0.6, 0.85), WHITE, Color(0.98, 0.8, 0.25)][i % 3])

static func _club(gen: WorldGen, col: StaticCollider) -> BuildKit:
	# the beach club: a terrace with a pool above the sand
	var d := Vector2(0, 1)
	var p := Vector2(12620, 300)
	var a := shore(gen, p, d, 2.6)
	var at := p + d * (a - 34.0)
	var k := _kit(gen, at, 0.0, col)
	k.box(Vector3(-30, -4.0, -16), Vector3(30, 0.3, -6.5), Color(0.88, 0.86, 0.8))
	k.box(Vector3(-30, -4.0, 6.5), Vector3(30, 0.3, 16), Color(0.88, 0.86, 0.8))
	k.box(Vector3(-30, -4.0, -6.5), Vector3(-14, 0.3, 6.5), Color(0.88, 0.86, 0.8))
	k.box(Vector3(14, -4.0, -6.5), Vector3(30, 0.3, 6.5), Color(0.88, 0.86, 0.8))
	k.box(Vector3(-14, -4.0, -6.5), Vector3(14, -1.3, 6.5), Color(0.5, 0.8, 0.86))
	k.paint(Rect2(-14, -6.5, 28, 13), 0.08, Color(0.25, 0.7, 0.82, 0.55), "glass")
	for i in 9:
		var x := -26.0 + i * 6.5
		_lounger(k, Vector3(x, 0.3, 10.5), PI, WHITE)
		_lounger(k, Vector3(x + 1.6, 0.3, 10.5), PI, WHITE)
		_umbrella(k, Vector3(x + 0.8, 0.3, 9.6), [Color(0.15, 0.45, 0.7), WHITE][i % 2])
	for x2: float in [-24.0, -8.0, 8.0, 24.0]:
		k.plant(Vector3(x2, 0.3, -14.5), true)
	k.box(Vector3(-9, 0.3, -14.5), Vector3(9, 1.4, -13.4), Color(0.2, 0.3, 0.4))
	k.box(Vector3(-11, 3.4, -16), Vector3(11, 3.7, -11), WHITE)
	for x3: float in [-10.5, 10.5]:
		k.cyl(Vector3(x3, 0.3, -11.4), Vector3(x3, 3.4, -11.4), 0.12, WHITE, "matte", 8, true)
	k.text("BLUE LAGOON BEACH CLUB", Vector3(0, 4.2, -11.0), 0.8, Color(0.1, 0.45, 0.7), 0.0, 200.0, true)
	k.person(Vector3(0, 0.3, -15.2), PI, "idle", "barista", "bar")
	for j in 5:
		k.person(Vector3(-20.0 + j * 10.0, 0.3, 8.0 + (j % 2) * 5.0), j * 1.3, "idle" if j % 2 == 0 else "talk", "beach", "g%d" % j)
	return k

# ------------------------------------------------------------------ Санта-Пальма
static func _temple(gen: WorldGen, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-11240, 420), 0.0, col)
	var y := -1.0
	for t in 6:
		var h := 25.0 - t * 3.6
		var top := 3.4 * (t + 1)
		k.box(Vector3(-h, y, -h), Vector3(h, top, h), STONE.lerp(MOSS, 0.12 + 0.09 * (t % 3)))
		k.box(Vector3(-h - 0.25, top - 0.55, -h - 0.25), Vector3(h + 0.25, top - 0.1, h + 0.25), STONE * 0.85, false)
		y = top
	# stairs on the south and the north side: steps to look at, a ramp to walk on
	for sd: float in [-1.0, 1.0]:
		var run := 26.0
		var a := atan2(20.4, run)
		var z0 := 25.0 + 8.0
		var mid := Vector3(0, 10.2 - 0.25, sd * (z0 - run * 0.5))
		k.col.add_box(k.xf * Transform3D(Basis(Vector3.RIGHT, sd * a), mid), Vector3(6.0, 0.5, Vector2(20.4, run).length() + 0.4))
		for s in 51:
			var yy := 0.4 * (s + 1)
			var zz := z0 - run * s / 51.0
			k.box(Vector3(-3.0, yy - 0.9, sd * (zz - run / 51.0)), Vector3(3.0, yy, sd * zz), STONE * (0.92 if s % 2 == 0 else 1.0), false)
		for x: float in [-3.6, 3.6]:
			k.box_t(Transform3D(Basis(Vector3.RIGHT, sd * a), mid + Vector3(x, 0.5, 0)), Vector3(1.0, 1.4, Vector2(20.4, run).length()), STONE * 0.8, true)
	# the shrine
	for x2: float in [-4.5, 4.5]:
		for z2: float in [-4.5, 4.5]:
			k.box(Vector3(x2 - 0.7, 20.4, z2 - 0.7), Vector3(x2 + 0.7, 24.8, z2 + 0.7), STONE)
	k.box(Vector3(-6, 24.8, -6), Vector3(6, 26.0, 6), STONE * 0.9)
	k.box(Vector3(-4, 26.0, -4), Vector3(4, 27.6, 4), STONE)
	k.box(Vector3(-1.2, 20.4, -1.2), Vector3(1.2, 21.5, 1.2), MOSS)
	k.ball(Vector3(0, 22.2, 0), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.8, 0.25), "metal")
	for x3: float in [-6.3, 6.3]:
		for z3: float in [-6.3, 6.3]:
			k.cyl(Vector3(x3, 20.4, z3), Vector3(x3, 21.6, z3), 0.22, STONE * 0.7)
			k.glow(Vector3(x3 - 0.16, 21.6, z3 - 0.16), Vector3(x3 + 0.16, 22.1, z3 + 0.16), Color(1.0, 0.55, 0.15))
			k.lamp(Vector3(x3, 22.4, z3), 12.0, 1.3, Color(1.0, 0.6, 0.25))
	# stelae around
	for i in 8:
		var a2 := TAU * i / 8.0 + 0.4
		var q := Vector3(cos(a2) * 42.0, 0, sin(a2) * 42.0)
		q.y = _g(k, gen, q.x, q.z)
		k.box_t(Transform3D(Basis(Vector3.UP, a2) * Basis(Vector3.RIGHT, 0.08 * (i % 3 - 1)), q + Vector3(0, 1.4, 0)), Vector3(1.4, 3.6, 0.6), STONE.lerp(MOSS, 0.4), true)
	return k

static func _falls(gen: WorldGen, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-10700, 830), 0.6, col)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	# the rock wall, a pool before it
	for i in 26:
		var x := r.randf_range(-22, 22)
		var h := (26.0 - absf(x) * 0.7) * r.randf_range(0.75, 1.05)
		var s := Vector3(r.randf_range(6, 11), h, r.randf_range(7, 12))
		var g := _g(k, gen, x, -12)
		k.box_t(Transform3D(Basis(Vector3.UP, r.randf_range(-0.6, 0.6)) * Basis(Vector3(0, 0, 1), r.randf_range(-0.08, 0.08)), Vector3(x, g + h * 0.5 - 2.0, -12 + r.randf_range(-5, 1))), s, Color(0.36, 0.35, 0.32).lerp(MOSS, r.randf() * 0.5), true)
	var top := 21.0
	for w in 3:
		k.box(Vector3(-3.4 + w * 0.5, -0.4, -4.3 + w * 0.35), Vector3(3.4 - w * 0.4, top - w * 0.4, -4.1 + w * 0.35), Color(0.82, 0.93, 0.98, 0.5), false, "glass")
	var g2 := _g(k, gen, 0, 6)
	k.cyl(Vector3(0, g2 - 3.0, 6), Vector3(0, g2 + 0.2, 6), 12.5, Color(0.42, 0.4, 0.36), "matte", 24)
	k.cyl(Vector3(0, g2 + 0.21, 6), Vector3(0, g2 + 0.32, 6), 11.0, Color(0.15, 0.5, 0.55, 0.75), "glass", 24)
	for j in 14:
		var a := TAU * j / 14.0
		k.ball(Vector3(cos(a) * 12.0, g2 + 0.2, 6 + sin(a) * 12.0), Vector3(1.4, 0.9, 1.2) * r.randf_range(0.6, 1.2), Color(0.45, 0.43, 0.4))
	k.moving.append({"spray": Vector3(0, g2 + 0.8, -3.0)})
	return k

# ------------------------------------------------------------------ Фуэго
static func lava_y(gen: WorldGen) -> float:
	return gen.height_at(Isles.VOLCANO.x, Isles.VOLCANO.y) + 5.0

static func _crater(gen: WorldGen, col: StaticCollider) -> BuildKit:
	var v := Isles.VOLCANO
	var k := _kit(gen, v, 0.0, col, 0.0)
	var y := lava_y(gen)
	k.cyl(Vector3(0, y - 1.0, 0), Vector3(0, y, 0), 76.0, Color(1.0, 0.32, 0.05), "glow", 40)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 90:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 70.0
		var s := r.randf_range(3.0, 10.0)
		k.cyl(Vector3(cos(a) * d, y - 0.2, sin(a) * d), Vector3(cos(a) * d, y + 0.12, sin(a) * d), s, Color(0.16, 0.09, 0.08), "matte", 7)
	k.lamp(Vector3(0, y + 26.0, 0), 190.0, 7.0, Color(1.0, 0.42, 0.12))
	k.set_meta("always", true)
	k.moving.append({"smoke": Vector3(0, y + 20.0, 0)})
	# the look-out where the road ends
	var pts: Array = Isles._spiral()
	var e: Vector2 = pts[pts.size() - 1]
	var ey := gen.height_at(e.x, e.y)
	var c := Vector3(e.x - v.x, ey, e.y - v.y)
	k.box(c + Vector3(-7, -3.0, -7), c + Vector3(7, 0.15, 7), Color(0.3, 0.28, 0.27))
	k.text("КРАТЕР ФУЭГО\nНе подходите к краю: лава 1100 °C", c + Vector3(0, 2.2, 0), 0.45, Color(1.0, 0.85, 0.5), 0.0, 60.0, true)
	k.box(c + Vector3(-2.8, 0.15, -0.1), c + Vector3(-2.6, 1.7, 0.1), DARKWOOD)
	k.box(c + Vector3(2.6, 0.15, -0.1), c + Vector3(2.8, 1.7, 0.1), DARKWOOD)
	return k

static func _springs(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(10560, -10930), 0.3, col)
	for q in [[Vector3(-10, 0, 2), 6.5], [Vector3(6, 0, -8), 5.0], [Vector3(9, 0, 9), 7.5]]:
		var p: Vector3 = q[0]
		p.y = _g(k, gen, p.x, p.z)
		var r: float = q[1]
		k.cyl(p + Vector3(0, -2.0, 0), p + Vector3(0, 0.25, 0), r + 0.9, Color(0.72, 0.62, 0.42), "matte", 22)
		k.cyl(p + Vector3(0, 0.26, 0), p + Vector3(0, 0.36, 0), r, Color(0.35, 0.75, 0.72, 0.7), "glass", 22)
		k.moving.append({"steam": p + Vector3(0, 0.5, 0)})
		k.point("soak%d" % int(r), p, r + 1.0, "[E] Погреться в горячем источнике", func() -> void:
			Game.heal(100)
			world.hud.notify("Тёплая вода снимает усталость: здоровье восстановлено"))
	var h := _g(k, gen, -4, -18)
	k.box(Vector3(-9, h - 2, -23), Vector3(1, h + 0.2, -15), WOOD)
	k.wall_x(-8.5, 0.5, -22.5, h + 2.8, WOOD, [], 0.2, h)
	k.wall_z(-22.5, -15.5, -8.5, h + 2.8, WOOD, [], 0.2, h)
	k.wall_z(-22.5, -15.5, 0.5, h + 2.8, WOOD, [], 0.2, h)
	_roof(k, Vector3(-4, h + 2.7, -19), 5.4, 4.6, 1.8, DARKWOOD)
	k.text("ГОРЯЧИЕ ИСТОЧНИКИ", Vector3(-4, h + 3.0, -14.8), 0.5, WHITE, 0.0, 90.0)
	return k

# ------------------------------------------------------------------ Остров Туманов
static func _village(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-11720, -9800), 0.0, col)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var c := Color(0.55, 0.52, 0.48)
	for i in 9:
		var a := TAU * i / 9.0
		var p := Vector3(cos(a) * 62.0, 0, sin(a) * 48.0)
		p.y = _g(k, gen, p.x, p.z)
		var w := r.randf_range(4.5, 6.5)
		var d := r.randf_range(3.6, 5.0)
		var ruin := r.randf_range(1.2, 3.0)
		var cc := c * r.randf_range(0.8, 1.15)
		k.box(p + Vector3(-w, -1.5, -d), p + Vector3(w, 0.12, d), STONE * 0.7)
		k.wall_x(p.x - w, p.x + w, p.z - d, p.y + 3.0, cc, [[p.x - 2.4, p.x - 1.0, p.y + 0.0 + ruin]], 0.35, p.y)
		k.wall_x(p.x - w, p.x + w * 0.3, p.z + d, p.y + 3.0, cc, [[p.x - 0.8, p.x + 0.6, p.y + 2.2]], 0.35, p.y)
		k.wall_z(p.z - d, p.z + d, p.x - w, p.y + ruin, cc, [], 0.35, p.y)
		k.wall_z(p.z - d, p.z + d * 0.2, p.x + w, p.y + 3.0, cc, [[p.z - d * 0.6, p.z - d * 0.2, p.y + 1.0]], 0.35, p.y)
		if i % 3 != 1:
			for b in 5:
				k.beam(p + Vector3(-w + b * w * 0.45, 3.0, -d), p + Vector3(-w + b * w * 0.45 + r.randf_range(-0.5, 0.5), r.randf_range(0.4, 3.0), d), 0.2, DARKWOOD, "matte")
		k.box(p + Vector3(w * 0.3, 0.12, d * 0.2), p + Vector3(w * 0.3 + 1.2, 0.9, d * 0.2 + 0.8), DARKWOOD)
		if i in [1, 4, 7]:
			_cache(k, world, "village%d" % i, p + Vector3(-w * 0.5, 0.12, -d * 0.4))
	# the well and the chapel
	k.cyl(Vector3(0, -1, 0), Vector3(0, 0.9, 0), 1.3, STONE, "matte", 12, true)
	for x: float in [-1.2, 1.2]:
		k.beam(Vector3(x, 0.8, 0), Vector3(x, 2.6, 0), 0.16, DARKWOOD, "matte")
	_roof(k, Vector3(0, 2.5, 0), 1.7, 1.4, 0.9, DARKWOOD)
	k.box(Vector3(18, -1.5, -8), Vector3(34, 0.2, 8), STONE * 0.7)
	k.wall_x(18, 34, -8, 6.5, c, [[23, 24.5, 1.5]], 0.5)
	k.wall_x(18, 34, 8, 4.0, c, [], 0.5)
	k.wall_z(-8, 8, 34, 6.5, c, [], 0.5)
	k.wall_z(-8, 8, 18, 7.0, c, [[-1.2, 1.2, 3.0]], 0.5)
	k.box(Vector3(17, 0.2, -2.5), Vector3(19, 13.0, -1.3), c)
	k.box(Vector3(17, 0.2, 1.3), Vector3(19, 13.0, 2.5), c)
	k.box(Vector3(17, 13.0, -2.5), Vector3(19, 13.6, 2.5), c * 0.9)
	k.ball(Vector3(18, 11.6, 0), Vector3(0.7, 0.8, 0.7), Color(0.45, 0.36, 0.2), "metal")
	return k

## a box somebody left behind: once for every player
static func _cache(k: BuildKit, world: GameWorld, key: String, p: Vector3) -> void:
	k.box(p + Vector3(-0.5, 0, -0.35), p + Vector3(0.5, 0.6, 0.35), Color(0.3, 0.34, 0.22))
	k.box(p + Vector3(-0.52, 0.42, -0.37), p + Vector3(0.52, 0.5, 0.37), Color(0.2, 0.22, 0.15), false)
	k.point("cache_" + key, p, 1.9, func() -> String: return "" if IsleData.found(key) else "[E] Открыть ящик", func() -> void: IsleData.open_cache(world, key))

static func _radar(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-10950, -10350), 0.4, col)
	k.box(Vector3(-24, -3, -20), Vector3(24, 0.2, 20), Color(0.45, 0.45, 0.43))
	k.box(Vector3(-16, 0.2, -12), Vector3(-2, 4.0, -2), Color(0.55, 0.56, 0.52))
	k.cyl(Vector3(8, 0.2, -4), Vector3(8, 6.0, -4), 6.0, Color(0.55, 0.56, 0.52), "matte", 18, true)
	k.ball(Vector3(8, 9.5, -4), Vector3(7.0, 6.5, 7.0), Color(0.78, 0.78, 0.74))
	for i in 3:
		var a := TAU * i / 3.0
		k.beam(Vector3(-14 + cos(a) * 2.4, 0.2, 10 + sin(a) * 2.4), Vector3(-14, 34.0, 10), 0.22, RUST, "matte")
	for h in 6:
		k.beam(Vector3(-15.8, 4.0 + h * 5.0, 10), Vector3(-12.2, 4.0 + h * 5.0, 10), 0.14, RUST, "matte")
	k.glow(Vector3(-14.2, 34.0, 9.8), Vector3(-13.8, 34.5, 10.2), Color(0.8, 0.1, 0.05))
	for x: float in [-24.0, 24.0]:
		for z in range(-20, 21, 5):
			k.beam(Vector3(x, 0.2, z), Vector3(x, 2.4, z), 0.08, RUST, "matte")
	_cache(k, world, "radar", Vector3(-4, 0.2, 6))
	k.text("ОБЪЕКТ 17\nПРОХОД ЗАКРЫТ", Vector3(-9, 3.0, -1.9), 0.5, Color(0.6, 0.15, 0.1), 0.0, 60.0)
	return k

const WRECK_D := Vector2(-0.2874, 0.9578)

static func wreck_at(gen: WorldGen, lvl := 2.0) -> Vector2:
	var p := Vector2(-11280, -8960)
	return p + WRECK_D * shore(gen, p, WRECK_D, lvl)

static func _wreck(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var d := WRECK_D
	var k := _kit(gen, wreck_at(gen, 0.8), atan2(d.x, d.y) + 0.5, col, 0.0)
	# a freighter broken in two on the beach
	var m := k.mb("matte")
	m.col = RUST
	var hull := PackedVector2Array([Vector2(0, -3.0), Vector2(30, -3.0), Vector2(38, 7.5), Vector2(-2, 7.5)])
	var s := m.vcount()
	m.add_extruded_profile(hull, -5.0, 5.0, 0.0)
	var t := Transform3D(Basis(Vector3.UP, 0.2) * Basis(Vector3(1, 0, 0), 0.22), Vector3(0, 0, 0))
	m.transform_from(s, t)
	k.col.add_box(k.xf * t * Transform3D(Basis(), Vector3(18, 2.2, 0)), Vector3(38, 10.4, 10))
	var s2 := m.vcount()
	m.col = RUST * 0.8
	m.add_extruded_profile(PackedVector2Array([Vector2(-34, -3.0), Vector2(-6, -3.0), Vector2(-7, 7.0), Vector2(-36, 7.0)]), -5.0, 5.0, 0.0)
	var t2 := Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3(1, 0, 0), -0.1), Vector3(-6, -1.0, 6))
	m.transform_from(s2, t2)
	k.col.add_box(k.xf * t2 * Transform3D(Basis(), Vector3(-20.5, 2.0, 0)), Vector3(29, 10.0, 10))
	k.box_t(t2 * Transform3D(Basis(), Vector3(-28, 10.5, 0)), Vector3(8, 7.0, 8), Color(0.62, 0.55, 0.45), true)
	k.cyl(t2 * Vector3(-28, 14, 0), t2 * Vector3(-28, 19, 0), 1.2, RUST * 0.7)
	_cache(k, world, "wreck", Vector3(4, _g(k, gen, 4, -9), -9))
	return k

static func _strip(gen: WorldGen, col: StaticCollider) -> BuildKit:
	var q: Array = Isles.STRIP
	var c: Vector2 = q[0]
	var k := _kit(gen, c, 0.0, col, WorldGen.CITY_Y + 1.0)
	var hl: float = q[1]
	k.box(Vector3(-hl + 10, -0.6, -11), Vector3(hl - 10, 0.06, 11), Color(0.32, 0.32, 0.31))
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 60:
		var x := r.randf_range(-hl + 14, hl - 14)
		var z := r.randf_range(-10, 10)
		k.paint(Rect2(x, z, r.randf_range(0.6, 5.0), r.randf_range(0.3, 1.6)), 0.075, MOSS * r.randf_range(0.7, 1.1))
	for x2 in range(int(-hl) + 30, int(hl) - 30, 40):
		k.paint(Rect2(x2, -0.35, 16, 0.7), 0.08, Color(0.62, 0.62, 0.6))
	# a hangar full of holes and a plane that never left; the little one beside it still flies
	k.wall_x(120, 150, -46, 8.0, RUST, [[126, 131, 5.0]], 0.3)
	k.wall_z(-46, -24, 120, 8.0, RUST, [], 0.3)
	k.wall_z(-46, -24, 150, 8.0, RUST, [[-34, -29, 3.0]], 0.3)
	k.box(Vector3(119, 8.0, -47), Vector3(138, 8.4, -23), RUST * 0.8)
	k.cyl(Vector3(40, 1.6, -30), Vector3(56, 2.2, -33), 1.5, Color(0.6, 0.6, 0.55), "matte", 12, true)
	k.box_t(Transform3D(Basis(Vector3.UP, 0.2), Vector3(47, 1.2, -31)), Vector3(3.0, 0.3, 22.0), Color(0.55, 0.55, 0.5), true)
	k.moving.append({"model": "albatros", "pos": k.xf * Vector3(-60, 0.6, -20), "yaw": PI * 0.5})
	k.box(Vector3(-90, 0, -34), Vector3(-84, 3.2, -28), Color(0.5, 0.5, 0.46))
	k.beam(Vector3(-70, 0, -30), Vector3(-70, 7, -30), 0.12, RUST)
	k.box_t(Transform3D(Basis(Vector3(0, 0, 1), -0.2), Vector3(-68.6, 6.6, -30)), Vector3(2.8, 0.7, 0.7), Color(0.85, 0.4, 0.15))
	return k

static func _bunker(gen: WorldGen, world: GameWorld, col: StaticCollider) -> BuildKit:
	var k := _kit(gen, Vector2(-10180, -10700), 0.0, col)
	var c := Color(0.42, 0.42, 0.4)
	k.box(Vector3(-16, -3, -12), Vector3(16, 0.2, 12), c * 0.8)
	k.wall_x(-15, 15, -11, 3.6, c, [], 1.2)
	k.wall_x(-15, 15, 11, 3.6, c, [[-1.4, 1.4, 2.5]], 1.2)
	k.wall_z(-11, 11, -15, 3.6, c, [], 1.2)
	k.wall_z(-11, 11, 15, 3.6, c, [], 1.2)
	k.wall_x(-15, 15, 0, 3.6, c, [[4, 6, 2.4]], 0.5)
	k.box(Vector3(-15.6, 3.6, -11.6), Vector3(15.6, 4.8, 11.6), c)
	k.box(Vector3(-13, 4.8, -9), Vector3(13, 6.0, 9), MOSS)
	for x in [-10.0, -4.0]:
		k.box(Vector3(x - 1.4, 0.2, -10), Vector3(x + 1.4, 1.1, -8.4), Color(0.3, 0.32, 0.26))
		k.box(Vector3(x - 0.8, 1.1, -9.6), Vector3(x + 0.8, 2.0, -9.2), Color(0.12, 0.16, 0.12))
		k.glow(Vector3(x - 0.7, 1.2, -9.19), Vector3(x + 0.7, 1.9, -9.17), Color(0.1, 0.5, 0.2))
	for y in 2:
		k.box(Vector3(10, 0.4 + y * 1.2, -10.2), Vector3(14, 0.55 + y * 1.2, -8.2), Color(0.35, 0.36, 0.3))
	k.lamp(Vector3(0, 3.0, -6), 12.0, 0.8, Color(1.0, 0.75, 0.5))
	k.lamp(Vector3(0, 3.0, 6), 12.0, 0.6, Color(1.0, 0.75, 0.5))
	k.inside.append(AABB(Vector3(-15, 0, -11), Vector3(30, 3.6, 22)))
	_cache(k, world, "bunker", Vector3(12, 0.2, -5))
	_cache(k, world, "bunker2", Vector3(-12, 0.2, 6))
	k.text("ТУМАН", Vector3(0, 3.0, 11.7), 0.7, Color(0.75, 0.75, 0.7), 0.0, 60.0)
	return k
