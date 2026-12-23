class_name SpecialRig
extends Node3D
## The moving part of a rescue or building machine: ladder, crane, tipper, drum, bucket, arm, brushes, water cannon.
## `aim` is where it should be (0 folded … 1 worked out), `k` where it is; `spin` turns drum and brushes.

const FAR := 260.0

var v: Vehicle
var bed := ""
var aim := 0.0
var k := 0.0
var turn := 0.0                   # radians to the left, for the boom and the cannon
var turn_aim := 0.0
var tilt := 0.35                  # of the cannon
var spin := 0.0
var full := false                 # something in the tipper / bucket / on the hook
var _a: Node3D                    # turns round
var _b: Node3D                    # goes up and down
var _c: Node3D                    # slides out / second joint
var _d: Node3D                    # third joint
var _e: Node3D
var _load: Node3D
var _mis: Array[MeshInstance3D] = []
var _posed := -1.0

static func make(veh: Vehicle) -> SpecialRig:
	var r := SpecialRig.new()
	r.v = veh
	r.bed = String(veh.spec.get("bed", ""))
	r.name = "Rig"
	veh.add_child(r)
	r._build()
	r.paint(veh.color1, veh.color2)
	r._pose()
	return r

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n

func _mesh(parent: Node3D, draw: Callable) -> void:
	var mb := MeshBuilder.new()
	draw.call(mb)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, VehicleCatalog.paint_mat())
	mi.visibility_range_end = FAR
	parent.add_child(mi)
	_mis.append(mi)

static func _p(mb: MeshBuilder, part: int, second := false) -> void:
	VehicleCatalog._part(mb, part, second)

func paint(c1: Color, c2: Color) -> void:
	for m in _mis:
		m.set_instance_shader_parameter("paint1", c1)
		m.set_instance_shader_parameter("paint2", c2)
		m.set_instance_shader_parameter("dirt", 0.12)
		m.set_instance_shader_parameter("burnt", 0.0)

## two beams with rungs or a lattice between them, along -Z
static func _lattice(mb: MeshBuilder, w: float, h: float, ln: float, step: float) -> void:
	for sx: float in [-1.0, 1.0]:
		mb.add_box(Vector3(sx * w * 0.5 - 0.05, 0, -ln), Vector3(sx * w * 0.5 + 0.05, 0.1, 0), true)
		mb.add_box(Vector3(sx * w * 0.5 - 0.04, h - 0.08, -ln), Vector3(sx * w * 0.5 + 0.04, h, 0), true)
	var z := 0.15
	while z < ln:
		mb.add_box(Vector3(-w * 0.5, 0.02, -z - 0.03), Vector3(w * 0.5, 0.08, -z + 0.03), true)
		for sx2: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sx2 * w * 0.5 - 0.025, 0.05, -z - 0.025), Vector3(sx2 * w * 0.5 + 0.025, h, -z + 0.025), false)
		z += step

