extends Node
func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		t += idx.size() / 3 if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
func _ready() -> void:
	var h := Humanoid.new()
	add_child(h)
	h.set_look(Humanoid.random_look(RandomNumberGenerator.new()))
	print("MESH humanoid tris=", _tris(h.mesh_instance.mesh))
	h.set_lod(1)
	print("MESH humanoid_lod tris=", _tris(h.mesh_instance.mesh))
	for id in ["mirado", "vesper", "hauler", "skat", "police"]:
		var d := VehicleCatalog.build(id)
		print("MESH vehicle %s body=%d lod=%d wheel=%d x%d" % [id, _tris(d["body"]), _tris(d["lod"]), _tris(d["wheel"]) if d.has("wheel") else 0, (d["wheels"] as Array).size()])
	for t in ["lamp", "traffic_light", "tree", "pine", "palm", "bush", "far_tree", "far_pine", "bench", "trash", "hydrant", "bus_stop", "hedge", "umbrella", "sunbed"]:
		print("MESH prop %s tris=%d" % [t, _tris(PropLib.mesh(t))])
	get_tree().quit()
