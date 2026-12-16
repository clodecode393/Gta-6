class_name StaticCollider
extends RefCounted
## Thin wrapper over PhysicsServer3D static bodies: thousands of shapes without scene-node overhead.

var body: RID
var shapes: Array[RID] = []

func _init(space: RID, owner_id: int, layer := 1) -> void:
	body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, layer)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, owner_id)
	PhysicsServer3D.body_set_param(body, PhysicsServer3D.BODY_PARAM_FRICTION, 0.9)
	PhysicsServer3D.body_set_space(body, space)

func add_box(xf: Transform3D, size: Vector3) -> int:
	var s := PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(s, size * 0.5)
	PhysicsServer3D.body_add_shape(body, s, xf)
	shapes.append(s)
	return shapes.size() - 1

func add_aabb(mn: Vector3, mx: Vector3) -> int:
	return add_box(Transform3D(Basis(), (mn + mx) * 0.5), (mx - mn).abs())

func add_cyl(pos: Vector3, radius: float, h: float) -> int:
	var s := PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(s, {"radius": radius, "height": h})
	PhysicsServer3D.body_add_shape(body, s, Transform3D(Basis(), pos + Vector3(0, h * 0.5, 0)))
	shapes.append(s)
	return shapes.size() - 1

func add_trimesh(faces: PackedVector3Array) -> int:
	if faces.is_empty():
		return -1
	var s := PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(s, {"faces": faces, "backface_collision": false})
	PhysicsServer3D.body_add_shape(body, s, Transform3D())
	shapes.append(s)
	return shapes.size() - 1

func set_disabled(i: int, d: bool) -> void:
	if i >= 0 and i < shapes.size():
		PhysicsServer3D.body_set_shape_disabled(body, i, d)

func free_all() -> void:
	if body.is_valid():
		PhysicsServer3D.free_rid(body)
	for s in shapes:
		PhysicsServer3D.free_rid(s)
	shapes.clear()
	body = RID()
