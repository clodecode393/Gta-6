class_name PortCrane
extends RefCounted
## A ship-to-shore crane of the player's own port. By itself it carries containers between the ship at the quay (or the
## yard when there is none) and a lorry; in CraneJob the player drives it. The frame of the crane: X along the quay,
## −Z out to the sea, heights above the ground of the plot. `h` is the lower edge of the spreader.

const BOX := Vector3(12.1, 2.58, 2.5)
const UP := 30.5
const LANE := -9.0               # where the lorry stands
const BED := 1.35                # the floor of its trailer
const REACH := Vector2(-52.0, 11.0)
const COLORS := [Color(0.7, 0.15, 0.1), Color(0.1, 0.3, 0.6), Color(0.15, 0.5, 0.25), Color(0.85, 0.55, 0.1), Color(0.62, 0.62, 0.6), Color(0.45, 0.2, 0.5)]

var node := Node3D.new()         # the whole gantry
var trolley := Node3D.new()
var ropes: Array = []
var spreader := Node3D.new()
var load_: MeshInstance3D
var lorry := Node3D.new()
var cargo: MeshInstance3D        # on the lorry
var home := Vector3.ZERO
var gx := 0.0
var tz := LANE
var h := UP
var held := false
var color := 0
var driver: CraneJob = null
var _step := 0
var _rest := 0.0
var _go := -1.0                  # the lorry on its way: 0–1 off, 1–2 back

func setup(kit: BuildKit, at: Vector3, acc: Color, tint: int) -> void:
	home = at
	color = tint
	node.position = at
	kit.root.add_child(node)
	var m := MeshBuilder.new()
	m.col = acc
	for x: float in [-9.0, 9.0]:
		for z: float in [-15.4, -1.6]:
			m.add_box(Vector3(x - 0.6, 0.9, z - 0.6), Vector3(x + 0.6, 34.0, z + 0.6))
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), at + Vector3(x, 9.0, z)), Vector3(1.3, 18.0, 1.3))
		m.add_box(Vector3(x - 0.5, 12.0, -15.0), Vector3(x + 0.5, 13.0, -2.0))
		m.add_box(Vector3(x - 0.5, 33.0, -16.0), Vector3(x + 0.5, 34.4, 0.0))
	for z2: float in [-15.4, -1.6]:
		m.add_box(Vector3(-9.0, 17.0, z2 - 0.45), Vector3(9.0, 18.0, z2 + 0.45))
	# the boom: two girders out over the ship
	for bx: float in [-3.2, 2.4]:
		m.add_box(Vector3(bx, 34.2, REACH.x - 3.0), Vector3(bx + 0.8, 36.0, REACH.y + 3.0))
	m.add_box(Vector3(-3.2, 34.2, REACH.x - 3.6), Vector3(3.2, 36.0, REACH.x - 2.8))
	m.add_box(Vector3(-3.2, 34.2, REACH.y + 2.8), Vector3(3.2, 36.0, REACH.y + 3.6))
	# the mast and its stays
	for x3: float in [-2.8, 2.8]:
		m.add_cylinder(Vector3(x3, 36.0, -15.0), Vector3(x3 * 0.4, 48.0, -13.0), 0.4, 0.3, 6)
		m.add_cylinder(Vector3(x3 * 0.4, 47.6, -13.0), Vector3(x3, 36.0, REACH.x + 8.0), 0.12, 0.12, 5, false)
		m.add_cylinder(Vector3(x3 * 0.4, 47.6, -13.0), Vector3(x3, 36.0, REACH.y), 0.12, 0.12, 5, false)
	m.col = Color(0.85, 0.86, 0.86)
	m.add_box(Vector3(-3.0, 36.0, 3.0), Vector3(3.0, 40.0, 11.0))
	m.col = Color(0.15, 0.15, 0.17)
	for x4: float in [-9.0, 9.0]:
		for z4: float in [-15.4, -1.6]:
			m.add_box(Vector3(x4 - 2.2, 0.0, z4 - 0.5), Vector3(x4 + 2.2, 0.9, z4 + 0.5))
	node.add_child(_mesh(m))
	node.add_child(trolley)
	var t := MeshBuilder.new()
	t.col = Color(0.3, 0.32, 0.35)
	t.add_box(Vector3(-3.3, 33.6, -2.0), Vector3(3.3, 34.3, 2.0), true)
	t.col = Color(0.92, 0.93, 0.93)
	t.add_box(Vector3(3.4, 31.0, 1.0), Vector3(5.6, 33.4, 3.6), true)
	t.col = Color(0.1, 0.15, 0.2)
	t.add_box(Vector3(3.5, 31.3, 0.92), Vector3(5.5, 32.8, 1.02), true)
	trolley.add_child(_mesh(t))
	var r := MeshBuilder.new()
	r.col = Color(0.08, 0.08, 0.09)
	r.add_cylinder(Vector3.ZERO, Vector3(0, 1, 0), 0.05, 0.05, 5, false)
	var rm := r.commit(null, BuildKit.mat("matte"))
	for q: Vector2 in [Vector2(-2.4, -0.9), Vector2(2.4, -0.9), Vector2(-2.4, 0.9), Vector2(2.4, 0.9)]:
		var mi := MeshInstance3D.new()
		mi.mesh = rm
		mi.position = Vector3(q.x, 0, q.y)
		trolley.add_child(mi)
		ropes.append(mi)
	trolley.add_child(spreader)
	var s := MeshBuilder.new()
	s.col = Color(0.95, 0.78, 0.1)
	s.add_box(Vector3(-2.8, 0.35, -1.1), Vector3(2.8, 0.75, 1.1), true)
	s.add_box(Vector3(-6.0, 0.0, -0.3), Vector3(6.0, 0.38, 0.3), true)
	for x5: float in [-6.0, 5.7]:
		s.add_box(Vector3(x5, 0.0, -1.2), Vector3(x5 + 0.3, 0.3, 1.2), true)
	spreader.add_child(_mesh(s))
	load_ = container(color)
	load_.position.y = -BOX.y * 0.5
	load_.visible = false
	spreader.add_child(load_)
	kit.root.add_child(lorry)
	lorry.position = at
	lorry.add_child(_lorry(acc))
	cargo = container(color + 1)
	cargo.position = Vector3(0, BED + BOX.y * 0.5, LANE)
	lorry.add_child(cargo)
	place()

