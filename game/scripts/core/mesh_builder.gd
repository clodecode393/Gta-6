class_name MeshBuilder
extends RefCounted
## Fast procedural geometry builder backed by packed arrays (much faster than SurfaceTool in GDScript).
## Winding is fixed automatically from the supplied normal, so callers never worry about face orientation.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var col := Color(1, 1, 1, 1)
var uv2 := Vector2.ZERO
var bone := 0
var use_uv2 := false
var use_bones := false
var smooth_group := false

func clear() -> void:
	verts.clear(); norms.clear(); uvs.clear(); uv2s.clear(); cols.clear(); idx.clear(); bones.clear(); weights.clear()

func is_empty() -> bool:
	return idx.is_empty()

func vcount() -> int:
	return verts.size()

func add_vert(p: Vector3, n: Vector3, uv: Vector2) -> int:
	verts.append(p); norms.append(n); uvs.append(uv); cols.append(col)
	if use_uv2:
		uv2s.append(uv2)
	if use_bones:
		bones.append(bone); bones.append(0); bones.append(0); bones.append(0)
		weights.append(1.0); weights.append(0.0); weights.append(0.0); weights.append(0.0)
	return verts.size() - 1

func add_vert_w(p: Vector3, n: Vector3, uv: Vector2, b0: int, b1: int, w0: float) -> int:
	verts.append(p); norms.append(n); uvs.append(uv); cols.append(col)
	if use_uv2:
		uv2s.append(uv2)
	bones.append(b0); bones.append(b1); bones.append(0); bones.append(0)
	weights.append(w0); weights.append(1.0 - w0); weights.append(0.0); weights.append(0.0)
	return verts.size() - 1

func tri_idx(a: int, b: int, c: int, n: Vector3) -> void:
	# Godot front faces are clockwise; flip if the geometric normal disagrees with n.
	var cr := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if cr.dot(n) > 0.0:
		idx.append(a); idx.append(c); idx.append(b)
	else:
		idx.append(a); idx.append(b); idx.append(c)

## Quad p0..p3 in order around the perimeter. uv given per corner.
func add_quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3,
		uv0 := Vector2(0, 0), uv1 := Vector2(1, 0), uv2v := Vector2(1, 1), uv3 := Vector2(0, 1)) -> void:
	var a := add_vert(p0, n, uv0)
	var b := add_vert(p1, n, uv1)
	var c := add_vert(p2, n, uv2v)
	var d := add_vert(p3, n, uv3)
	var cr := (p1 - p0).cross(p2 - p0)
	if cr.length_squared() < 1e-12:
		cr = (p2 - p0).cross(p3 - p0)
	if cr.dot(n) > 0.0:
		idx.append_array([a, c, b, a, d, c])
	else:
		idx.append_array([a, b, c, a, c, d])

## Quad with UVs in metres (u along p0->p1, v along p0->p3), offset by uv_off.
func add_quad_m(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, uv_off := Vector2.ZERO) -> void:
	var w := p0.distance_to(p1)
	var h := p0.distance_to(p3)
	add_quad(p0, p1, p2, p3, n, uv_off, uv_off + Vector2(w, 0), uv_off + Vector2(w, h), uv_off + Vector2(0, h))

func add_tri(p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, uv0 := Vector2.ZERO, uv1 := Vector2.ZERO, uv2v := Vector2.ZERO) -> void:
	var a := add_vert(p0, n, uv0)
	var b := add_vert(p1, n, uv1)
	var c := add_vert(p2, n, uv2v)
	tri_idx(a, b, c, n)

