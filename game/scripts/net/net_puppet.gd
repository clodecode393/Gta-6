class_name NetPuppet
extends StaticBody3D
## Another player in our world: a figure that glides between the positions the server passes on (a little in the past,
## so that a late packet does not show), with their clothes, gait, gun and name. Bullets that hit it are reported.

const DELAY := 0.13

var uid := ""
var pname := ""
var info := {}
var net: NetWorld
var body: Humanoid
var tag: Label3D
var gun: MeshInstance3D
var gun_id := -1
var buf: Array = []            # [[t, state], …] the oldest first
var st := {}                   # the state shown now
var car := ""                  # shared vehicle he is in
var seat := -1                 # -1 on foot, 0 at the wheel, 1… a passenger
var lost := false
var said := 0.0                # shows a chat line over the head this long
var _shape: CollisionShape3D

func setup(n: NetWorld, d: Dictionary) -> void:
	net = n
	uid = String(d["id"])
	collision_layer = Layers.PED
	collision_mask = 0
	add_to_group("net_players")
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	body = Humanoid.new()
	add_child(body)
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand_r"
	body.skeleton.add_child(hand)
	gun = MeshInstance3D.new()
	gun.position = Vector3(0, -0.08, -0.02)
	gun.rotation = Vector3(-PI * 0.5, 0, 0)
	hand.add_child(gun)
	tag = Label3D.new()
	tag.font = UIStyle.body_font
	tag.font_size = 40
	tag.outline_size = 14
	tag.pixel_size = 0.0065
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position.y = 2.15
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.visibility_range_end = 90.0
	add_child(tag)
	know(d)
	visible = false

func know(d: Dictionary) -> void:
	info.merge(d, true)
	pname = String(info.get("name", ""))
	lost = bool(info.get("lost", false))
	set_look(info.get("look", {}))
	_tag()

func _tag() -> void:
	tag.text = pname + (" …" if lost else "")
	tag.modulate = Color(0.6, 0.6, 0.65) if lost else (Color(0.55, 1.0, 0.65) if bool(info.get("friend", false)) else Color(0.75, 0.93, 1.0))

func set_lost(on: bool) -> void:
	lost = on
	_tag()

func say(txt: String) -> void:
	tag.text = pname + "\n" + txt.substr(0, 60)
	said = 6.0

static func look_of(pl: Player) -> Dictionary:
	var out := {}
	for k: String in pl.body.look:
		var v: Variant = pl.body.look[k]
		out[k] = (v as Color).to_html(false) if v is Color else v
	return out

func set_look(l: Dictionary) -> void:
	var out := {}
	for k: String in l:
		out[k] = Color.from_string(String(l[k]), Color.GRAY) if k in ["skin", "hair_color", "shirt", "pants", "shoes", "hat_color"] else l[k]
	if not String(out.get("hair", "short")) in Humanoid.HAIRS:
		out["hair"] = "short"
	out["height"] = clampf(float(out.get("height", 1.0)), 0.85, 1.15)
	out["hat"] = bool(out.get("hat", false))
	body.set_look(out)

func feed(t: int, s: Dictionary) -> void:
	if not buf.is_empty():
		var last: Array = buf[-1]
		if t <= int(last[0]):
			return
		if t - int(last[0]) > 200:       # (nothing was sent while they stood still: they start from there now)
			buf.append([t - 66, last[1]])
	buf.append([t, s])
	while buf.size() > 24:
		buf.pop_front()

