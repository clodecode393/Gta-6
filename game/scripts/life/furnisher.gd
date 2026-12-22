class_name Furnisher
extends Node3D
## Furnishing a home: the catalogue (bought from the money), placing a piece freely in the room with a preview,
## turning it, moving or selling what already stands there. What is placed is saved with the home.

var world: GameWorld
var pid := ""
var placing := ""             # catalogue id of the piece in hand
var moving := -1              # index of the piece being moved (-1: a new one)
var ghost: Node3D
var ang := 0.0
var _ok := false
var _nodes: Array[Node3D] = []
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D
var _was := {}

func setup(w: GameWorld) -> void:
	world = w
	for k in 2:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.3, 1.0, 0.45, 0.35) if k == 0 else Color(1.0, 0.25, 0.2, 0.4)
		if k == 0:
			_mat_ok = m
		else:
			_mat_bad = m

## puts the furniture of a home into its room (called when it is entered)
func fill(it: Dictionary, home: String) -> void:
	pid = home
	clear()
	var root: Node3D = it["root"]
	for i in Estate.placed(home).size():
		_add(root, it["origin"], Estate.placed(home)[i], i)

func clear() -> void:
	stop()
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()

func _add(root: Node3D, o: Vector3, rec: Dictionary, idx: int) -> void:
	var id := String(rec["f"])
	if not Estate.FURNITURE.has(id):
		return
	var n := LifeInteriors.furniture_node(id)
	root.add_child(n)
	n.position = o + Vector3(float(rec["x"]), 0, float(rec["z"]))
	n.rotation.y = float(rec["a"])
	n.set_meta("idx", idx)
	_nodes.append(n)
	var s: Vector3 = Estate.FURNITURE[id][2]
	if s.z > 0.1:
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(s.x, s.z, s.y)
		cs.shape = bs
		cs.position.y = s.z * 0.5
		b.add_child(cs)
		n.add_child(b)

func _room() -> Dictionary:
	var it: Variant = world.interactions.inside
	return it if it != null and (it as Dictionary).has("origin") else {}

func _refill() -> void:
	var it := _room()
	if not it.is_empty():
		fill(it, pid)

# ------------------------------------------------------------------ menus
func open_menu(home: String) -> void:
	pid = home
	stop()
	var items := []
	items.append({"text": "Уют: %d — %s" % [Estate.comfort(pid), Estate.comfort_text(Estate.comfort(pid))], "disabled": true, "act": func() -> void: pass})
	if not Estate.placed(pid).is_empty():
		items.append({"text": "Переставить или продать мебель (%d)  ▸" % Estate.placed(pid).size(), "act": _mine_menu})
	for id in Estate.F_ORDER:
		var f: Array = Estate.FURNITURE[id]
		var fid: String = id
		items.append({"text": "%s  (уют +%d)" % [f[0], int(f[3])], "price": Prices.at(int(f[1]), {}), "color": f[5], "act": func() -> void:
			if Game.can_afford(Prices.at(int(f[1]), {})):
				world.hud.close_menu()
				_start(fid, -1)
			else:
				Game.notify.emit("Не хватает денег на «%s»." % f[0], 2.5)})
	world.hud.open_menu("Обустройство дома", items)

func _mine_menu() -> void:
	var items := []
	var list := Estate.placed(pid)
	for i in list.size():
		var idx := i
		var f: Array = Estate.FURNITURE.get(String(list[i]["f"]), [])
		if f.is_empty():
			continue
		items.append({"text": "Переставить: " + String(f[0]), "act": func() -> void:
			world.hud.close_menu()
			_start(String(list[idx]["f"]), idx)})
		items.append({"text": "      продать за $%d" % (int(f[1]) / 2), "act": func() -> void:
			Estate.placed(pid).remove_at(idx)
			Bank.credit(int(f[1]) / 2, "Продана мебель: " + String(f[0]), false)
			_refill()
			_mine_menu()})
	items.append({"text": "◂ Назад", "act": func() -> void: open_menu(pid)})
	world.hud.open_menu("Моя мебель", items)

