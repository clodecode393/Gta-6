class_name Humanoid
extends Node3D
## Procedural skinned character: shared meshes per body/hair/hat variant, one skeleton per instance,
## shared procedural AnimationLibrary, per-instance clothing colours via instance uniforms.

const BONES := [
	["root", -1, Vector3(0, 0, 0)], ["hips", 0, Vector3(0, 0.95, 0)], ["spine", 1, Vector3(0, 1.08, 0)],
	["chest", 2, Vector3(0, 1.28, 0)], ["neck", 3, Vector3(0, 1.50, 0)], ["head", 4, Vector3(0, 1.58, 0)],
	["upperarm_r", 3, Vector3(0.19, 1.44, 0)], ["forearm_r", 6, Vector3(0.21, 1.16, 0)], ["hand_r", 7, Vector3(0.22, 0.92, 0)],
	["upperarm_l", 3, Vector3(-0.19, 1.44, 0)], ["forearm_l", 9, Vector3(-0.21, 1.16, 0)], ["hand_l", 10, Vector3(-0.22, 0.92, 0)],
	["thigh_r", 1, Vector3(0.1, 0.92, 0)], ["shin_r", 12, Vector3(0.1, 0.50, 0)], ["foot_r", 13, Vector3(0.1, 0.08, 0)],
	["thigh_l", 1, Vector3(-0.1, 0.92, 0)], ["shin_l", 15, Vector3(-0.1, 0.50, 0)], ["foot_l", 16, Vector3(-0.1, 0.08, 0)],
]
enum Z {SKIN, HAIR, SHIRT, UARM, FARM, HIPS, THIGH, SHIN, SHOE, DARK, HAT, WHITE, LIP}
const HAIRS := ["short", "long", "bald", "bun", "buzz", "curly"]
const SKIN_TONES := [Color(0.98, 0.84, 0.72), Color(0.92, 0.74, 0.6), Color(0.82, 0.62, 0.48), Color(0.66, 0.46, 0.33),
	Color(0.5, 0.34, 0.24), Color(0.36, 0.24, 0.17)]
const HAIR_COLORS := [Color(0.08, 0.06, 0.05), Color(0.25, 0.15, 0.08), Color(0.45, 0.3, 0.15), Color(0.85, 0.7, 0.45),
	Color(0.55, 0.2, 0.08), Color(0.6, 0.6, 0.6), Color(0.15, 0.1, 0.1)]

static var _mesh_cache := {}
static var _library: AnimationLibrary
static var _material: ShaderMaterial
static var _lod := 0

static func _s(n: int) -> int:
	return n if _lod == 0 else maxi(4, int(n * 0.5))

var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var anim: AnimationPlayer
var current := ""
var look := {}
var female := false
var lod_level := 0
var _meshes: Array = []

## 0 = full detail, 1 = low-poly (distant characters)
func set_lod(level: int) -> void:
	if level != lod_level and not _meshes.is_empty():
		lod_level = level
		mesh_instance.mesh = _meshes[level]
		# distant characters don't need to be drawn again into the shadow map
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/humanoid.gdshader")
	return _material

func _init() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for b in BONES:
		skeleton.add_bone(b[0])
	for i in BONES.size():
		var b: Array = BONES[i]
		var parent: int = b[1]
		skeleton.set_bone_parent(i, parent)
		var pos: Vector3 = b[2]
		var local := pos - (BONES[parent][2] as Vector3) if parent >= 0 else pos
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
		skeleton.set_bone_pose_position(i, local)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Body"
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")
	mesh_instance.material_override = material()
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	add_child(anim)
	anim.add_animation_library("", library())

## look: {body:"m"/"f", skin:Color, hair:String, hair_color, shirt, pants, shoes, hat:bool, hat_color, sleeves, legs}
func set_look(l: Dictionary) -> void:
	look = l
	female = String(l.get("body", "m")) == "f"
	var key := "%s_%s_%s" % [l.get("body", "m"), l.get("hair", "short"), "hat" if l.get("hat", false) else "nohat"]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = _build_mesh(female, String(l.get("hair", "short")), bool(l.get("hat", false)), 0)
		_mesh_cache[key + "_lod"] = _build_mesh(female, String(l.get("hair", "short")), bool(l.get("hat", false)), 1)
	_meshes = [_mesh_cache[key], _mesh_cache[key + "_lod"]]
	mesh_instance.mesh = _meshes[lod_level]
	var mi := mesh_instance
	mi.set_instance_shader_parameter("skin_color", l.get("skin", SKIN_TONES[1]))
	mi.set_instance_shader_parameter("hair_color", l.get("hair_color", HAIR_COLORS[0]))
	mi.set_instance_shader_parameter("shirt_color", l.get("shirt", Color(0.2, 0.4, 0.7)))
	mi.set_instance_shader_parameter("pants_color", l.get("pants", Color(0.15, 0.17, 0.25)))
	mi.set_instance_shader_parameter("shoe_color", l.get("shoes", Color(0.1, 0.1, 0.1)))
	mi.set_instance_shader_parameter("hat_color", l.get("hat_color", Color(0.6, 0.1, 0.1)))
	mi.set_instance_shader_parameter("sleeves", float(l.get("sleeves", 1)))
	mi.set_instance_shader_parameter("legs", float(l.get("legs", 1)))
	var s := 0.94 if female else 1.0
	s *= float(l.get("height", 1.0))
	skeleton.scale = Vector3(s, s, s)

