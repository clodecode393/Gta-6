class_name CraneJob
extends Node
## Work in the cab of a harbour crane: containers from the ship (or from the yard) onto the lorry. Move, lower, grip with
## the spreader, set down. Paid by the piece, with something on top for quick hands.

const COL := Color(1.0, 0.86, 0.45)
const PIECES := 5
const PAY := 900
const NORM := 62.0               # seconds a container for the bonus

var world: GameWorld
var pl: Player
var crane: PortCrane
var firm := ""
var src: Array = []              # {n: node, x, z, top}
var done := 0
var earned := 0
var t := 0.0
var cam := 0
var back := Vector3.ZERO
var _v := Vector3.ZERO
var _hud := 0.0
var _over := false
var _at_sea := false

static func start(c: PortCrane, id: String, from: Vector3) -> CraneJob:
	var w := GameWorld.instance
	if w.interactions.busy() or c.driver != null or w.player.ride != null or w.player.vehicle != null:
		return null
	if Game.wanted > 0 or w.missions.active != null:
		w.hud.notify("Сейчас нельзя.")
		return null
	var j := CraneJob.new()
	j.world = w
	j.pl = w.player
	j.crane = c
	j.firm = id
	j.back = from
	w.add_child(j)
	j._begin()
	return j

func _begin() -> void:
	crane.driver = self
	crane.held = false
	crane.gx = 0.0
	crane.cargo.visible = false
	_pieces()
	pl.board_train(crane.trolley, Vector3(4.5, 31.2, 2.4))
	pl.ride = self
	pl.yaw = 0.0
	pl.pitch = 0.0
	pl.weapon_node.visible = false
	Audio.play("car_door", -6.0)
	world.hud.notify("Кран: W/S — тележка, A/D — вдоль причала, [%s] — вверх, [%s] — вниз, [%s] — захват, [%s] — вид" % [Settings.binding_text("jump"), Settings.binding_text("crouch"), Settings.binding_text("interact"), Settings.binding_text("camera_toggle")], 8.0, COL)
	_hud = 8.0                 # (the line of the task would lie over the hint)

## what is to be moved: on the deck of the ship if there is one, else in the yard
func _pieces() -> void:
	var s := PortCrane.ship()
	_at_sea = s != null
	var spots := []
	if s != null:
		var inv := (crane.lorry.get_parent() as Node3D).global_transform * Transform3D(Basis(), crane.home)
		inv = inv.affine_inverse() * s.global_transform
		for z: float in Ship.bays(float(Sea.TYPES[s.type]["l"])):
			for i in [2, 4, 6]:
				var q := inv * Vector3(-10.4 + int(i) * 2.6, 10.4 + 5 * 2.6 + 1.3, z)
				if absf(q.x) < 14.0 and q.z > PortCrane.REACH.x:
					spots.append(q)
	if spots.size() < PIECES:
		_at_sea = false
		spots.clear()
		for k in 9:
			spots.append(Vector3([-12.6, 0.0, 12.6][k % 3], 5.16 + 1.29, [2.0, 4.8, 7.6][k / 3]))
	var r := RandomNumberGenerator.new()
	r.randomize()
	for n in PIECES:
		var p: Vector3 = spots.pop_at(r.randi() % spots.size())
		var c := PortCrane.container(n)
		crane.lorry.get_parent().add_child(c)
		c.position = crane.home + p
		var g := MeshBuilder.new()
		g.col = COL
		g.add_box(Vector3(-0.35, 1.5, -0.35), Vector3(0.35, 6.0, 0.35), true)
		var mk := MeshInstance3D.new()
		mk.mesh = g.commit(null, BuildKit.mat("glow"))
		c.add_child(mk)
		src.append({"n": c, "x": p.x, "z": p.z, "top": p.y + 1.29, "c": n})

func next_camera() -> void:
	cam = (cam + 1) % 2

func camera(_d: float) -> void:
	if _over:
		return
	var g := crane.trolley.global_transform
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = 0.0
	var eye := g * (Vector3(0.0, 30.0, 7.5) if cam == 0 else Vector3(13.0, maxf(crane.h * 0.6, 12.0) + 9.0, 19.0))
	var look := g * Vector3(0, minf(crane.h, 24.0) - 2.0, -1.0 if cam == 0 else 0.0)
	pl.cam_pivot.global_transform = Transform3D(Basis.looking_at(look - eye) * Basis.from_euler(Vector3(0, clampf(wrapf(pl.yaw, -PI, PI), -1.2, 1.2), 0)), eye)
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -0.5, 0.7), 0, 0)
	pl.camera.fov = 70.0
	pl.camera.set_meta("close", true)
	pl.body.visible = false

## the next piece: the one nearest to the hook
func goal() -> Dictionary:
	if crane.held:
		return {"x": 0.0, "z": PortCrane.LANE, "top": PortCrane.BED + PortCrane.BOX.y}
	var best := {}
	var bd := 1e9
	for s: Dictionary in src:
		var d := Vector2(float(s["x"]) - crane.gx, float(s["z"]) - crane.tz).length()
		if d < bd:
			bd = d
			best = s
	return best

