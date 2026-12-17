extends Node
## Builds every vehicle model and prints triangle counts and sanity checks.
func _tris(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		t += idx.size() / 3 if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t

func _ready() -> void:
	var ids := VehicleCatalog.ids()
	var brands := {}
	var bad := []
	var tmax := 0
	var tsum := 0
	var n := 0
	for id in ids:
		var s := VehicleCatalog.spec(id)
		var d := VehicleCatalog.build(id)
		var body: Mesh = d["body"]
		var t := _tris(body)
		var tl := _tris(d["lod"]) if d.has("lod") and d["lod"] else 0
		var aabb := body.get_aabb()
		if s.get("real", false):
			brands[RealCars.brand_of(s)] = int(brands.get(RealCars.brand_of(s), 0)) + 1
			var L := float(s["len"])
			if absf(aabb.size.z - L) > 0.6 or aabb.size.y > float(s["hgt"]) + 0.6 or t < 100:
				bad.append("%s size %s vs L %.2f H %.2f tris %d" % [id, str(aabb.size), L, float(s["hgt"]), t])
			if float(s["top"]) <= 0.0 or int(s["price"]) < 0 or float(s["mass"]) < 500.0:
				bad.append(id + " bad specs")
		tmax = maxi(tmax, t)
		tsum += t
		n += 1
		if id in ["mb_g63", "lambo_huracan", "tesla_cyber", "rr_phantom", "bmw_m3", "porsche_911", "mirado", "bugatti_chiron"]:
			print("  %-16s %-40s body %5d tris, LOD %4d tris" % [id, s["name"], t, tl])
	print("CARS %d models, %d real brands, avg %d tris, max %d tris" % [n, brands.size(), tsum / maxi(n, 1), tmax])
	print("BRANDS ", brands)
	print("BAD ", bad)
	get_tree().quit()