func set_flash(v: float) -> void:
	mesh_instance.set_instance_shader_parameter("flash", v)

static func random_look(rng: RandomNumberGenerator, female_chance := 0.5, district := -1) -> Dictionary:
	var f := rng.randf() < female_chance
	var hair: String = (["long", "bun", "long", "curly", "short"] if f else ["short", "buzz", "bald", "short", "curly"])[rng.randi() % 5]
	var rich := district == WorldGen.D.HILLS or district == WorldGen.D.BUSINESS
	var shirt := Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.8), rng.randf_range(0.3, 0.95))
	if rich and rng.randf() < 0.5:
		shirt = [Color(0.95, 0.95, 0.95), Color(0.1, 0.1, 0.12), Color(0.2, 0.25, 0.4)][rng.randi() % 3]
	var out := {
		"body": "f" if f else "m",
		"skin": SKIN_TONES[rng.randi() % SKIN_TONES.size()],
		"hair": hair,
		"hair_color": HAIR_COLORS[rng.randi() % HAIR_COLORS.size()],
		"shirt": shirt,
		"pants": [Color(0.12, 0.14, 0.25), Color(0.1, 0.1, 0.1), Color(0.45, 0.38, 0.28), Color(0.3, 0.3, 0.32), Color(0.55, 0.15, 0.15), Color(0.2, 0.35, 0.55)][rng.randi() % 6],
		"shoes": [Color(0.08, 0.08, 0.08), Color(0.9, 0.9, 0.9), Color(0.35, 0.2, 0.1), Color(0.6, 0.1, 0.1)][rng.randi() % 4],
		"hat": rng.randf() < 0.15,
		"hat_color": Color.from_hsv(rng.randf(), 0.6, 0.6),
		"sleeves": rng.randi_range(0, 2) if not rich else 2,
		"legs": 0 if rng.randf() < 0.2 else 1,
		"height": rng.randf_range(0.94, 1.06),
	}
	# the last good collection of the player's fashion house is to be seen in the streets
	var tr: Dictionary = Game.life["firm"].get("trend", {}) if Game.life.has("firm") else {}
	if not tr.is_empty() and Game.day <= int(tr["until"]) and randf() < float(tr["k"]):
		out["shirt"] = Color(String(tr["colors"][0]))
		out["pants"] = Color(String(tr["colors"][1]))
		out["shoes"] = Color(String(tr["colors"][2]))
	return out

func play(name: String, blend := 0.2, speed := 1.0) -> void:
	if current != name:
		current = name
		anim.play(name, blend)
	anim.speed_scale = speed

# ------------------------------------------------------------------ mesh
static func _part_weights(mb: MeshBuilder, start: int, bone: int, parent: int, joint: Vector3, blend: float) -> void:
	for v in range(start, mb.verts.size()):
		var d := mb.verts[v].distance_to(joint)
		var w := 0.5 + 0.5 * smoothstep(0.0, blend, d)
		mb.bones[v * 4] = bone
		mb.bones[v * 4 + 1] = parent
		mb.weights[v * 4] = w
		mb.weights[v * 4 + 1] = 1.0 - w

static func _zone(mb: MeshBuilder, z: int) -> void:
	mb.col = Color(float(z) / 20.0, 0, 0, 1)

static func _limb(mb: MeshBuilder, a: Vector3, b: Vector3, ra: float, rb: float, bone: int, parent: int, z: int, segs := 8) -> void:
	_zone(mb, z)
	var s := mb.vcount()
	mb.bone = bone
	var sg := _s(segs)
	mb.add_cylinder(a, b, ra, rb, sg, false)
	mb.add_sphere(a, Vector3(ra, ra, ra), sg, 4 if _lod == 0 else 2)
	mb.add_sphere(b, Vector3(rb, rb, rb), sg, 4 if _lod == 0 else 2)
	if parent >= 0:
		_part_weights(mb, s, bone, parent, a, (b - a).length() * 0.35)

static func _cap(mb: MeshBuilder, c: Vector3, r: Vector3, front_cut: float, back_cut: float, segs := 12, rings := 8) -> void:
	## a sphere cap: covers the top; lower edge at front_cut (front, -Z) to back_cut (back, +Z) polar angles
	segs = _s(segs)
	rings = _s(rings)
	var base := mb.vcount()
	for j in rings + 1:
		for i in segs + 1:
			var th := TAU * float(i) / segs
			var frontness := -sin(th)  # direction z = sin(th); front is -Z
			var lim := lerpf(back_cut, front_cut, frontness * 0.5 + 0.5)
			var phi := lim * float(j) / rings
			var unit := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			mb.add_vert(c + unit * r, unit, Vector2.ZERO)
	for j in rings:
		for i in segs:
			var a := base + j * (segs + 1) + i
			var b := a + segs + 1
			var n := mb.norms[a] + mb.norms[b + 1]
			mb.tri_idx(a, a + 1, b, n)
			mb.tri_idx(a + 1, b + 1, b, n)