static func _mesh(m: MeshBuilder) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit(null, BuildKit.mat("matte"))
	return mi

static func container(c: int) -> MeshInstance3D:
	var m := MeshBuilder.new()
	m.col = COLORS[posmod(c, COLORS.size())]
	m.add_box(-BOX * 0.5, BOX * 0.5, true)
	m.col = m.col.darkened(0.25)
	for k in 10:
		var x := -5.4 + k * 1.2
		for z: float in [-1.0, 1.0]:
			m.add_box(Vector3(x, -1.15, minf(z * 1.25, z * 1.29)), Vector3(x + 0.5, 1.15, maxf(z * 1.25, z * 1.29)))
	return _mesh(m)

func _lorry(acc: Color) -> MeshInstance3D:
	var m := MeshBuilder.new()
	m.col = Color(0.2, 0.21, 0.23)
	m.add_box(Vector3(-6.4, 1.0, LANE - 1.1), Vector3(6.4, BED, LANE + 1.1), true)
	m.col = acc.lerp(Color.WHITE, 0.15)
	m.add_box(Vector3(6.9, 0.7, LANE - 1.2), Vector3(9.2, 3.4, LANE + 1.2), true)
	m.col = Color(0.1, 0.14, 0.19)
	m.add_box(Vector3(9.0, 2.0, LANE - 1.05), Vector3(9.24, 3.1, LANE + 1.05), true)
	m.add_box(Vector3(7.6, 2.0, LANE - 1.24), Vector3(8.9, 3.0, LANE + 1.24), true)
	for x: float in [-5.4, -4.2, 5.2, 8.2]:
		for z: float in [-1.0, 1.0]:
			m.add_cylinder(Vector3(x, 0.5, LANE + z * 0.75), Vector3(x, 0.5, LANE + z * 1.15), 0.5, 0.5, 10)
	return _mesh(m)

func place() -> void:
	node.position = home + Vector3(gx, 0, 0)
	trolley.position = Vector3(0, 0, tz)
	spreader.position = Vector3(0, h, 0)
	load_.visible = held
	for r: MeshInstance3D in ropes:
		r.position.y = h + 0.7
		r.scale = Vector3(1, maxf(33.6 - h - 0.7, 0.1), 1)

static func ship() -> Ship:
	var w := GameWorld.instance
	if w == null or w.sea == null:
		return null
	for id: String in ["g1", "g2"]:
		var q := Sea.where(id, Sea.now())
		if Sea.at_berth(q) and String(q["b"]) == "G0" and w.sea.ships.has(id):
			return w.sea.ships[id]["node"]
	return null

func paint(c: int) -> void:
	color = c
	load_.mesh = container(c).mesh

func lorry_leaves() -> void:
	_go = 0.0

func lorry_there() -> bool:
	return _go < 0.0

func _drive(d: float) -> void:
	if _go < 0.0:
		return
	var was := _go
	_go += d * 0.24
	if was < 1.0 and _go >= 1.0:
		cargo.visible = false
	var f := _go if _go < 1.0 else 2.0 - _go
	lorry.position = home + Vector3((34.0 if _go < 1.0 else -34.0) * f * f, 0, 0)
	lorry.visible = f < 0.93
	if _go >= 2.0:
		_go = -1.0
		lorry.position = home

## by itself: lorry -> ship (or yard), then the way back empty
func tick(d: float) -> void:
	_drive(d)
	if driver != null:
		return
	if gx != 0.0:
		gx = move_toward(gx, 0.0, d * 2.0)
	if _rest > 0.0:
		_rest -= d
		return
	var at_sea := ship() != null
	var goal := Vector2(-34.0, 26.5) if at_sea else Vector2(4.8, 5.16 + BOX.y)
	var to := [Vector2(LANE, UP), Vector2(LANE, BED + BOX.y), Vector2(LANE, UP), Vector2(goal.x, UP), goal, Vector2(goal.x, UP)][_step] as Vector2
	tz = move_toward(tz, to.x, d * 5.5)
	if absf(tz - to.x) < 0.01:
		h = move_toward(h, to.y, d * 5.0)
		if absf(h - to.y) < 0.01:
			match _step:
				1:
					if not lorry_there() or not cargo.visible:
						if lorry_there():
							cargo.visible = true
						return
					held = true
					paint(color + 1)
					cargo.visible = false
					lorry_leaves()
					_rest = 1.0
				4:
					held = false
					_rest = 1.2
			_step = (_step + 1) % 6
	place()