# ------------------------------------------------------------------ placing
func _start(id: String, idx: int) -> void:
	placing = id
	moving = idx
	ang = 0.0
	if idx >= 0:
		_was = (Estate.placed(pid)[idx] as Dictionary).duplicate()
		ang = float(_was["a"])
		for n in _nodes:
			if is_instance_valid(n) and int(n.get_meta("idx")) == idx:
				n.visible = false
				for b in n.find_children("*", "StaticBody3D", true, false):
					(b as StaticBody3D).collision_layer = 0
	ghost = LifeInteriors.furniture_node(id)
	add_child(ghost)
	world.hud.notify("Мышь — место, Q/R — повернуть, E — поставить, Esc — отмена", 6.0)

func stop() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	placing = ""
	moving = -1

func busy() -> bool:
	return placing != ""

func _process(_delta: float) -> void:
	if placing == "":
		return
	var it := _room()
	if it.is_empty() or world.player.dead:
		stop()
		return
	var pl := world.player
	var o: Vector3 = it["origin"]
	var sz: Vector3 = it["size"]
	var f := -pl.cam_pivot.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var s: Vector3 = Estate.FURNITURE[placing][2]
	var p := pl.global_position + f * (1.4 + maxf(s.x, s.y) * 0.5)
	var hx := (absf(cos(ang)) * s.x + absf(sin(ang)) * s.y) * 0.5
	var hz := (absf(sin(ang)) * s.x + absf(cos(ang)) * s.y) * 0.5
	p.x = clampf(p.x, o.x - sz.x / 2 + hx + 0.05, o.x + sz.x / 2 - hx - 0.05)
	p.z = clampf(p.z, o.z - sz.z / 2 + hz + 0.05, o.z + sz.z / 2 - hz - 0.05)
	p.y = o.y
	ghost.global_position = p
	ghost.rotation.y = ang
	_ok = _free(it, p, hx, hz, s)
	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _mat_ok if _ok else _mat_bad
	world.hud.set_prompt("Поставить: %s%s" % [Estate.FURNITURE[placing][0], "" if _ok else "  (здесь нет места)"])

## nothing else stands there, no door or bed point is blocked, the player is not inside
func _free(it: Dictionary, p: Vector3, hx: float, hz: float, s: Vector3) -> bool:
	if s.z <= 0.1:
		return true          # a rug lies anywhere
	for pt in it["points"]:
		var q: Vector3 = pt["pos"]
		if absf(q.x - p.x) < hx + 0.45 and absf(q.z - p.z) < hz + 0.45:
			return false
	var pp := world.player.global_position
	if absf(pp.x - p.x) < hx + 0.3 and absf(pp.z - p.z) < hz + 0.3:
		return false
	var q3 := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(hx * 2.0, maxf(s.z - 0.1, 0.1), hz * 2.0)
	q3.shape = bs
	q3.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.06 + bs.size.y * 0.5, 0))
	q3.collision_mask = Layers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(q3, 1).is_empty()

func _unhandled_input(event: InputEvent) -> void:
	if placing == "" or world.hud.menu_open():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		place()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		stop()
		_refill()
	elif event is InputEventKey and event.is_pressed() and (event as InputEventKey).physical_keycode in [KEY_Q, KEY_R]:
		get_viewport().set_input_as_handled()
		ang = wrapf(ang + (PI / 12.0 if (event as InputEventKey).physical_keycode == KEY_Q else -PI / 12.0), -PI, PI)

func place() -> bool:
	if placing == "" or not _ok:
		Audio.play("ui_error", -8.0)
		return false
	var it := _room()
	var o: Vector3 = it["origin"]
	var rec := {"f": placing, "x": snappedf(ghost.global_position.x - o.x, 0.01), "z": snappedf(ghost.global_position.z - o.z, 0.01), "a": snappedf(ang, 0.001)}
	if moving >= 0:
		Estate.placed(pid)[moving] = rec
	else:
		var f: Array = Estate.FURNITURE[placing]
		if not Game.spend(Prices.at(int(f[1]), {}), "Мебель: " + String(f[0])):
			return false
		Estate.placed(pid).append(rec)
		Progress.count("furniture")
		Progress.add_xp(5 + int(f[3]) * 2, "estate")
		Game.notify.emit("%s: уют %d — %s" % [f[0], Estate.comfort(pid), Estate.comfort_text(Estate.comfort(pid))], 3.0)
	stop()
	_refill()
	return true
