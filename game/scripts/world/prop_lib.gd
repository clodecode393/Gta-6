class_name PropLib
extends RefCounted
## Procedural prop meshes. Convention: local -Z faces the road/forward. COLOR.a == 0 marks emissive/leaf parts.

static var _meshes := {}
const FOLIAGE := ["tree", "pine", "palm", "bush", "far_tree", "far_pine", "far_palm", "hedge"]
# collision per type: [kind, radius/size, height] ; breakable types become debris when hit
const COLLIDE := {
	"lamp": ["cyl", 0.18, 8.0], "traffic_light": ["cyl", 0.2, 6.0], "tree": ["cyl", 0.35, 4.0], "pine": ["cyl", 0.4, 4.0],
	"palm": ["cyl", 0.3, 5.0], "hydrant": ["cyl", 0.25, 0.8], "bench": ["box", Vector3(1.8, 0.9, 0.6), 0.0],
	"trash": ["cyl", 0.35, 1.0], "bus_stop": ["box", Vector3(4.0, 2.6, 1.6), 0.0], "mailbox": ["cyl", 0.2, 1.2],
	"power_pole": ["cyl", 0.2, 9.0], "lifeguard": ["box", Vector3(3.0, 4.0, 3.0), 0.0], "rock": ["cyl", 1.2, 1.5],
	"fountain": ["cyl", 4.0, 1.0], "cone": ["cyl", 0.2, 0.7], "barrel": ["cyl", 0.35, 1.0], "umbrella": ["cyl", 0.06, 2.4],
	"cactus": ["cyl", 0.3, 3.5],
}
const BREAKABLE := ["lamp", "traffic_light", "hydrant", "bench", "trash", "mailbox", "cone", "barrel", "umbrella", "bus_stop", "power_pole"]

