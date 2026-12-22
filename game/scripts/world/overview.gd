class_name Overview
extends Node3D
## What one sees of the ground from an aeroplane: the streets and roads are laid out only a few hundred metres around
## the player, so from high up every land gets a flat drawing of its roads and blocks, one mesh for each.

const HIGH := 95.0

var world: GameWorld
var gen: WorldGen
var high := false
var _maps := {}          # land ("" = San Mirado) -> MeshInstance3D, or {"task", "mb"} while it is being counted
var _t := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen

func _exit_tree() -> void:
	for k in _maps:
		if _maps[k] is Dictionary:
			WorkerThreadPool.wait_for_task_completion(int(_maps[k]["task"]))

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or world == null or not world.ready_done:
		return
	_t = 0.4
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var now := not Isles.is_room(p) and p.y > (HIGH if not high else HIGH - 25.0) and p.y - maxf(gen.height_at(p.x, p.z), 0.0) > (70.0 if not high else 45.0)
	if now != high:
		high = now
		world.streamer.set_high(high)
	for land: String in ([""] + world.isle.up.keys()) if high else []:
		if not _maps.has(land):
			var mb := MeshBuilder.new()
			_maps[land] = {"mb": mb, "task": WorkerThreadPool.add_task(_draw.bind(land, mb), false, "overview")}
			break
	for land: String in _maps.keys():
		if _maps[land] is Dictionary:
			var job: Dictionary = _maps[land]
			if WorkerThreadPool.is_task_completed(int(job["task"])):
				WorkerThreadPool.wait_for_task_completion(int(job["task"]))
				var mi := MeshInstance3D.new()
				mi.mesh = (job["mb"] as MeshBuilder).commit(null, BuildKit.mat("matte"))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				_maps[land] = mi
		if _maps[land] is MeshInstance3D:
			(_maps[land] as MeshInstance3D).visible = high and (land == "" or world.isle.up.has(land))

## runs on a worker thread
func _draw(land: String, mb: MeshBuilder) -> void:
	for k in gen.cells:
		var c: Dictionary = gen.cells[k]
		if String(c.get("isle", "")) != land or not c.has("slab") or bool(c.get("sloped", false)):
			continue
		var kind := String(c["kind"])
		match kind:
			"park": mb.col = Color(0.2, 0.33, 0.14)
			"parking", "gas", "containers", "yard": mb.col = Color(0.3, 0.3, 0.32)
			_: mb.col = Color(0.46, 0.45, 0.43) if world.builder._ground_kind(c) == 1 else Color(0.33, 0.4, 0.25)
		var r: Rect2 = c["slab"]
		_quad(mb, Vector3(r.position.x, float(c["y"]) + 0.9, r.position.y), Vector3(r.end.x, float(c["y"]) + 0.9, r.position.y), Vector3(r.end.x, float(c["y"]) + 0.9, r.end.y), Vector3(r.position.x, float(c["y"]) + 0.9, r.end.y))
	mb.col = Color(0.17, 0.17, 0.18)
	var span: Vector2i = Vector2i(0, gen.home_edges) if land == "" else gen.isle_edges.get(land, Vector2i.ZERO)
	for e in range(span.x, span.y):
		var ed: Dictionary = gen.edges[e]
		if ed["tunnel"] or not gen.live_edge(e):
			continue
		var a := gen.nodes[ed["a"]]
		var b := gen.nodes[ed["b"]]
		var side := (b - a).cross(Vector3.UP).normalized() * float(ed["width"]) * 0.5
		var up_ := Vector3(0, 1.4, 0)
		_quad(mb, a - side + up_, a + side + up_, b + side + up_, b - side + up_)

static func _quad(mb: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	mb.add_quad(a, b, c, d, Vector3.UP)
	mb.add_quad(d, c, b, a, Vector3.UP)
