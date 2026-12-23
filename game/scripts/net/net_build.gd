class_name NetBuild
extends Node3D
## What the group has put up in the shared world. The server keeps the list; here it gets its shape: a body to stand on,
## a jump to drive over, a café with a sign and a counter. Also the choosing of a place for something new.

const SEE := 260.0

var net: NetWorld
var nodes := {}               # id → Node3D
var placing := ""             # what is being placed now
var _ghost: Node3D
var _turn := 0.0
var _t := 0.0
static var _mat: Material

func setup(n: NetWorld) -> void:
	net = n

func show_all() -> void:
	for id: String in nodes.keys():
		hide_one(id)
	_near()

func show_one(id: String) -> void:
	hide_one(id)
	_near()

func hide_one(id: String) -> void:
	if nodes.has(id):
		(nodes[id] as Node).queue_free()
		nodes.erase(id)
	net.world.life.remove_point("net_" + id)

func _process(delta: float) -> void:
	_t += delta
	if _t > 0.5:
		_t = 0.0
		_near()
	if placing != "":
		_place()

func _near() -> void:
	var here := net.world.player.global_position
	for id: String in net.objs:
		var o: Dictionary = net.objs[id]
		var p := Vector3(o["p"][0], o["p"][1], o["p"][2])
		var d := p.distance_to(here)
		if not nodes.has(id) and d < SEE:
			var n := make(String(o["k"]), int(o["l"]), true)
			add_child(n)
			n.global_transform = Transform3D(Basis(Vector3.UP, float(o["r"])), p)
			nodes[id] = n
			if is_biz(String(o["k"])):
				var front := n.global_transform * Vector3(0, 0.3, -float((NetProto.BUILD[o["k"]] as Array)[2]) - 0.9)
				net.world.life.add_point("net_" + id, front, 2.2, "%s: %s" % [tr(String((NetProto.BUILD[o["k"]] as Array)[0])), tr("управление")], _biz.bind(id))
		elif nodes.has(id) and d > SEE + 40.0:
			hide_one(id)

static func is_biz(k: String) -> bool:
	return (NetProto.BUILD[k] as Array).size() > 3

func _biz(id: String) -> void:
	if not net.objs.has(id):
		return
	var o: Dictionary = net.objs[id]
	var k := String(o["k"])
	var l := int(o["l"])
	var items := [{"text": tr("Уровень %d из %d • доход $%s в минуту") % [l, NetProto.BIZ_LEVELS, Life.fmt(NetProto.income(k, l))], "disabled": true, "act": func() -> void: pass},
		{"text": tr("В кассе группы: $%s") % Life.fmt(net.fund), "disabled": true, "act": func() -> void: pass}]
	if l < NetProto.BIZ_LEVELS:
		items.append({"text": tr("Улучшить за $%s из кассы") % Life.fmt(NetProto.upgrade_price(k, l)), "act": func() -> void:
			net.world.hud.close_menu()
			_tell(await Net.ask("w_upgrade", {"id": id}), "Улучшено")})
	items.append({"text": "Снести: половина цены вернётся в кассу", "act": func() -> void:
		net.world.hud.close_menu()
		_tell(await Net.ask("w_remove", {"id": id}), "Убрано")})
	net.world.hud.open_menu(tr(String((NetProto.BUILD[k] as Array)[0])), items)

func _tell(r: Dictionary, ok: String) -> void:
	Game.notify.emit(tr(NetProto.text(String(r["err"])) if r.has("err") else ok), 2.5)

# ------------------------------------------------------------------ choosing a place
func start(k: String) -> void:
	stop()
	placing = k
	_ghost = make(k, 1, false)
	add_child(_ghost)

func stop() -> void:
	placing = ""
	if is_instance_valid(_ghost):
		_ghost.queue_free()

func _place() -> void:
	var pl := net.world.player
	if pl.vehicle != null or pl.dead or net.world.interactions.inside != null or pl.train_car != null:
		stop()
		return
	if Input.is_action_pressed("roll_left") and pl.input_enabled:
		_turn += get_process_delta_time() * 1.6
	var far := 2.5 + float((NetProto.BUILD[placing] as Array)[2])
	var dir := Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, -1)
	var p := pl.global_position + dir * far
	var g := GameWorld.ground_at(p + Vector3(0, 2.5, 0))
	p.y = g if not is_nan(g) else net.world.gen.height_at(p.x, p.z)
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, pl.yaw + _turn), p)
	net.world.hud.set_prompt(tr("Поставить • [%s] Повернуть • [%s] Закончить") % [Settings.binding_text("roll_left"), Settings.binding_text("cancel_job")], "interact")

func _unhandled_input(e: InputEvent) -> void:
	if placing == "" or not net.world.player.input_enabled:
		return
	if e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		put_here()
	elif e.is_action_pressed("cancel_job"):
		get_viewport().set_input_as_handled()
		stop()