func _build() -> void:
	var L: float = v.spec["len"]
	var W: float = v.spec["wid"]
	var H: float = v.spec["hgt"]
	var c := float(v.spec["wr"]) * 0.75
	match bed:
		"fire", "rescue":
			_a = _joint(self, Vector3(0, H + (0.12 if bed == "fire" else 0.4), -L * 0.5 + 3.3))
			_mesh(_a, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 0.34, 0), 0.2, 0.16, 12, true))
			_b = _joint(_a, Vector3(0, 0.42, 0))
			if bed == "fire":
				_mesh(_b, func(mb: MeshBuilder) -> void:
					_p(mb, 0)
					mb.add_cylinder(Vector3(0, 0, 0.35), Vector3(0, 0, -1.0), 0.1, 0.075, 12, true)
					_p(mb, 4)
					mb.add_cylinder(Vector3(0, 0, -1.0), Vector3(0, 0, -1.3), 0.07, 0.1, 12, true))
			else:
				# the light mast and the arm of the winch
				_mesh(_b, func(mb: MeshBuilder) -> void:
					_p(mb, 4)
					mb.add_box(Vector3(-0.7, 0.0, -0.08), Vector3(0.7, 0.3, 0.08), true)
					_p(mb, 1)
					mb.add_cylinder(Vector3(0, -0.4, 0), Vector3(0, 0.02, 0), 0.05, 0.05, 8, true))
		"ladder":
			_a = _joint(self, Vector3(0, c + 1.05, L * 0.5 - 1.6))
			_mesh(_a, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 0.35, 0), 1.0, 0.95, 20, true)
				_p(mb, 0)
				mb.add_box(Vector3(-0.75, 0.35, -0.6), Vector3(0.75, 1.0, 0.9))
				_p(mb, 5)
				mb.add_box(Vector3(-1.2, 0.35, -0.4), Vector3(-0.78, 1.3, 0.3)))
			_b = _joint(_a, Vector3(0, 1.15, 0.5))
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 4)
				_lattice(mb, 1.0, 0.5, L - 1.7, 0.42))
			_c = _joint(_b, Vector3(0, 0.07, 0))
			_mesh(_c, func(mb: MeshBuilder) -> void:
				_p(mb, 0, true)
				_lattice(mb, 0.82, 0.42, L - 1.9, 0.42))
			_d = _joint(_c, Vector3(0, 0.07, 0))
			_mesh(_d, func(mb: MeshBuilder) -> void:
				_p(mb, 4)
				_lattice(mb, 0.66, 0.36, L - 2.1, 0.42))
			_e = _joint(_d, Vector3(0, 0.1, -(L - 2.1)))
			_mesh(_e, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_box(Vector3(-0.8, -0.1, -1.1), Vector3(0.8, 0.0, 0.0), true)
				for s2: float in [-0.78, 0.78]:
					mb.add_box(Vector3(s2 - 0.03, 0, -1.1), Vector3(s2 + 0.03, 0.95, 0.0), true)
				mb.add_box(Vector3(-0.8, 0.0, -1.12), Vector3(0.8, 0.95, -1.06), true))
		"crane":
			_a = _joint(self, Vector3(0, c + 1.05, L * 0.5 - 2.4))
			_mesh(_a, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 0.3, 0), 1.15, 1.1, 20, true)
				_p(mb, 0)
				mb.add_box(Vector3(-0.9, 0.3, -0.5), Vector3(0.9, 1.1, 2.1))
				_p(mb, 1)
				mb.add_box(Vector3(-1.1, 0.3, 1.5), Vector3(1.1, 1.3, 2.3))
				_p(mb, 5)
				mb.add_box(Vector3(-1.25, 0.35, -0.9), Vector3(-0.9, 1.5, 0.3)))
			_b = _joint(_a, Vector3(0, 1.2, 0.9))
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_box(Vector3(-0.32, -0.1, -(L - 2.4)), Vector3(0.32, 0.5, 0.2), true))
			_c = _joint(_b, Vector3(0, 0.06, 0))
			_mesh(_c, func(mb: MeshBuilder) -> void:
				_p(mb, 0, true)
				mb.add_box(Vector3(-0.24, -0.05, -(L - 2.6)), Vector3(0.24, 0.34, 0), true)
				_p(mb, 1)
				mb.add_cylinder(Vector3(-0.2, 0.0, -(L - 2.6)), Vector3(0.2, 0.0, -(L - 2.6)), 0.22, 0.22, 12, true))
			_d = _joint(_c, Vector3(0, -0.05, -(L - 2.6)))
			_e = _joint(_d, Vector3.ZERO)
			_mesh(_e, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_cylinder(Vector3(0, -1, 0), Vector3(0, 0, 0), 0.03, 0.03, 6, true))
			_load = _joint(_d, Vector3(0, -1.0, 0))
			_mesh(_load, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_box(Vector3(-0.16, -0.35, -0.16), Vector3(0.16, 0.05, 0.16), true)
				_p(mb, 4)
				mb.add_box(Vector3(-0.05, -0.65, -0.05), Vector3(0.05, -0.35, 0.05), true))
		"dump":
			_b = _joint(self, Vector3(0, c + 0.65, L * 0.5 - 0.35))
			var ln := L - VehicleCatalog.CAB - 0.45
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_box(Vector3(-W * 0.5, 0, -ln), Vector3(W * 0.5, 0.16, 0.35), true)
				for s3: float in [-1.0, 1.0]:
					mb.add_box(Vector3(s3 * (W * 0.5 - 0.06) - 0.06, 0.1, -ln), Vector3(s3 * (W * 0.5 - 0.06) + 0.06, 1.5, 0.3), true)
					for q in 5:
						mb.add_box(Vector3(s3 * W * 0.5 - 0.05, 0.1, -ln + 0.3 + q * (ln - 0.5) / 4.0), Vector3(s3 * W * 0.5 + 0.05, 1.45, -ln + 0.44 + q * (ln - 0.5) / 4.0), true)
				mb.add_box(Vector3(-W * 0.5, 0.1, -ln - 0.05), Vector3(W * 0.5, 1.75, -ln + 0.07), true)
				mb.add_box(Vector3(-W * 0.5, 1.65, -ln - 1.0), Vector3(W * 0.5, 1.75, -ln + 0.07), true)
				_p(mb, 0, true)
				mb.add_box(Vector3(-W * 0.5 + 0.1, 0.12, 0.25), Vector3(W * 0.5 - 0.1, 1.3, 0.34), true))
			_load = _joint(_b, Vector3.ZERO)
			var heap := MeshInstance3D.new()
			heap.mesh = SpecialRig.heap(Vector3(W * 0.92, 0.75, ln - 0.3), Color(0.72, 0.58, 0.38))
			heap.position = Vector3(0, 0.9, -ln * 0.5 + 0.1)
			_load.add_child(heap)
		"mixer":
			_a = _joint(self, Vector3(0, c + 1.75, 0.95))
			_a.rotation.x = -0.2
			_mesh(_a, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_box(Vector3(-0.8, -1.35, -2.4), Vector3(0.8, -0.6, -2.1), true)
				mb.add_box(Vector3(-0.8, -1.5, 1.7), Vector3(0.8, -0.7, 2.0), true))
			_b = _joint(_a, Vector3.ZERO)
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_cylinder(Vector3(0, 0, -2.5), Vector3(0, 0, -1.5), 0.6, 1.18, 20, true)
				_p(mb, 0, true)
				mb.add_cylinder(Vector3(0, 0, -1.5), Vector3(0, 0, 0.6), 1.2, 1.2, 20, false)
				_p(mb, 0)
				mb.add_cylinder(Vector3(0, 0, 0.6), Vector3(0, 0, 2.6), 1.18, 0.5, 20, true)
				_p(mb, 1)
				for i in 14:
					var a := TAU * i / 7.0
					mb.add_box_t(Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a + PI * 0.5) * 1.2, sin(a + PI * 0.5) * 1.2, -1.4 + i * 0.15)), Vector3(0.5, 0.05, 0.12)))
			_c = _joint(self, Vector3(0, c + 1.3, L * 0.5 - 0.2))
			_mesh(_c, func(mb: MeshBuilder) -> void:
				_p(mb, 4)
				mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, -0.2, 0.5)), Vector3(0.5, 0.06, 1.5)))
		"loader":
			_b = _joint(self, Vector3(0, c + 1.15, -0.7))
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				for s4: float in [-0.7, 0.7]:
					mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(s4, -0.42, -1.35)), Vector3(0.16, 0.3, 2.9)))
			_c = _joint(_b, Vector3(0, -0.9, -2.7))
			_mesh(_c, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_box(Vector3(-1.4, -0.35, -1.0), Vector3(1.4, -0.27, 0.1), true)
				mb.add_box(Vector3(-1.4, -0.35, 0.02), Vector3(1.4, 0.75, 0.12), true)
				for s5: float in [-1.4, 1.36]:
					mb.add_box(Vector3(s5, -0.35, -0.85), Vector3(s5 + 0.05, 0.5, 0.1), true)
				_p(mb, 4)
				for t in 7:
					mb.add_box(Vector3(-1.32 + t * 0.42, -0.35, -1.2), Vector3(-1.2 + t * 0.42, -0.29, -0.98), true))
			_load = _joint(_c, Vector3.ZERO)
			var h2 := MeshInstance3D.new()
			h2.mesh = SpecialRig.heap(Vector3(2.5, 0.7, 0.95), Color(0.5, 0.42, 0.3))
			h2.position = Vector3(0, -0.2, -0.45)
			_load.add_child(h2)
		"digger":
			_a = _joint(self, Vector3(0, c + 0.55, -L * 0.5 + 0.35))
			_mesh(_a, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_cylinder(Vector3(0, -0.2, 0), Vector3(0, 0.7, 0), 0.42, 0.36, 14, true))
			_b = _joint(_a, Vector3(0, 0.6, 0))
			_mesh(_b, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_box(Vector3(-0.2, -0.22, -2.9), Vector3(0.2, 0.22, 0.1), true)
				_p(mb, 4)
				mb.add_cylinder(Vector3(0, 0.34, -0.2), Vector3(0, 0.34, -1.7), 0.07, 0.07, 8, true))
			_c = _joint(_b, Vector3(0, 0, -2.8))
			_mesh(_c, func(mb: MeshBuilder) -> void:
				_p(mb, 0)
				mb.add_box(Vector3(-0.15, -0.16, -2.1), Vector3(0.15, 0.16, 0.3), true))
			_d = _joint(_c, Vector3(0, 0, -2.05))
			_mesh(_d, func(mb: MeshBuilder) -> void:
				_p(mb, 1)
				mb.add_box(Vector3(-0.42, -0.1, -0.75), Vector3(0.42, -0.02, 0.05), true)
				mb.add_box(Vector3(-0.42, -0.1, -0.05), Vector3(0.42, 0.65, 0.05), true)
				for s6: float in [-0.42, 0.38]:
					mb.add_box(Vector3(s6, -0.1, -0.7), Vector3(s6 + 0.04, 0.55, 0.05), true)
				_p(mb, 4)
				for t2 in 4:
					mb.add_box(Vector3(-0.36 + t2 * 0.21, -0.1, -0.92), Vector3(-0.27 + t2 * 0.21, -0.04, -0.72), true))
			_load = _joint(_d, Vector3.ZERO)
			var h3 := MeshInstance3D.new()
			h3.mesh = SpecialRig.heap(Vector3(0.74, 0.45, 0.62), Color(0.42, 0.33, 0.22))
			h3.position = Vector3(0, 0.1, -0.36)
			_load.add_child(h3)
		"sweep":
			for s7: float in [-1.0, 1.0]:
				var br := _joint(self, Vector3(s7 * W * 0.42, 0.12, -L * 0.5 + 0.35))
				_mesh(br, func(mb: MeshBuilder) -> void:
					_p(mb, 1)
					mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 0.12, 0), 0.52, 0.3, 14, true)
					_p(mb, 0, true)
					for j in 6:
						mb.add_box_t(Transform3D(Basis(Vector3.UP, TAU * j / 6.0), Vector3(0, 0.02, 0) + Basis(Vector3.UP, TAU * j / 6.0) * Vector3(0.5, 0, 0)), Vector3(0.24, 0.05, 0.05)))
				if _a == null:
					_a = br
				else:
					_b = br