static func mesh(type: String) -> ArrayMesh:
	if _meshes.has(type):
		return _meshes[type]
	var mb := MeshBuilder.new()
	match type:
		"lamp": _lamp(mb, 8.0)
		"lamp_tall": _lamp(mb, 11.0)
		"traffic_light": _traffic_light(mb)
		"tree": _tree(mb)
		"pine": _pine(mb, 1.0)
		"palm": _palm(mb)
		"bush": _bush(mb)
		"cactus": _cactus(mb)
		"dry_bush":
			mb.col = Color(0.48, 0.40, 0.26)
			mb.add_sphere(Vector3(0, 0.35, 0), Vector3(0.7, 0.4, 0.7), 6, 3)
			mb.col = Color(0.40, 0.36, 0.22)
			mb.add_sphere(Vector3(0.35, 0.3, 0.2), Vector3(0.45, 0.3, 0.45), 5, 3)
		"hedge":
			mb.col = Color(0.16, 0.32, 0.12, 0.0)
			mb.add_box(Vector3(-2.0, 0, -0.5), Vector3(2.0, 1.2, 0.5))
		"far_tree":
			mb.col = Color(0.35, 0.25, 0.15, 1.0)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 3, 0), 0.3, 0.25, 4, false)
			mb.col = Color(0.17, 0.33, 0.12, 0.0)
			mb.add_cylinder(Vector3(0, 2.5, 0), Vector3(0, 9, 0), 3.0, 0.4, 5, true)
		"far_palm":
			mb.col = Color(0.42, 0.33, 0.22, 1.0)
			mb.add_cylinder(Vector3.ZERO, Vector3(0.3, 7, 0), 0.22, 0.16, 3, false)
			mb.col = Color(0.2, 0.4, 0.14, 0.0)
			mb.add_cylinder(Vector3(0.3, 5.9, 0), Vector3(0.3, 7.6, 0), 3.0, 0.2, 5, true)
		"far_pine":
			mb.col = Color(0.11, 0.24, 0.12, 0.25)
			mb.add_cylinder(Vector3(0, 0.5, 0), Vector3(0, 14, 0), 2.6, 0.1, 5, true)
		"bench": _bench(mb)
		"trash":
			mb.col = Color(0.2, 0.35, 0.25)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 1.0, 0), 0.32, 0.35, 10)
			mb.col = Color(0.15, 0.15, 0.15)
			mb.add_cylinder(Vector3(0, 1.0, 0), Vector3(0, 1.08, 0), 0.38, 0.38, 10)
		"hydrant":
			mb.col = Color(0.8, 0.12, 0.08)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.65, 0), 0.16, 0.14, 6)
			mb.add_sphere(Vector3(0, 0.65, 0), Vector3(0.15, 0.12, 0.15), 6, 3)
			mb.add_cylinder(Vector3(-0.25, 0.45, 0), Vector3(0.25, 0.45, 0), 0.06, 0.06, 4, false)
		"mailbox":
			mb.col = Color(0.3, 0.3, 0.32)
			mb.add_box(Vector3(-0.05, 0, -0.05), Vector3(0.05, 1.0, 0.05))
			mb.col = Color(0.2, 0.3, 0.6)
			mb.add_box(Vector3(-0.2, 1.0, -0.3), Vector3(0.2, 1.3, 0.3))
		"bus_stop": _bus_stop(mb)
		"door", "door_glass": _door(mb, type == "door_glass")
		"door_lite", "door_glass_lite": _door_lite(mb, type == "door_glass_lite")
		"power_pole":
			mb.col = Color(0.4, 0.3, 0.2)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 9.0, 0), 0.16, 0.12, 6)
			mb.add_box(Vector3(-1.4, 8.2, -0.08), Vector3(1.4, 8.4, 0.08))
		"rock":
			mb.col = Color(0.45, 0.43, 0.4)
			mb.add_sphere(Vector3(0, 0.4, 0), Vector3(1.6, 1.1, 1.3), 7, 5)
		"umbrella":
			mb.col = Color(0.9, 0.9, 0.9)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 2.4, 0), 0.04, 0.04, 5)
			mb.col = Color(0.95, 0.3, 0.25)
			mb.add_cylinder(Vector3(0, 2.0, 0), Vector3(0, 2.6, 0), 1.6, 0.05, 10, false)
		"sunbed":
			mb.col = Color(0.95, 0.95, 0.9)
			mb.add_box(Vector3(-0.35, 0.25, -1.0), Vector3(0.35, 0.35, 1.0))
			mb.add_box_t(Transform3D(Basis().rotated(Vector3.RIGHT, -0.6), Vector3(0, 0.55, -1.1)), Vector3(0.7, 0.1, 0.7))
		"lifeguard": _lifeguard(mb)
		"fountain":
			mb.col = Color(0.75, 0.74, 0.7)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.8, 0), 4.0, 4.0, 16)
			mb.col = Color(0.2, 0.45, 0.6)
			mb.add_cylinder(Vector3(0, 0.75, 0), Vector3(0, 0.82, 0), 3.6, 3.6, 16)
			mb.col = Color(0.75, 0.74, 0.7)
			mb.add_cylinder(Vector3(0, 0.8, 0), Vector3(0, 2.4, 0), 0.4, 0.3, 8)
			mb.add_cylinder(Vector3(0, 2.4, 0), Vector3(0, 2.6, 0), 1.4, 1.2, 12)
		"cone":
			mb.col = Color(1.0, 0.45, 0.05)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.7, 0), 0.22, 0.03, 8)
			mb.col = Color(0.1, 0.1, 0.1)
			mb.add_box(Vector3(-0.25, 0, -0.25), Vector3(0.25, 0.04, 0.25))
		"barrel":
			mb.col = Color(0.15, 0.35, 0.6)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 1.0, 0), 0.32, 0.32, 10)
		"marker":
			mb.col = Color(1.0, 0.85, 0.2, 0.0)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.08, 0), 1.0, 1.0, 20, true)
	var m := mb.commit()
	_meshes[type] = m
	return m