func put_here() -> Dictionary:
	var p := _ghost.global_position
	var a: Array = NetProto.BUILD[placing]
	if a.size() > 3:          # (a house needs even ground: on a slope one side would hang in the air)
		for i in 8:
			var q := p + Vector3(cos(i * PI / 4.0), 0, sin(i * PI / 4.0)) * float(a[2])
			var g := GameWorld.ground_at(q + Vector3(0, 4, 0))
			if absf((g if not is_nan(g) else net.world.gen.height_at(q.x, q.z)) - p.y) > 1.0:
				_tell({}, "Здесь слишком неровно")
				return {"err": "slope"}
	var r := await Net.ask("w_place", {"k": placing, "x": p.x, "y": p.y, "z": p.z, "r": _ghost.global_rotation.y})
	if r.has("err"):
		_tell(r, "")
	return r

func nearest(radius := 6.0) -> String:
	var best := ""
	var bd := radius
	for id: String in nodes:
		var d := (nodes[id] as Node3D).global_position.distance_to(net.world.player.global_position) - float((NetProto.BUILD[net.objs[id]["k"]] as Array)[2])
		if d < bd:
			bd = d
			best = id
	return best

# ------------------------------------------------------------------ shapes
static func make(k: String, level: int, solid: bool) -> Node3D:
	var mb := MeshBuilder.new()
	var boxes: Array = []       # [transform, size] of the collision
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	var box := func(c: Vector3, s: Vector3, col: Color, hard := true) -> void:
		mb.col = col
		mb.add_box(c - s * 0.5, c + s * 0.5)
		if hard:
			boxes.append([Transform3D(Basis(), c), s])
	var lights: Array = []
	var sign := ""
	match k:
		"cone":
			mb.col = Color(1.0, 0.4, 0.05)
			mb.add_cylinder(Vector3(0, 0.04, 0), Vector3(0, 0.6, 0), 0.17, 0.03, 10)
			box.call(Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.42), Color(0.12, 0.12, 0.12), false)
			mb.col = Color(0.95, 0.95, 0.95)
			mb.add_cylinder(Vector3(0, 0.26, 0), Vector3(0, 0.38, 0), 0.125, 0.09, 10)
		"barrier":
			box.call(Vector3(0, 0.45, 0), Vector3(2.4, 0.5, 0.18), Color(0.9, 0.9, 0.9))
			for i in 4:
				mb.col = Color(0.85, 0.12, 0.1)
				mb.add_box(Vector3(-1.1 + i * 0.6, 0.21, -0.1), Vector3(-0.82 + i * 0.6, 0.69, 0.1))
			for x: float in [-1.0, 1.0]:
				box.call(Vector3(x, 0.1, 0), Vector3(0.12, 0.2, 0.7), Color(0.25, 0.25, 0.28))
		"ramp", "bigramp":
			var big := k == "bigramp"
			var len := 12.0 if big else 6.0
			var hgt := 3.6 if big else 1.4
			var wid := 6.0 if big else 4.0
			var ang := atan2(hgt, len)
			var t := Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, hgt * 0.5 - 0.1, 0))
			mb.col = Color(0.95, 0.65, 0.1)
			mb.add_box_t(t, Vector3(wid, 0.2, sqrt(len * len + hgt * hgt)))
			boxes.append([t, Vector3(wid, 0.2, sqrt(len * len + hgt * hgt))])
			for i in 3:
				var z := -len * 0.5 + 0.3 + i * len * 0.3
				var y := hgt * (1.0 - (i * 0.3 + 0.3 / len)) - 0.15
				for x2: float in [-wid * 0.45, wid * 0.45]:
					mb.col = Color(0.3, 0.3, 0.33)
					mb.add_box(Vector3(x2 - 0.1, 0, z - 0.1), Vector3(x2 + 0.1, maxf(y, 0.05), z + 0.1))
		"lamp":
			mb.col = Color(0.2, 0.22, 0.26)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 4.2, 0), 0.08, 0.05, 8)
			boxes.append([Transform3D(Basis(), Vector3(0, 2.1, 0)), Vector3(0.2, 4.2, 0.2)])
			box.call(Vector3(0, 4.3, 0), Vector3(0.5, 0.14, 0.5), Color(1.0, 0.95, 0.75), false)
			lights.append([Vector3(0, 4.1, 0), Color(1.0, 0.9, 0.7), 14.0])
		"bench":
			box.call(Vector3(0, 0.45, 0), Vector3(1.9, 0.08, 0.5), Color(0.5, 0.32, 0.17))
			box.call(Vector3(0, 0.8, 0.24), Vector3(1.9, 0.45, 0.06), Color(0.5, 0.32, 0.17))
			for x3: float in [-0.8, 0.8]:
				box.call(Vector3(x3, 0.21, 0), Vector3(0.08, 0.42, 0.45), Color(0.15, 0.15, 0.17), false)
		"tent":
			for c: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
				box.call(Vector3(c.x, 1.2, c.y), Vector3(0.1, 2.4, 0.1), Color(0.85, 0.85, 0.88))
			mb.col = Color(0.9, 0.2, 0.3)
			mb.add_cylinder(Vector3(0, 2.4, 0), Vector3(0, 3.6, 0), 3.1, 0.05, 4)
			box.call(Vector3(0, 0.75, 0), Vector3(1.8, 0.08, 0.9), Color(0.6, 0.42, 0.25))
		"flag":
			mb.col = Color(0.8, 0.8, 0.84)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 7, 0), 0.07, 0.04, 8)
			boxes.append([Transform3D(Basis(), Vector3(0, 3.5, 0)), Vector3(0.16, 7, 0.16)])
			var av: Dictionary = Net.group.get("avatar", {})
			box.call(Vector3(0.95, 6.2, 0), Vector3(1.8, 1.2, 0.04), Color.from_string(String(av.get("a", "")), UIStyle.ACCENT), false)
			box.call(Vector3(0.95, 5.75, 0), Vector3(1.8, 0.3, 0.05), Color.from_string(String(av.get("b", "")), UIStyle.ACCENT2), false)
		"fire":
			for i2 in 5:
				var a := TAU * i2 / 5.0
				mb.col = Color(0.35, 0.2, 0.1)
				mb.add_cylinder(Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), Vector3(0, 0.45, 0), 0.07, 0.05, 6)
			mb.col = Color(1.0, 0.55, 0.1)
			mb.add_cylinder(Vector3(0, 0.1, 0), Vector3(0, 0.85, 0), 0.22, 0.02, 7)
			lights.append([Vector3(0, 0.9, 0), Color(1.0, 0.55, 0.2), 9.0])
		"crate": box.call(Vector3(0, 0.5, 0), Vector3(1, 1, 1), Color(0.6, 0.43, 0.25))
		"wall": box.call(Vector3(0, 1.25, 0), Vector3(4, 2.5, 0.25), Color(0.62, 0.6, 0.57))
		"platform": box.call(Vector3(0, 0.25, 0), Vector3(8, 0.5, 8), Color(0.5, 0.52, 0.55))
		_:
			var h := float((NetProto.BUILD[k] as Array)[2])
			var col: Color = {"cafe": Color(0.85, 0.5, 0.25), "garage": Color(0.3, 0.45, 0.65), "club": Color(0.45, 0.2, 0.6)}.get(k, Color.GRAY)
			var w := h * 2.0
			var tall := 3.2 + 0.7 * (level - 1)
			box.call(Vector3(0, 0.08, 0), Vector3(w + 0.8, 0.16, w + 0.8), Color(0.4, 0.4, 0.42))
			box.call(Vector3(0, tall * 0.5, h - 0.1), Vector3(w, tall, 0.2), col)
			for sx: float in [-1.0, 1.0]:
				box.call(Vector3(sx * (h - 0.1), tall * 0.5, 0.3), Vector3(0.2, tall, w - 0.6), col)
			box.call(Vector3(0, tall, 0), Vector3(w + 0.5, 0.2, w + 0.5), col.darkened(0.45))
			box.call(Vector3(0, 0.6, -h * 0.35), Vector3(w * 0.7, 1.0, 0.5), Color(0.25, 0.2, 0.18))
			box.call(Vector3(0, tall + 0.55, -h), Vector3(w * 0.8, 0.9, 0.15), Color(0.08, 0.08, 0.12), false)
			for i3 in level:       # (every level shows: another lit strip and another storey of light)
				box.call(Vector3(-w * 0.35 + i3 * w * 0.17, tall + 1.15, -h), Vector3(w * 0.12, 0.12, 0.12), Color(1.0, 0.8, 0.3), false)
			sign = String((NetProto.BUILD[k] as Array)[0])
			lights.append([Vector3(0, tall - 0.5, 0), Color(1.0, 0.92, 0.8), w * 1.6])
			var man := Humanoid.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = k.hash()
			man.set_look(Humanoid.random_look(rng))
			man.position = Vector3(0, 0.16, h * 0.1)
			root.add_child(man)
			man.play("idle", 0.0)
			lights.append([])
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	mi.visibility_range_end = 280.0
	root.add_child(mi)
	if not solid:
		mi.transparency = 0.45
	if sign != "":
		for z2: float in [-1.0]:
			var l := Label3D.new()
			l.text = sign
			l.font = UIStyle.title_font
			l.font_size = 64
			l.pixel_size = 0.0085
			l.outline_size = 0
			var hh := float((NetProto.BUILD[k] as Array)[2])
			l.position = Vector3(0, 3.2 + 0.7 * (level - 1) + 0.55, -hh + z2 * 0.09)
			l.rotation.y = PI
			l.width = hh * 1.6 / 0.0085
			root.add_child(l)
	for q: Array in lights:
		if not q.is_empty() and Settings.g("lighting_quality") > 0:
			var o := OmniLight3D.new()
			o.position = q[0]
			o.light_color = q[1]
			o.omni_range = q[2]
			o.light_energy = 1.4
			o.distance_fade_enabled = true
			o.distance_fade_begin = 50.0
			root.add_child(o)
	if solid:
		(root as StaticBody3D).collision_layer = Layers.WORLD
		for b: Array in boxes:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = b[1]
			cs.shape = sh
			cs.transform = b[0]
			root.add_child(cs)
	return root