## a heap of sand or earth: a low cone with a soft edge
static func heap(size: Vector3, c: Color, segs := 14) -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.col = c
	var top := Vector3(0, size.y, 0)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var w0 := 0.92 + 0.08 * sin(i * 2.7)
		var w1 := 0.92 + 0.08 * sin((i + 1) % segs * 2.7)
		var o0 := Vector3(cos(a0) * size.x * 0.5 * w0, 0, sin(a0) * size.z * 0.5 * w0)
		var o1 := Vector3(cos(a1) * size.x * 0.5 * w1, 0, sin(a1) * size.z * 0.5 * w1)
		var m0 := o0 * 0.45 + Vector3(0, size.y * 0.78, 0)
		var m1 := o1 * 0.45 + Vector3(0, size.y * 0.78, 0)
		var n := (o0 + o1).normalized() * 0.6 + Vector3(0, 0.8, 0)
		mb.add_tri(o0, m0, m1, n.normalized())
		mb.add_tri(o0, m1, o1, n.normalized())
		mb.add_tri(m0, top, m1, (n + Vector3.UP).normalized())
	return mb.commit(null, Mats.get_mat("vcolor"))

func _process(delta: float) -> void:
	k = move_toward(k, aim, delta * 0.38)
	turn = lerp_angle(turn, turn_aim, clampf(delta * (1.6 if bed == "crane" else 5.0), 0.0, 1.0))
	reach = move_toward(reach, reach_aim, delta * 3.0)
	if spin > 0.0:
		if bed == "mixer":
			_b.rotation.z += delta * spin
		elif bed == "sweep":
			_a.rotation.y += delta * spin * 4.0
			_b.rotation.y -= delta * spin * 4.0
	if absf(k - _posed) > 0.0005 or bed in ["fire", "ladder", "crane", "digger"]:
		_pose()