static func _build_mesh(f: bool, hair: String, hat: bool, lod := 0) -> ArrayMesh:
	_lod = lod
	var mb := MeshBuilder.new()
	mb.use_bones = true
	var sh := 0.17 if f else 0.19     # shoulder half width
	var hipw := 0.165 if f else 0.15
	# pelvis / hips (pants)
	_zone(mb, Z.HIPS); mb.bone = 1
	mb.add_cylinder(Vector3(0, 0.86, 0), Vector3(0, 1.04, 0), hipw, hipw * 0.95, _s(12), true, 0.72)
	var s := mb.vcount()
	# abdomen (shirt)
	_zone(mb, Z.SHIRT)
	s = mb.vcount(); mb.bone = 2
	mb.add_sphere(Vector3(0, 1.17, 0), Vector3(hipw * 1.02, 0.19, 0.112), _s(12), _s(7))
	_part_weights(mb, s, 2, 1, Vector3(0, 1.0, 0), 0.12)
	# chest
	s = mb.vcount(); mb.bone = 3
	mb.add_sphere(Vector3(0, 1.335, 0), Vector3(sh * 0.98, 0.185, 0.12), _s(14), _s(8))
	if f:
		mb.add_sphere(Vector3(0.065, 1.30, -0.085), Vector3(0.065, 0.06, 0.055), _s(10), _s(6))
		mb.add_sphere(Vector3(-0.065, 1.30, -0.085), Vector3(0.065, 0.06, 0.055), _s(10), _s(6))
	_part_weights(mb, s, 3, 2, Vector3(0, 1.18, 0), 0.12)
	# shoulders
	for sd: float in [1.0, -1.0]:
		var ub := 6 if sd > 0 else 9
		s = mb.vcount(); mb.bone = 3
		_zone(mb, Z.UARM)
		mb.add_sphere(Vector3(sh * sd * 0.95, 1.425, 0), Vector3(0.052, 0.05, 0.055), _s(10), _s(6))
		_part_weights(mb, s, 3, ub, Vector3(sh * sd, 1.43, 0), 0.08)
	# neck & head
	_limb(mb, Vector3(0, 1.47, 0.005), Vector3(0, 1.575, 0.01), 0.058, 0.052, 4, 3, Z.SKIN)
	_zone(mb, Z.SKIN); mb.bone = 5
	mb.add_sphere(Vector3(0, 1.685, 0.005), Vector3(0.088, 0.112, 0.102), _s(14), _s(10))
	mb.add_sphere(Vector3(0, 1.632, -0.03), Vector3(0.07, 0.055, 0.072), _s(10), _s(6))   # jaw
	if lod == 0:
		mb.add_sphere(Vector3(0, 1.668, -0.094), Vector3(0.013, 0.026, 0.014), _s(6), _s(4))        # nose
	if lod == 0:
		mb.add_sphere(Vector3(0.088, 1.68, 0.01), Vector3(0.012, 0.025, 0.018), _s(6), _s(4))   # ears
	if lod == 0:
		mb.add_sphere(Vector3(-0.088, 1.68, 0.01), Vector3(0.012, 0.025, 0.018), _s(6), _s(4))
	_zone(mb, Z.WHITE)
	for sd2: float in ([1.0, -1.0] if lod == 0 else []):
		mb.add_sphere(Vector3(0.033 * sd2, 1.703, -0.086), Vector3(0.014, 0.009, 0.006), _s(6), _s(4))
	_zone(mb, Z.DARK)
	for sd3: float in [1.0, -1.0]:
		mb.add_sphere(Vector3(0.033 * sd3, 1.703, -0.091), Vector3(0.006, 0.006, 0.003), _s(5), _s(3))
	_zone(mb, Z.LIP)
	if lod == 0:
		mb.add_sphere(Vector3(0, 1.618, -0.093), Vector3(0.022, 0.007, 0.006), _s(6), _s(3))
	_zone(mb, Z.HAIR)
	for sd4: float in ([1.0, -1.0] if lod == 0 else []):
		mb.add_box_t(Transform3D(Basis().rotated(Vector3.FORWARD, 0.12 * sd4), Vector3(0.035 * sd4, 1.728, -0.094)), Vector3(0.03, 0.006, 0.006))
	# hair styles
	var hc := Vector3(0, 1.69, 0.008)
	match hair:
		"short": _cap(mb, hc, Vector3(0.096, 0.12, 0.11), 0.75, 1.75)
		"buzz": _cap(mb, hc, Vector3(0.091, 0.116, 0.105), 0.8, 1.6)
		"curly":
			_cap(mb, hc + Vector3(0, 0.01, 0), Vector3(0.106, 0.13, 0.118), 0.8, 1.8)
			for k in 10:
				var a := TAU * k / 10.0
				mb.add_sphere(hc + Vector3(cos(a) * 0.085, 0.06, sin(a) * 0.09 + 0.01), Vector3(0.04, 0.04, 0.04), _s(6), _s(4))
		"long":
			_cap(mb, hc, Vector3(0.1, 0.123, 0.113), 0.75, 1.9)
			mb.add_box_t(Transform3D(Basis(), Vector3(0, 1.55, 0.075)), Vector3(0.18, 0.28, 0.05))
			for sd5: float in [1.0, -1.0]:
				mb.add_box_t(Transform3D(Basis(), Vector3(0.085 * sd5, 1.6, 0.02)), Vector3(0.03, 0.2, 0.1))
		"bun":
			_cap(mb, hc, Vector3(0.097, 0.121, 0.111), 0.75, 1.75)
			mb.add_sphere(Vector3(0, 1.76, 0.09), Vector3(0.05, 0.05, 0.05), _s(8), _s(5))
	if hat:
		_zone(mb, Z.HAT)
		_cap(mb, hc + Vector3(0, 0.015, 0), Vector3(0.105, 0.12, 0.118), 1.2, 1.25)
		mb.add_box_t(Transform3D(Basis(), Vector3(0, 1.735, -0.13)), Vector3(0.17, 0.012, 0.1))
	# arms
	for sd6: float in [1.0, -1.0]:
		var ua := 6 if sd6 > 0 else 9
		var sh_p := Vector3(sh * sd6, 1.43, 0)
		var el := Vector3((sh + 0.02) * sd6, 1.16, 0.01)
		var wr := Vector3((sh + 0.03) * sd6, 0.94, 0)
		_limb(mb, sh_p, el, 0.055 if not f else 0.047, 0.045 if not f else 0.04, ua, 3, Z.UARM)
		_limb(mb, el, wr, 0.044 if not f else 0.038, 0.034 if not f else 0.03, ua + 1, ua, Z.FARM)
		_zone(mb, Z.SKIN)
		s = mb.vcount(); mb.bone = ua + 2
		mb.add_sphere(wr + Vector3(0, -0.075, 0), Vector3(0.028, 0.07, 0.045), _s(8), _s(5))
		mb.add_sphere(wr + Vector3(-0.0 * sd6, -0.05, -0.04), Vector3(0.015, 0.035, 0.015), _s(5), _s(3))
		_part_weights(mb, s, ua + 2, ua + 1, wr, 0.04)
	# legs
	for sd7: float in [1.0, -1.0]:
		var th := 12 if sd7 > 0 else 15
		var hip := Vector3(0.095 * sd7, 0.9, 0)
		var kn := Vector3(0.095 * sd7, 0.5, -0.01)
		var an := Vector3(0.095 * sd7, 0.09, 0.0)
		_limb(mb, hip, kn, 0.088 if not f else 0.085, 0.058, th, 1, Z.THIGH, _s(10))
		_limb(mb, kn, an, 0.056, 0.04, th + 1, th, Z.SHIN, _s(8))
		_zone(mb, Z.SHOE)
		s = mb.vcount(); mb.bone = th + 2
		mb.add_sphere(Vector3(0.095 * sd7, 0.055, -0.05), Vector3(0.05, 0.055, 0.13), _s(8), _s(5))
		mb.add_box(Vector3(0.095 * sd7 - 0.05, 0.0, -0.17), Vector3(0.095 * sd7 + 0.05, 0.025, 0.07))
		_part_weights(mb, s, th + 2, th + 1, an, 0.05)
	return mb.commit()