## saguaro: ribbed trunk with two arms
static func _cactus(mb: MeshBuilder) -> void:
	mb.col = Color(0.24, 0.42, 0.22)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 3.6, 0), 0.32, 0.28, 8)
	mb.add_sphere(Vector3(0, 3.6, 0), Vector3(0.28, 0.25, 0.28), 8, 4)
	for side: float in [-1.0, 1.0]:
		var y0 := 1.4 if side < 0.0 else 1.9
		mb.add_cylinder(Vector3(0.2 * side, y0, 0), Vector3(0.75 * side, y0 + 0.1, 0), 0.17, 0.17, 6, false)
		mb.add_cylinder(Vector3(0.75 * side, y0, 0), Vector3(0.75 * side, y0 + 1.3, 0), 0.18, 0.16, 6)
		mb.add_sphere(Vector3(0.75 * side, y0 + 1.3, 0), Vector3(0.16, 0.14, 0.16), 6, 3)

static func material(type: String) -> Material:
	if type == "traffic_light":
		return Mats.get_mat("traffic_light")
	if type in FOLIAGE:
		return Mats.get_mat("foliage")
	return Mats.get_mat("prop")

static func _lamp(mb: MeshBuilder, h: float) -> void:
	mb.col = Color(0.32, 0.33, 0.35)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, h, 0), 0.13, 0.08, 8)
	mb.add_cylinder(Vector3(0, h - 0.1, 0), Vector3(0, h + 0.3, -2.4), 0.06, 0.05, 6, false)
	mb.add_box(Vector3(-0.3, h + 0.15, -3.0), Vector3(0.3, h + 0.4, -2.0))
	mb.col = Color(1.0, 0.86, 0.6, 0.0)
	mb.add_box(Vector3(-0.25, h + 0.1, -2.95), Vector3(0.25, h + 0.15, -2.05))

static func _traffic_light(mb: MeshBuilder) -> void:
	# pole at origin, arm spans the road along -X, lamps face +Z (towards approaching drivers)
	mb.col = Color(0.22, 0.22, 0.24)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 6.0, 0), 0.14, 0.12, 8)
	mb.add_box(Vector3(-5.2, 5.6, -0.08), Vector3(0.0, 5.8, 0.08))
	mb.add_box(Vector3(-4.2, 4.3, -0.25), Vector3(-3.5, 5.6, 0.15))
	mb.add_box(Vector3(-0.2, 2.4, 0.12), Vector3(0.2, 3.3, 0.35))
	var lamps := [[Color(1, 0, 0, 0), 5.3], [Color(1, 1, 0, 0), 4.95], [Color(0, 1, 0, 0), 4.6]]
	for l in lamps:
		mb.col = l[0]
		mb.add_box(Vector3(-3.97, float(l[1]) - 0.12, 0.15), Vector3(-3.73, float(l[1]) + 0.12, 0.2))
		mb.add_box(Vector3(-0.07, float(l[1]) - 2.32, 0.35), Vector3(0.07, float(l[1]) - 2.18, 0.38))

static func _tree(mb: MeshBuilder) -> void:
	mb.col = Color(0.33, 0.24, 0.16, 1.0)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 3.2, 0), 0.28, 0.18, 6, false)
	var blobs := [[Vector3(0, 4.7, 0), Vector3(2.5, 2.1, 2.5)], [Vector3(1.0, 3.9, 0.6), Vector3(1.6, 1.4, 1.6)],
		[Vector3(-0.9, 4.1, -0.5), Vector3(1.8, 1.6, 1.8)]]
	for b in blobs:
		mb.col = Color(0.2 + randf() * 0.05, 0.38 + randf() * 0.08, 0.14, 0.0)
		mb.add_sphere(b[0], b[1], 6, 4)

static func _pine(mb: MeshBuilder, s: float) -> void:
	mb.col = Color(0.3, 0.2, 0.13, 1.0)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 3.0 * s, 0), 0.3 * s, 0.2 * s, 6)
	for k in 3:
		mb.col = Color(0.1, 0.25 + k * 0.03, 0.12, 0.25)
		var y0 := (2.0 + k * 2.6) * s
		mb.add_cylinder(Vector3(0, y0, 0), Vector3(0, y0 + 4.2 * s, 0), (2.6 - k * 0.6) * s, 0.05, 6, true)