func _pose() -> void:
	_posed = k
	var L: float = v.spec["len"]
	if _load != null and bed != "crane":
		_load.visible = full
	match bed:
		"fire":
			_a.rotation.y = turn
			_b.rotation.x = tilt
		"rescue":
			_b.position.y = 0.42 + 2.4 * k
		"ladder":
			_a.rotation.y = turn * clampf(k * 3.0, 0.0, 1.0)
			_b.rotation.x = lerpf(-0.02, 1.15, smoothstep(0.0, 0.5, k))
			var out := smoothstep(0.3, 1.0, k)
			_c.position.z = -out * (L - 3.0)
			_d.position.z = -out * (L - 3.2)
			_e.rotation.x = -_b.rotation.x
		"crane":
			_a.rotation.y = turn * clampf(k * 3.0, 0.0, 1.0)
			_b.rotation.x = lerpf(0.0, acos(clampf((reach + 0.9) / (2.0 * L - 6.2), 0.1, 0.99)), smoothstep(0.0, 0.6, k))
			_c.position.z = -smoothstep(0.3, 1.0, k) * (L - 3.6)
			_d.rotation.x = -_b.rotation.x
			var ln := rope()
			_e.scale = Vector3(1, ln, 1)
			_load.position.y = -ln
		"dump":
			_b.rotation.x = lerpf(0.0, 0.85, smoothstep(0.0, 1.0, k))
		"loader":
			_b.rotation.x = lerpf(0.0, 0.85, k)
			_c.rotation.x = -_b.rotation.x + (0.35 if full else 0.0)
		"digger":
			_a.rotation.y = turn
			var u := smoothstep(0.0, 1.0, k)
			_b.rotation.x = lerpf(0.95, 0.12, u)
			_c.rotation.x = lerpf(-2.3, -1.15, u)
			_d.rotation.x = lerpf(-0.6, 0.35, u)