## Axis aligned box from min corner to max corner. Facade UVs in metres: u along the face, v = height above base_y.
func add_box(mn: Vector3, mx: Vector3, bottom := false, top := true, base_y := NAN) -> void:
	var by := mn.y if is_nan(base_y) else base_y
	var vy0 := mn.y - by
	var vy1 := mx.y - by
	var c := [Vector3(mn.x, 0, mn.z), Vector3(mx.x, 0, mn.z), Vector3(mx.x, 0, mx.z), Vector3(mn.x, 0, mx.z)]
	var ns := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var u0 := 0.0
	for i in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var w := a.distance_to(b)
		add_quad(Vector3(a.x, mn.y, a.z), Vector3(b.x, mn.y, b.z), Vector3(b.x, mx.y, b.z), Vector3(a.x, mx.y, a.z), ns[i],
			Vector2(u0, vy0), Vector2(u0 + w, vy0), Vector2(u0 + w, vy1), Vector2(u0, vy1))
		u0 += w
	if top:
		add_quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP,
			Vector2(mn.x, mn.z), Vector2(mx.x, mn.z), Vector2(mx.x, mx.z), Vector2(mn.x, mx.z))
	if bottom:
		add_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN,
			Vector2(mn.x, mn.z), Vector2(mx.x, mn.z), Vector2(mx.x, mx.z), Vector2(mn.x, mx.z))

## Oriented box: transform t applied to a unit-centred box of given size.
func add_box_t(t: Transform3D, size: Vector3, bottom := true) -> void:
	var h := size * 0.5
	var corners := []
	for z: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for x: float in [-1.0, 1.0]:
				corners.append(t * Vector3(h.x * x, h.y * y, h.z * z))
	# corner index = xi + yi*2 + zi*4
	var faces := [
		[[0, 1, 3, 2], Vector3(0, 0, -1), Vector2(size.x, size.y)],
		[[4, 5, 7, 6], Vector3(0, 0, 1), Vector2(size.x, size.y)],
		[[0, 4, 6, 2], Vector3(-1, 0, 0), Vector2(size.z, size.y)],
		[[1, 5, 7, 3], Vector3(1, 0, 0), Vector2(size.z, size.y)],
		[[2, 3, 7, 6], Vector3(0, 1, 0), Vector2(size.x, size.z)],
		[[0, 1, 5, 4], Vector3(0, -1, 0), Vector2(size.x, size.z)],
	]
	for f in faces:
		var ids: Array = f[0]
		var n: Vector3 = t.basis * (f[1] as Vector3)
		if not bottom and (f[1] as Vector3).y < -0.5:
			continue
		var s: Vector2 = f[2]
		add_quad(corners[ids[0]], corners[ids[1]], corners[ids[2]], corners[ids[3]], n.normalized(),
			Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(0, s.y))

## Cylinder / cone frustum between points a and b.
func add_cylinder(a: Vector3, b: Vector3, r0: float, r1: float, segs := 8, caps := true, rx_scale := 1.0) -> void:
	var axis := (b - a)
	var len := axis.length()
	if len < 1e-5:
		return
	axis /= len
	var side := Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT
	var u := axis.cross(side).normalized()
	var v := axis.cross(u).normalized()
	var base := vcount()
	for i in segs + 1:
		var ang := TAU * float(i) / float(segs)
		var dir := (u * cos(ang) * rx_scale + v * sin(ang)).normalized()
		var off := u * cos(ang) * rx_scale + v * sin(ang)
		var n := (dir + axis * ((r0 - r1) / len)).normalized()
		add_vert(a + off * r0, n, Vector2(float(i) / segs, 0))
		add_vert(b + off * r1, n, Vector2(float(i) / segs, 1))
	for i in segs:
		var i0 := base + i * 2
		var nmid := norms[i0]
		tri_idx(i0, i0 + 2, i0 + 1, nmid)
		tri_idx(i0 + 1, i0 + 2, i0 + 3, nmid)
	if caps:
		for e in [[a, r0, -axis], [b, r1, axis]]:
			var c: Vector3 = e[0]
			var r: float = e[1]
			if r <= 0.0001:
				continue
			var n2: Vector3 = e[2]
			var ci := add_vert(c, n2, Vector2(0.5, 0.5))
			var first := vcount()
			for i in segs:
				var ang := TAU * float(i) / float(segs)
				add_vert(c + (u * cos(ang) * rx_scale + v * sin(ang)) * r, n2, Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5))
			for i in segs:
				tri_idx(ci, first + i, first + (i + 1) % segs, n2)

## Ellipsoid.
func add_sphere(c: Vector3, r: Vector3, segs := 10, rings := 6) -> void:
	var base := vcount()
	for j in rings + 1:
		var phi := PI * float(j) / rings
		for i in segs + 1:
			var th := TAU * float(i) / segs
			var unit := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			add_vert(c + unit * r, (unit / r).normalized(), Vector2(float(i) / segs, float(j) / rings))
	for j in rings:
		for i in segs:
			var a := base + j * (segs + 1) + i
			var b := a + segs + 1
			var n := norms[a] + norms[b + 1]
			tri_idx(a, a + 1, b, n)
			tri_idx(a + 1, b + 1, b, n)