static func _palm(mb: MeshBuilder) -> void:
	var p := Vector3.ZERO
	var dir := Vector3(0.12, 1, 0).normalized()
	for k in 6:
		var q := p + dir * 1.5
		mb.col = Color(0.5, 0.4, 0.28, 1.0) if k % 2 == 0 else Color(0.45, 0.36, 0.25, 1.0)
		mb.add_cylinder(p, q, 0.24 - k * 0.015, 0.22 - k * 0.015, 6, false)
		p = q
		dir = (dir + Vector3(0.04, 0, 0)).normalized()
	for k in 9:
		var a := TAU * k / 9.0
		var tip := p + Vector3(cos(a) * 3.6, -1.2 - randf() * 0.6, sin(a) * 3.6)
		var mid := p + Vector3(cos(a) * 1.8, 0.5, sin(a) * 1.8)
		mb.col = Color(0.22, 0.45 + randf() * 0.1, 0.15, 0.25)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.5
		mb.add_quad(p - side * 0.3, mid - side, mid + side, p + side * 0.3, Vector3.UP)
		mb.add_quad(mid - side, tip - side * 0.2, tip + side * 0.2, mid + side, Vector3.UP)
	mb.col = Color(0.4, 0.3, 0.15, 0.0)
	mb.add_sphere(p, Vector3(0.4, 0.4, 0.4), 6, 4)

static func _bush(mb: MeshBuilder) -> void:
	for k in 2:
		mb.col = Color(0.18, 0.36, 0.13, 0.0)
		mb.add_sphere(Vector3(randf_range(-0.5, 0.5), 0.6, randf_range(-0.5, 0.5)), Vector3(1.0, 0.75, 1.0), 6, 3)

static func _bench(mb: MeshBuilder) -> void:
	mb.col = Color(0.45, 0.3, 0.18)
	mb.add_box(Vector3(-0.9, 0.45, -0.25), Vector3(0.9, 0.5, 0.25))
	mb.add_box(Vector3(-0.9, 0.5, 0.2), Vector3(0.9, 0.95, 0.26))
	mb.col = Color(0.2, 0.2, 0.2)
	for x: float in [-0.75, 0.75]:
		mb.add_box(Vector3(x - 0.05, 0, -0.22), Vector3(x + 0.05, 0.45, 0.22))

static func _bus_stop(mb: MeshBuilder) -> void:
	mb.col = Color(0.3, 0.32, 0.35)
	for x: float in [-1.9, 1.9]:
		mb.add_box(Vector3(x - 0.06, 0, 0.6), Vector3(x + 0.06, 2.6, 0.72))
	mb.add_box(Vector3(-2.0, 2.6, -0.8), Vector3(2.0, 2.75, 0.8))
	mb.col = Color(0.55, 0.7, 0.75)
	mb.add_box(Vector3(-1.9, 0.3, 0.66), Vector3(1.9, 2.5, 0.7))
	mb.col = Color(0.9, 0.7, 0.2, 0.0)
	mb.add_box(Vector3(1.0, 0.3, 0.5), Vector3(1.8, 2.2, 0.62))
	mb.col = Color(0.4, 0.4, 0.42)
	mb.add_box(Vector3(-1.5, 0.45, 0.2), Vector3(1.5, 0.5, 0.6))