# ------------------------------------------------------------------ animation library
static func _q(e: Vector3) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))

static func _anim(length: float, loop: bool, frames: int, pose: Callable) -> Animation:
	## pose(t: 0..1) -> Dictionary bone_name -> Vector3 euler degrees (or "hips_pos" -> Vector3)
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for f in frames + 1:
		var t := float(f) / frames
		var p: Dictionary = pose.call(t)
		for k in p.keys():
			if not tracks.has(k):
				var ti: int
				if k == "hips_pos":
					ti = a.add_track(Animation.TYPE_POSITION_3D)
					a.track_set_path(ti, NodePath("Skeleton3D:hips"))
				else:
					ti = a.add_track(Animation.TYPE_ROTATION_3D)
					a.track_set_path(ti, NodePath("Skeleton3D:" + String(k)))
				a.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
				tracks[k] = ti
			var time := t * length
			if loop and f == frames:
				time = length
			if k == "hips_pos":
				a.position_track_insert_key(tracks[k], time, p[k])
			else:
				a.rotation_track_insert_key(tracks[k], time, _q(p[k]))
	return a

static func _gait(t: float, amp_leg: float, knee: float, amp_arm: float, elbow: float, lean: float, bob: float) -> Dictionary:
	var w := TAU * t
	var sw := sin(w)
	return {
		"thigh_r": Vector3(amp_leg * sw, 0, 2), "thigh_l": Vector3(-amp_leg * sw, 0, -2),
		"shin_r": Vector3(-(6.0 + knee * maxf(0.0, cos(w - 0.3))), 0, 0), "shin_l": Vector3(-(6.0 + knee * maxf(0.0, -cos(w - 0.3))), 0, 0),
		"foot_r": Vector3(8.0 * cos(w), 0, 0), "foot_l": Vector3(-8.0 * cos(w), 0, 0),
		"upperarm_r": Vector3(-amp_arm * sw, 0, 6), "upperarm_l": Vector3(amp_arm * sw, 0, -6),
		"forearm_r": Vector3(elbow + elbow * 0.3 * maxf(0.0, -sw), 0, 0), "forearm_l": Vector3(elbow + elbow * 0.3 * maxf(0.0, sw), 0, 0),
		"spine": Vector3(-lean, 4.0 * sw, 0), "chest": Vector3(-lean * 0.4, -7.0 * sw, 0), "head": Vector3(lean * 0.6, 0, 0),
		"hips": Vector3(0, -5.0 * sw, 0), "hips_pos": Vector3(0, 0.95 - bob * absf(cos(w)), 0),
	}