## Extrude a 2D polygon (in XY plane, x forward, y up) along Z from z0 to z1. Used for car bodies.
## poly must be convex-ish and ordered; side faces get smooth-ish normals when smooth=true.
func add_extruded_profile(poly: PackedVector2Array, z0: float, z1: float, inset_top := 0.0, smooth := false) -> void:
	var n := poly.size()
	var zc := (z0 + z1) * 0.5
	# side walls (the polygon outline swept along z)
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var edge := (b - a)
		var nn := Vector3(edge.y, -edge.x, 0).normalized()
		# inset narrows the upper parts (cabin) for a tapered look
		var ia := inset_top * clampf(a.y, 0.0, 2.0)
		var ib := inset_top * clampf(b.y, 0.0, 2.0)
		var p0 := Vector3(a.x, a.y, z0 + ia)
		var p1 := Vector3(b.x, b.y, z0 + ib)
		var p2 := Vector3(b.x, b.y, z1 - ib)
		var p3 := Vector3(a.x, a.y, z1 - ia)
		if nn.y < -0.9:
			nn = Vector3.DOWN
		add_quad(p0, p1, p2, p3, nn, Vector2(a.x, z0), Vector2(b.x, z0), Vector2(b.x, z1), Vector2(a.x, z1))
	# end caps (fan triangulation)
	for side in [0, 1]:
		var z := z0 if side == 0 else z1
		var nn2 := Vector3(0, 0, -1) if side == 0 else Vector3(0, 0, 1)
		var cen := Vector2.ZERO
		for p in poly:
			cen += p
		cen /= n
		var ic := add_vert(Vector3(cen.x, cen.y, lerpf(z, zc, 0.0) + (inset_top * clampf(cen.y, 0.0, 2.0) * (1.0 if side == 0 else -1.0))), nn2, Vector2(cen.x, cen.y))
		var first := vcount()
		for p in poly:
			var ins := inset_top * clampf(p.y, 0.0, 2.0) * (1.0 if side == 0 else -1.0)
			add_vert(Vector3(p.x, p.y, z + ins), nn2, Vector2(p.x, p.y))
		for i in n:
			tri_idx(ic, first + i, first + (i + 1) % n, nn2)

## Heightfield grid: cells nx*nz of size step starting at origin (x0,z0). h(i,j) callable returns height.
func add_grid(x0: float, z0: float, step: float, nx: int, nz: int, heights: PackedFloat32Array, normals: PackedVector3Array,
		colors: PackedColorArray) -> void:
	var base := vcount()
	for j in nz + 1:
		for i in nx + 1:
			var k := j * (nx + 1) + i
			var p := Vector3(x0 + i * step, heights[k], z0 + j * step)
			verts.append(p); norms.append(normals[k]); uvs.append(Vector2(p.x, p.z))
			cols.append(colors[k] if colors.size() > k else col)
			if use_uv2:
				uv2s.append(uv2)
	for j in nz:
		for i in nx:
			var a := base + j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			# clockwise when seen from above (+Y)
			idx.append_array([a, b, d, a, d, c])

func transform_from(start_vertex: int, t: Transform3D) -> void:
	for i in range(start_vertex, verts.size()):
		verts[i] = t * verts[i]
		norms[i] = (t.basis * norms[i]).normalized()

func arrays() -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	if use_uv2 and uv2s.size() == verts.size():
		arr[Mesh.ARRAY_TEX_UV2] = uv2s
	if use_bones and bones.size() == verts.size() * 4:
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

## Append this builder as a surface to mesh (creates the mesh if null). Returns mesh.
func commit(mesh: ArrayMesh = null, mat: Material = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if idx.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	if mat:
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh

## Trimesh faces for ConcavePolygonShape3D.
func faces() -> PackedVector3Array:
	var f := PackedVector3Array()
	f.resize(idx.size())
	for i in idx.size():
		f[i] = verts[idx[i]]
	return f