var hook := 1.2                   # metres of the rope of the crane
var reach := 9.0                  # how far from its foot the hook of the crane hangs
var reach_aim := 9.0
func rope() -> float:
	return hook

## the tip: the basket of the ladder, the hook of the crane, the mouth of the cannon, the teeth of the bucket
func tip() -> Vector3:
	match bed:
		"fire": return _b.global_transform * Vector3(0, 0, -1.35)
		"ladder": return _e.global_transform * Vector3(0, 0.0, -0.55)
		"crane": return _load.global_transform * Vector3(0, -0.7, 0)
		"loader": return _c.global_transform * Vector3(0, -0.3, -0.9)
		"digger": return _d.global_transform * Vector3(0, -0.1, -0.7)
		"dump": return _b.global_transform * Vector3(0, 0.1, 0.9)
		"mixer": return _c.global_transform * Vector3(0, -0.8, 1.0)
	return v.global_position

func muzzle() -> Vector3:
	return -_b.global_basis.z.normalized() if bed == "fire" else -global_basis.z

## turns towards a place (cannon, ladder, crane, arm)
func face(p: Vector3) -> void:
	if _a == null:
		return
	var l := v.global_transform.affine_inverse() * p - _a.position
	turn_aim = atan2(-l.x, -l.z)

## the foot of the boom and its head
func foot() -> Vector3:
	return _a.global_position

func head() -> Vector3:
	return _d.global_position

func ready() -> bool:
	return absf(k - aim) < 0.02