func near(g: Dictionary) -> bool:
	return not g.is_empty() and absf(float(g["x"]) - crane.gx) < 1.25 and absf(float(g["z"]) - crane.tz) < 1.0

## how low the hook may go here
func _floor() -> float:
	var own := PortCrane.BOX.y if crane.held else 0.0
	var g := goal()
	if near(g):
		return float(g["top"])
	if crane.tz < -19.0:
		return (24.0 if _at_sea else 1.0) + own
	if crane.tz > 0.2:
		return 7.8 + own
	return (4.2 if absf(crane.tz - PortCrane.LANE) < 3.0 else 1.0) + own

func ready_to_grip() -> bool:
	var g := goal()
	return near(g) and crane.h - float(g["top"]) < 0.6 and (not crane.held or crane.lorry_there())

func prompt() -> Dictionary:
	if ready_to_grip():
		return {"text": "Поставить на грузовик" if crane.held else "Захватить контейнер", "action": "life", "cb": grip}
	return {"text": "Закончить работу" if done < PIECES else "Выйти из кабины", "action": "life", "cb": stop}

func grip() -> void:
	if not ready_to_grip():
		return
	Audio.play("crash_light", -10.0, 0.7)
	if crane.held:
		crane.held = false
		crane.cargo.mesh = crane.load_.mesh
		crane.cargo.visible = true
		crane.lorry_leaves()
		done += 1
		var p := PAY + int(maxf(NORM * done - t, 0.0) / maxf(done, 1) * 14.0)
		earned += p
		Game.add_money(p, "Работа крановщиком")
		Harbour.help(6.0)
		Progress.count("containers")
		Progress.add_xp(25, "work")
		Harbour.st()["crane"] = int(Harbour.st()["crane"]) + 1
		if done >= PIECES:
			world.hud.big_message("СМЕНА ЗАКОНЧЕНА: $%s" % Life.fmt(earned), Color(0.5, 1.0, 0.6), 3.0)
			Audio.play("mission_pass", -4.0)
			stop()
	else:
		var g := goal()
		crane.held = true
		crane.paint(int(g["c"]))
		(g["n"] as Node).queue_free()
		src.erase(g)

func _process(delta: float) -> void:
	if _over:
		return
	if pl.ride != self or pl.dead or not is_instance_valid(crane.node):
		_end(false)
		return
	t += delta
	pl.global_position = crane.trolley.global_transform * Vector3(4.5, 31.2, 2.4)
	var d := pl._input_dir() if not world.hud.menu_open() else Vector2.ZERO
	var up := Input.get_action_strength("jump") - Input.get_action_strength("crouch")
	drive(Vector3(d.x, up, d.y), delta)
	_hud -= delta
	if _hud <= 0.0:
		_hud = 0.2
		_line()

func drive(want: Vector3, delta: float) -> void:
	_v = _v.lerp(Vector3(want.x * 5.0, want.y * 9.0, want.z * 8.5), clampf(delta * 3.0, 0.0, 1.0))
	crane.gx = clampf(crane.gx + _v.x * delta, -15.0, 15.0)
	crane.tz = clampf(crane.tz + _v.z * delta, PortCrane.REACH.x, PortCrane.REACH.y)
	crane.h = clampf(crane.h + _v.y * delta, minf(_floor(), PortCrane.UP), PortCrane.UP)
	crane.place()

func _line() -> void:
	var g := goal()
	if g.is_empty():
		return
	var out := PackedStringArray()
	var dx := float(g["x"]) - crane.gx
	var dz := float(g["z"]) - crane.tz
	if absf(dx) > 0.9:
		out.append(Lang.t("вправо %d м" if dx > 0.0 else "влево %d м") % ceili(absf(dx)))
	if absf(dz) > 0.7:
		out.append(Lang.t("от моря %d м" if dz > 0.0 else "к морю %d м") % ceili(absf(dz)))
	if out.is_empty():
		out.append(Lang.t("вниз %d м") % ceili(maxf(crane.h - float(g["top"]), 0.0)) if not ready_to_grip() else Lang.t("можно!"))
	world.hud.set_objective("%s %d/%d • %s" % [Lang.t("Поставьте контейнер на грузовик") if crane.held else Lang.t("Захватите контейнер"), done, PIECES, ", ".join(out)])

func save_place() -> Vector3:
	return back

func stop() -> void:
	_end(true)

func _end(walk: bool) -> void:
	if _over:
		return
	_over = true
	for s: Dictionary in src:
		if is_instance_valid(s["n"]):
			(s["n"] as Node).queue_free()
	src.clear()
	if is_instance_valid(crane.node):
		crane.driver = null
		crane.held = false
		crane.h = maxf(crane.h, 12.0)
		crane._step = 0
	world.hud.set_objective("")
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	if walk or pl.ride == self:
		pl.leave_train(back, PI)
	queue_free()