## an entrance on a wall (the wall is the plane z = 0, the street lies towards -Z): frame, leaf, step, lamp or canopy
static func _door(mb: MeshBuilder, glass: bool) -> void:
	var w := 1.0 if glass else 0.62
	mb.col = Color(0.24, 0.25, 0.28) if glass else Color(0.85, 0.83, 0.78)
	mb.add_box(Vector3(-w - 0.14, 0.0, -0.1), Vector3(-w, 2.45, 0.02))
	mb.add_box(Vector3(w, 0.0, -0.1), Vector3(w + 0.14, 2.45, 0.02))
	mb.add_box(Vector3(-w - 0.14, 2.3, -0.1), Vector3(w + 0.14, 2.5, 0.02))
	mb.col = Color(0.5, 0.5, 0.5)
	mb.add_box(Vector3(-w - 0.25, -0.12, -0.55), Vector3(w + 0.25, 0.05, 0.0))
	if glass:
		mb.col = Color(0.22, 0.33, 0.4)
		mb.add_box(Vector3(-w, 0.05, -0.05), Vector3(-0.03, 2.3, 0.0))
		mb.add_box(Vector3(0.03, 0.05, -0.05), Vector3(w, 2.3, 0.0))
		mb.col = Color(0.75, 0.76, 0.78)
		mb.add_box(Vector3(-0.16, 0.9, -0.1), Vector3(-0.1, 1.5, -0.04))
		mb.add_box(Vector3(0.1, 0.9, -0.1), Vector3(0.16, 1.5, -0.04))
		mb.col = Color(0.3, 0.32, 0.36)
		mb.add_box(Vector3(-w - 0.5, 2.6, -1.1), Vector3(w + 0.5, 2.72, 0.0))
		mb.col = Color(1.0, 0.92, 0.75, 0.0)
		mb.add_box(Vector3(-w * 0.8, 2.57, -0.8), Vector3(w * 0.8, 2.6, -0.3))
	else:
		mb.col = Color(0.36, 0.2, 0.12)
		mb.add_box(Vector3(-w, 0.05, -0.05), Vector3(w, 2.3, 0.0))
		mb.col = Color(0.29, 0.16, 0.1)
		mb.add_box(Vector3(-w * 0.7, 0.3, -0.07), Vector3(w * 0.7, 1.05, -0.04))
		mb.add_box(Vector3(-w * 0.7, 1.25, -0.07), Vector3(w * 0.7, 2.05, -0.04))
		mb.col = Color(0.85, 0.7, 0.3)
		mb.add_box(Vector3(w * 0.72, 1.05, -0.12), Vector3(w * 0.88, 1.15, -0.04))
		mb.col = Color(1.0, 0.85, 0.55, 0.0)
		mb.add_box(Vector3(w + 0.22, 1.9, -0.16), Vector3(w + 0.36, 2.12, 0.0))

## the same door for weak computers: three boxes instead of a dozen
static func _door_lite(mb: MeshBuilder, glass: bool) -> void:
	var w := 1.0 if glass else 0.62
	mb.col = Color(0.24, 0.25, 0.28) if glass else Color(0.85, 0.83, 0.78)
	mb.add_box(Vector3(-w - 0.14, 0.0, -0.06), Vector3(w + 0.14, 2.5, 0.02))
	mb.col = Color(0.22, 0.33, 0.4) if glass else Color(0.36, 0.2, 0.12)
	mb.add_box(Vector3(-w, 0.05, -0.09), Vector3(w, 2.3, -0.04))
	if glass:
		mb.col = Color(0.3, 0.32, 0.36)
		mb.add_box(Vector3(-w - 0.5, 2.6, -1.1), Vector3(w + 0.5, 2.72, 0.0))

static func _lifeguard(mb: MeshBuilder) -> void:
	mb.col = Color(0.95, 0.95, 0.92)
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			mb.add_box(Vector3(x - 0.1, 0, z - 0.1), Vector3(x + 0.1, 2.0, z + 0.1))
	mb.add_box(Vector3(-1.5, 2.0, -1.5), Vector3(1.5, 2.15, 1.5))
	mb.col = Color(0.95, 0.6, 0.2)
	mb.add_box(Vector3(-1.3, 2.15, -1.3), Vector3(1.3, 3.8, 1.3))
	mb.col = Color(0.8, 0.2, 0.2)
	mb.add_box(Vector3(-1.6, 3.8, -1.6), Vector3(1.6, 4.0, 1.6))