## the state at the moment `t` (server milliseconds)
func at(t: int) -> Dictionary:
	if buf.is_empty():
		return {}
	while buf.size() > 2 and int(buf[1][0]) <= t:
		buf.pop_front()
	var a: Array = buf[0]
	if buf.size() < 2 or t <= int(a[0]):
		return _ahead(a, t)
	var b: Array = buf[1]
	if t >= int(b[0]):
		return _ahead(b, t)
	var x: Dictionary = a[1]
	var y: Dictionary = b[1]
	var k := float(t - int(a[0])) / maxf(1.0, float(int(b[0]) - int(a[0])))
	if int(y["flags"]) & NetProto.F_JUMPED or (x["pos"] as Vector3).distance_to(y["pos"]) > 60.0:
		return y if k > 0.5 else x
	var out := (y if k > 0.5 else x).duplicate()
	out["yaw"] = lerp_angle(float(x["yaw"]), float(y["yaw"]), k)
	if x.has("vel") and y.has("vel"):
		# along a curve that keeps both speeds: a car does not jerk from packet to packet
		var dt := float(int(b[0]) - int(a[0])) * 0.001
		out["pos"] = (x["pos"] as Vector3).cubic_interpolate(y["pos"], (x["pos"] as Vector3) - (x["vel"] as Vector3) * dt, (y["pos"] as Vector3) + (y["vel"] as Vector3) * dt, k)
		out["q"] = (x["q"] as Quaternion).slerp(y["q"], k)
		out["vel"] = (x["vel"] as Vector3).lerp(y["vel"], k)
	else:
		out["pos"] = (x["pos"] as Vector3).lerp(y["pos"], k)
	return out

## a packet is late: carry on the same way for a moment
func _ahead(a: Array, t: int) -> Dictionary:
	var s: Dictionary = a[1]
	var dt := clampf((t - int(a[0])) * 0.001, 0.0, 0.3)
	if not s.has("vel") or dt <= 0.0:
		return s
	var out := s.duplicate()
	out["pos"] = (s["pos"] as Vector3) + (s["vel"] as Vector3) * dt
	return out

func show_at(t: int, delta: float) -> void:
	if said > 0.0:
		said -= delta
		if said <= 0.0:
			_tag()
	st = at(t)
	if st.is_empty():
		return
	var fl := int(st["flags"])
	seat = 0 if fl & NetProto.F_DRIVE else (int(net.seat_of(uid, str(st["vid"]))) if fl & NetProto.F_SIT else -1)
	car = str(st["vid"]) if seat >= 0 else ""
	var hid := bool(fl & NetProto.F_HIDDEN)
	var v := net.car_node(car) if car != "" else null
	_shape.disabled = seat >= 0 or hid or bool(fl & NetProto.F_DEAD)
	visible = not hid and (seat < 0 or v != null)
	if not visible:
		global_position = st["pos"]
		return
	if v != null:
		global_transform = Transform3D(v.global_basis.orthonormalized(), v.global_transform * net.seat_pos(v, seat))
		body.rotation = Vector3.ZERO
		body.position = Vector3(0, NetWorld.seat_down(v, body), 0)
		body.play("ride" if v.kind == "bike" else (("drive_low" if body.position.y < -0.2 else "drive") if seat == 0 and v.kind != "boat" else "sit"), 0.2)
		gun.visible = false
		tag.position.y = 1.5 + maxf(0.0, (v.data["size"] as Vector3).y - 1.4)
		return
	tag.position.y = 2.15
	global_position = st["pos"]
	global_rotation = Vector3(0, float(st["yaw"]), 0)
	var an: String = NetProto.ANIMS[int(st["anim"])]
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO
	if fl & NetProto.F_DEAD:
		body.rotation.x = -PI * 0.5
		body.position.y = 0.25
	elif an == "swim":
		body.rotation.x = -1.2
		body.position.y = 0.9
	var sp := float(st["aspd"])
	body.play(an, 0.15, sp if absf(sp) > 0.05 else 1.0)
	var g := int(st["gun"])
	if g != gun_id:
		gun_id = g
		var id: String = NetProto.GUNS[g]
		gun.mesh = Weapons.mesh(id) if id != "fists" else null
	gun.visible = g > 0
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		body.set_lod(1 if cam.global_position.distance_squared_to(global_position) > 900.0 else 0)

## our bullet or fist met this player
func net_hit(dmg: float, w: String) -> void:
	net.hit_player(uid, dmg, w)