static func _rest(over := {}) -> Dictionary:
	var d := {"thigh_r": Vector3(0, 0, 2), "thigh_l": Vector3(0, 0, -2), "shin_r": Vector3(-3, 0, 0), "shin_l": Vector3(-3, 0, 0),
		"foot_r": Vector3.ZERO, "foot_l": Vector3.ZERO, "upperarm_r": Vector3(2, 0, 4), "upperarm_l": Vector3(2, 0, -4),
		"forearm_r": Vector3(10, 0, 0), "forearm_l": Vector3(10, 0, 0), "spine": Vector3.ZERO, "chest": Vector3.ZERO,
		"head": Vector3.ZERO, "neck": Vector3.ZERO, "hips": Vector3.ZERO, "hips_pos": Vector3(0, 0.95, 0),
		"hand_r": Vector3.ZERO, "hand_l": Vector3.ZERO}
	for k in over.keys():
		d[k] = over[k]
	return d

static func library() -> AnimationLibrary:
	if _library:
		return _library
	var L := AnimationLibrary.new()
	L.add_animation("idle", _anim(4.0, true, 16, func(t: float) -> Dictionary:
		var b := sin(TAU * t)
		return _rest({"chest": Vector3(1.5 * b, 0, 0), "upperarm_r": Vector3(2, 0, 4 + b), "upperarm_l": Vector3(2, 0, -4 - b),
			"head": Vector3(0, 10.0 * sin(TAU * t * 2.0) * smoothstep(0.4, 0.6, t), 0), "hips_pos": Vector3(0, 0.95 - 0.003 * b, 0)})))
	L.add_animation("walk", _anim(1.0, true, 16, func(t: float) -> Dictionary: return _gait(t, 24.0, 38.0, 18.0, 12.0, 2.0, 0.025)))
	L.add_animation("run", _anim(0.72, true, 16, func(t: float) -> Dictionary: return _gait(t, 42.0, 85.0, 40.0, 75.0, 9.0, 0.05)))
	L.add_animation("sprint", _anim(0.56, true, 16, func(t: float) -> Dictionary: return _gait(t, 58.0, 105.0, 55.0, 85.0, 16.0, 0.07)))
	L.add_animation("crouch", _anim(2.0, true, 8, func(t: float) -> Dictionary:
		return _rest({"hips_pos": Vector3(0, 0.62, 0), "thigh_r": Vector3(75, 0, 6), "thigh_l": Vector3(75, 0, -6),
			"shin_r": Vector3(-110, 0, 0), "shin_l": Vector3(-110, 0, 0), "foot_r": Vector3(30, 0, 0), "foot_l": Vector3(30, 0, 0),
			"spine": Vector3(-20, 0, 0), "upperarm_r": Vector3(25, 0, 10), "upperarm_l": Vector3(25, 0, -10), "forearm_r": Vector3(50, 0, 0), "forearm_l": Vector3(50, 0, 0)})))
	L.add_animation("crouch_walk", _anim(1.1, true, 16, func(t: float) -> Dictionary:
		var g := _gait(t, 25.0, 30.0, 10.0, 50.0, 20.0, 0.0)
		g["hips_pos"] = Vector3(0, 0.64, 0)
		g["thigh_r"] = (g["thigh_r"] as Vector3) + Vector3(55, 0, 4)
		g["thigh_l"] = (g["thigh_l"] as Vector3) + Vector3(55, 0, -4)
		g["shin_r"] = (g["shin_r"] as Vector3) + Vector3(-80, 0, 0)
		g["shin_l"] = (g["shin_l"] as Vector3) + Vector3(-80, 0, 0)
		return g))
	L.add_animation("jump", _anim(0.6, false, 6, func(t: float) -> Dictionary:
		return _rest({"thigh_r": Vector3(45 * t, 0, 4), "thigh_l": Vector3(10, 0, -4), "shin_r": Vector3(-70 * t, 0, 0), "shin_l": Vector3(-35, 0, 0),
			"upperarm_r": Vector3(-30, 0, 35), "upperarm_l": Vector3(-30, 0, -35), "forearm_r": Vector3(30, 0, 0), "forearm_l": Vector3(30, 0, 0)})))
	L.add_animation("fall", _anim(1.0, true, 8, func(t: float) -> Dictionary:
		var w := sin(TAU * t) * 10.0
		return _rest({"upperarm_r": Vector3(w, 0, 70), "upperarm_l": Vector3(-w, 0, -70), "thigh_r": Vector3(20 + w, 0, 5), "thigh_l": Vector3(-10 - w, 0, -5),
			"shin_r": Vector3(-30, 0, 0), "shin_l": Vector3(-20, 0, 0)})))
	L.add_animation("swim", _anim(1.3, true, 16, func(t: float) -> Dictionary:
		var a := t * 360.0
		var k := sin(TAU * t * 2.0) * 18.0
		return _rest({"upperarm_r": Vector3(180.0 - a, 0, 12), "upperarm_l": Vector3(fposmod(360.0 - a, 360.0) - 180.0 + 0.0, 0, -12),
			"forearm_r": Vector3(20, 0, 0), "forearm_l": Vector3(20, 0, 0), "thigh_r": Vector3(k, 0, 3), "thigh_l": Vector3(-k, 0, -3),
			"shin_r": Vector3(-15, 0, 0), "shin_l": Vector3(-15, 0, 0), "head": Vector3(-30, 25 * sin(TAU * t), 0)})))
	L.add_animation("swim_idle", _anim(2.0, true, 12, func(t: float) -> Dictionary:
		var w := sin(TAU * t)
		return _rest({"upperarm_r": Vector3(40, 0, 45 + 25 * w), "upperarm_l": Vector3(40, 0, -45 - 25 * w), "forearm_r": Vector3(40, 0, 0), "forearm_l": Vector3(40, 0, 0),
			"thigh_r": Vector3(20 * w, 0, 5), "thigh_l": Vector3(-20 * w, 0, -5), "shin_r": Vector3(-40, 0, 0), "shin_l": Vector3(-40, 0, 0)})))
	var sit := {"hips_pos": Vector3(0, 0.5, 0), "thigh_r": Vector3(88, 0, 4), "thigh_l": Vector3(88, 0, -4), "shin_r": Vector3(-88, 0, 0), "shin_l": Vector3(-88, 0, 0),
		"upperarm_r": Vector3(15, 0, 8), "upperarm_l": Vector3(15, 0, -8), "forearm_r": Vector3(45, 0, 0), "forearm_l": Vector3(45, 0, 0)}
	L.add_animation("sit", _anim(4.0, true, 8, func(t: float) -> Dictionary:
		var d := _rest(sit)
		d["chest"] = Vector3(1.5 * sin(TAU * t), 0, 0)
		d["head"] = Vector3(0, 15 * sin(TAU * t), 0)
		return d))
	# on the beach: on a lounger, on the sand, sitting on the sand
	for lying: Array in [["lie", 0.43], ["sunbathe", 0.13]]:
		var ly: float = lying[1]
		L.add_animation(String(lying[0]), _anim(5.0, true, 6, func(t: float) -> Dictionary:
			return _rest({"hips_pos": Vector3(0, ly, 0), "hips": Vector3(80, 0, 0), "chest": Vector3((-34.0 if ly > 0.3 else -6.0) + 1.5 * sin(TAU * t), 0, 0), "head": Vector3(-18, 8 * sin(TAU * t), 0),
				"thigh_r": Vector3(8, 0, 4), "thigh_l": Vector3(50, 0, -4), "shin_r": Vector3(0, 0, 0), "shin_l": Vector3(-80, 0, 0),
				"upperarm_r": Vector3(165, 0, 30), "upperarm_l": Vector3(5, 0, -14), "forearm_r": Vector3(110, 0, 0), "forearm_l": Vector3(12, 0, 0)})))
	L.add_animation("sit_ground", _anim(4.0, true, 8, func(t: float) -> Dictionary:
		return _rest({"hips_pos": Vector3(0, 0.12, 0), "hips": Vector3(18, 0, 0), "chest": Vector3(-8 + 1.5 * sin(TAU * t), 0, 0), "head": Vector3(-6, 18 * sin(TAU * t), 0),
			"thigh_r": Vector3(98, 0, 8), "thigh_l": Vector3(98, 0, -8), "shin_r": Vector3(-72, 0, 0), "shin_l": Vector3(-72, 0, 0),
			"upperarm_r": Vector3(48, 0, 14), "upperarm_l": Vector3(48, 0, -14), "forearm_r": Vector3(30, 0, 0), "forearm_l": Vector3(30, 0, 0)})))
	L.add_animation("drive", _anim(2.0, true, 4, func(t: float) -> Dictionary:
		var d := _rest(sit)
		d["hips_pos"] = Vector3(0, 0.5, 0)
		d["upperarm_r"] = Vector3(55, 0, 12); d["upperarm_l"] = Vector3(55, 0, -12)
		d["forearm_r"] = Vector3(35, 0, 0); d["forearm_l"] = Vector3(35, 0, 0)
		d["spine"] = Vector3(8, 0, 0)
		return d))
	# in a low car: the legs stretched forward, leaning back a little; in a prototype he nearly lies
	for q in [["drive_low", 13.0], ["drive_lie", 34.0]]:
		var back: float = q[1]
		L.add_animation(q[0], _anim(2.0, true, 4, func(_t: float) -> Dictionary:
			return _rest({"hips_pos": Vector3(0, 0.5, 0), "thigh_r": Vector3(97, 0, 5), "thigh_l": Vector3(97, 0, -5), "shin_r": Vector3(-15, 0, 0), "shin_l": Vector3(-15, 0, 0),
				"spine": Vector3(back, 0, 0), "head": Vector3(-back * 0.8, 0, 0), "upperarm_r": Vector3(68.0 - back, 0, 12), "upperarm_l": Vector3(68.0 - back, 0, -12), "forearm_r": Vector3(25, 0, 0), "forearm_l": Vector3(25, 0, 0)})))
	L.add_animation("ride", _anim(2.0, true, 4, func(t: float) -> Dictionary:
		var d := _rest({"hips_pos": Vector3(0, 0.6, 0), "thigh_r": Vector3(65, 0, 14), "thigh_l": Vector3(65, 0, -14), "shin_r": Vector3(-80, 0, 0), "shin_l": Vector3(-80, 0, 0),
			"spine": Vector3(-25, 0, 0), "upperarm_r": Vector3(70, 0, 15), "upperarm_l": Vector3(70, 0, -15), "forearm_r": Vector3(20, 0, 0), "forearm_l": Vector3(20, 0, 0)})
		return d))
	L.add_animation("phone", _anim(3.0, true, 8, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(25, 0, 32), "forearm_r": Vector3(150, 0, 0), "hand_r": Vector3(0, 0, -20),
			"head": Vector3(0, 0, 8 + 3 * sin(TAU * t)), "chest": Vector3(1.5 * sin(TAU * t), 0, 0)})))
	L.add_animation("talk", _anim(3.0, true, 12, func(t: float) -> Dictionary:
		var w := sin(TAU * t * 2.0)
		return _rest({"upperarm_r": Vector3(25 + 10 * w, 0, 12), "forearm_r": Vector3(60 + 20 * w, 0, 0), "upperarm_l": Vector3(15 - 8 * w, 0, -10),
			"forearm_l": Vector3(40 - 15 * w, 0, 0), "head": Vector3(4 * w, 8 * sin(TAU * t), 0)})))
	L.add_animation("cower", _anim(1.0, true, 6, func(t: float) -> Dictionary:
		var j := sin(TAU * t * 3.0) * 2.0
		return _rest({"hips_pos": Vector3(0, 0.55, 0), "thigh_r": Vector3(95, 0, 10), "thigh_l": Vector3(95, 0, -10), "shin_r": Vector3(-125, 0, 0), "shin_l": Vector3(-125, 0, 0),
			"spine": Vector3(-35 + j, 0, 0), "upperarm_r": Vector3(150, 0, 25), "upperarm_l": Vector3(150, 0, -25), "forearm_r": Vector3(110, 0, 0), "forearm_l": Vector3(110, 0, 0),
			"head": Vector3(-25, 0, 0)})))
	L.add_animation("hands_up", _anim(1.0, true, 4, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(0, 0, 160), "upperarm_l": Vector3(0, 0, -160), "forearm_r": Vector3(10, 0, 0), "forearm_l": Vector3(10, 0, 0)})))
	# squats with a barbell over the head
	L.add_animation("lift", _anim(2.2, true, 12, func(t: float) -> Dictionary:
		var q := 0.5 - 0.5 * cos(TAU * t)
		return _rest({"hips_pos": Vector3(0, 0.95 - 0.3 * q, 0), "thigh_r": Vector3(72 * q, 0, 8), "thigh_l": Vector3(72 * q, 0, -8), "shin_r": Vector3(-105 * q, 0, 0), "shin_l": Vector3(-105 * q, 0, 0),
			"foot_r": Vector3(28 * q, 0, 0), "foot_l": Vector3(28 * q, 0, 0), "spine": Vector3(-14 * q, 0, 0), "upperarm_r": Vector3(8, 0, 120 + 45 * (1.0 - q)), "upperarm_l": Vector3(8, 0, -120 - 45 * (1.0 - q)),
			"forearm_r": Vector3(70 * q, 0, 0), "forearm_l": Vector3(70 * q, 0, 0)})))
	# at a car on the line or at a bench: both hands in front, bending a little
	L.add_animation("work", _anim(1.6, true, 12, func(t: float) -> Dictionary:
		var w := sin(TAU * t)
		var w2 := sin(TAU * t * 2.0)
		return _rest({"spine": Vector3(-16 + 3 * w, 6 * w, 0), "head": Vector3(-14, 0, 0), "upperarm_r": Vector3(58 + 9 * w2, 0, 6), "forearm_r": Vector3(38 - 14 * w2, 0, 0),
			"upperarm_l": Vector3(52 - 7 * w2, 0, -6), "forearm_l": Vector3(46 + 10 * w, 0, 0), "thigh_r": Vector3(6, 0, 5), "thigh_l": Vector3(-4, 0, -5)})))
	# wiping the floor with a mop
	L.add_animation("mop", _anim(1.8, true, 12, func(t: float) -> Dictionary:
		var w := sin(TAU * t)
		return _rest({"spine": Vector3(-14, 14 * w, 0), "upperarm_r": Vector3(40 + 12 * w, 0, 4), "forearm_r": Vector3(45, 0, 0), "upperarm_l": Vector3(30 + 14 * w, 0, -4), "forearm_l": Vector3(55, 0, 0), "head": Vector3(-16, 8 * w, 0)})))
	L.add_animation("punch", _anim(0.45, false, 9, func(t: float) -> Dictionary:
		var e := sin(clampf(t / 0.35, 0.0, 1.0) * PI)
		return _rest({"upperarm_r": Vector3(20 + 65 * e, 0, 10 - 8 * e), "forearm_r": Vector3(100 - 90 * e, 0, 0), "upperarm_l": Vector3(50, 0, -15),
			"forearm_l": Vector3(110, 0, 0), "chest": Vector3(0, -25 * e + 10, 0), "spine": Vector3(-5 * e, 0, 0), "thigh_r": Vector3(-10, 0, 4), "thigh_l": Vector3(15, 0, -4)})))
	L.add_animation("aim", _anim(1.0, true, 4, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(85, 0, 8), "forearm_r": Vector3(5, 0, 0), "upperarm_l": Vector3(80, 0, 28), "forearm_l": Vector3(25, 0, 0),
			"chest": Vector3(0, 12, 0), "head": Vector3(0, -8, 0)})))
	L.add_animation("aim_walk", _anim(0.9, true, 16, func(t: float) -> Dictionary:
		var g := _gait(t, 22.0, 34.0, 0.0, 0.0, 2.0, 0.02)
		g["upperarm_r"] = Vector3(85, 0, 8); g["forearm_r"] = Vector3(5, 0, 0)
		g["upperarm_l"] = Vector3(80, 0, 28); g["forearm_l"] = Vector3(25, 0, 0)
		g["chest"] = Vector3(0, 12, 0); g["spine"] = Vector3(0, 0, 0); g["head"] = Vector3(0, -8, 0)
		return g))
	L.add_animation("dead", _anim(1.0, true, 2, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(-10, 0, 75), "upperarm_l": Vector3(-10, 0, -60), "forearm_r": Vector3(20, 0, 0), "thigh_r": Vector3(-5, 0, 12),
			"thigh_l": Vector3(-5, 0, -5), "head": Vector3(0, 30, 0), "hips_pos": Vector3(0, 0.95, 0)})))
	L.add_animation("dance", _anim(1.0, true, 16, func(t: float) -> Dictionary:
		var w := sin(TAU * t)
		var w2 := sin(TAU * t * 2.0)
		return _rest({"hips_pos": Vector3(0.04 * w, 0.92 + 0.03 * w2, 0), "hips": Vector3(0, 15 * w, 6 * w), "chest": Vector3(0, -10 * w, -6 * w),
			"upperarm_r": Vector3(40 + 40 * w2, 0, 30), "upperarm_l": Vector3(40 - 40 * w2, 0, -30), "forearm_r": Vector3(80, 0, 0), "forearm_l": Vector3(80, 0, 0),
			"thigh_r": Vector3(15 * maxf(w, 0.0), 0, 4), "thigh_l": Vector3(15 * maxf(-w, 0.0), 0, -4), "shin_r": Vector3(-25 * maxf(w, 0.0), 0, 0), "shin_l": Vector3(-25 * maxf(-w, 0.0), 0, 0),
			"head": Vector3(10 * w2, 0, 0)})))
	L.add_animation("wave", _anim(1.0, true, 8, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(0, 0, 150), "forearm_r": Vector3(0, 0, 25 * sin(TAU * t)), "head": Vector3(0, 0, 5)})))
	L.add_animation("hit", _anim(0.4, false, 6, func(t: float) -> Dictionary:
		var e := sin(t * PI)
		return _rest({"spine": Vector3(20 * e, 0, 0), "chest": Vector3(10 * e, 0, 0), "head": Vector3(20 * e, 0, 0), "upperarm_r": Vector3(-20 * e, 0, 30 * e), "upperarm_l": Vector3(-20 * e, 0, -30 * e)})))
	L.add_animation("eat", _anim(3.0, true, 12, func(t: float) -> Dictionary:
		var d := _rest(sit)
		var e := maxf(0.0, sin(TAU * t))
		d["upperarm_r"] = Vector3(30 + 20 * e, 0, 10); d["forearm_r"] = Vector3(80 + 60 * e, 0, 0)
		d["head"] = Vector3(-10 + 10 * e, 0, 0)
		return d))
	L.add_animation("lean", _anim(5.0, true, 6, func(t: float) -> Dictionary:
		return _rest({"upperarm_r": Vector3(-20, 0, 15), "upperarm_l": Vector3(-20, 0, -15), "forearm_r": Vector3(60, 0, 0), "forearm_l": Vector3(60, 0, 0),
			"thigh_r": Vector3(0, 0, 8), "thigh_l": Vector3(15, 0, -2), "shin_l": Vector3(-25, 0, 0), "head": Vector3(0, 20 * sin(TAU * t), 0)})))
	_library = L
	return L
