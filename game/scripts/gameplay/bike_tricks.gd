class_name BikeTricks
extends Node
## Recognises tricks on motorbikes, scooters and bicycles ridden by the player: wheelie, stoppie,
## jumps with backflips / frontflips, spins and barrel rolls; pays a small reward, shows them on the HUD,
## and throws the rider off after a bad landing or an over-rotated wheelie.

const MIN_WHEELIE_S := 0.8
const FLIP_TOL := 0.9          # rad: a flip counts if the bike turned at least 360° - ~50°
const SPIN_TOL := 0.45         # rad, per 180°

var world: GameWorld
var last: Dictionary = {}      # last finished trick: {"name", "parts", "reward", ...} (tests, HUD)
var bails := 0
var _ground := {}              # running wheelie / stoppie: {"kind", "t", "d"}
var _air := {}                 # running jump: {"t", "pitch", "yaw", "roll", "start", "top"}
var _veh: Vehicle = null

func setup(w: GameWorld) -> void:
	world = w

func _physics_process(delta: float) -> void:
	var pl := world.player
	var v: Vehicle = pl.vehicle if pl else null
	if v == null or not is_instance_valid(v) or v.kind != "bike" or v.health <= 0.0:
		_reset()
		return
	if v != _veh:
		_reset()
		_veh = v
	var c := v.bike_contact()
	var front_g: bool = c[0]
	var rear_g: bool = c[1]
	var up := v.global_basis.y
	var fwd := -v.global_basis.z
	var right := v.global_basis.x
	var hspeed := Vector2(v.linear_velocity.x, v.linear_velocity.z).length()
	if not front_g and not rear_g:
		if not _ground.is_empty():
			_finish_ground()
		if _air.is_empty():
			if v.air_time < 0.15:
				return
			_air = {"t": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "start": v.global_position, "top": v.global_position.y}
		var av := v.angular_velocity
		_air["t"] = float(_air["t"]) + delta
		_air["pitch"] = float(_air["pitch"]) + av.dot(right) * delta
		_air["yaw"] = float(_air["yaw"]) + av.dot(up) * delta
		_air["roll"] = float(_air["roll"]) + av.dot(fwd) * delta
		_air["top"] = maxf(float(_air["top"]), v.global_position.y)
		_live_air()
		# landed on the roof / the side: no wheel touches, but the body does
		if float(_air["t"]) > 0.3 and up.y < 0.4 and not v._contacts.is_empty():
			_bail(v, "Неудачное приземление")
		return
	if not _air.is_empty():
		_land(v, up)
		return
	# on the ground: wheelie / stoppie
	var pitch := v.bike_pitch()
	if rear_g and pitch > 1.2:
		_bail(v, "Опрокинулся назад")
		return
	if front_g and pitch < -1.0:
		_bail(v, "Перелетел через руль")
		return
	var kind := ""
	if rear_g and not front_g and pitch > 0.1:
		kind = "wheelie"
	elif front_g and not rear_g and pitch < -0.08:
		kind = "stoppie"
	if kind == "":
		if not _ground.is_empty():
			_finish_ground()
		return
	if not _ground.is_empty() and _ground["kind"] != kind:
		_finish_ground()
	if _ground.is_empty():
		_ground = {"kind": kind, "t": 0.0, "d": 0.0}
	_ground["t"] = float(_ground["t"]) + delta
	_ground["d"] = float(_ground["d"]) + hspeed * delta
	if float(_ground["t"]) > 0.4:
		world.hud.trick_live("%s  %.1f с · %d м" % ["ВИЛЛИ" if kind == "wheelie" else "СТОППИ", float(_ground["t"]), roundi(float(_ground["d"]))])

func _finish_ground() -> void:
	var g := _ground
	_ground = {}
	var t := float(g["t"])
	var d := float(g["d"])
	var wheelie: bool = g["kind"] == "wheelie"
	if t < (MIN_WHEELIE_S if wheelie else 0.4) or d < 3.0:   # a stoppie is short by nature: 0.4 s counts
		return
	var reward := maxi(5, roundi(d * (0.8 if wheelie else 1.6)))
	var name := "Вилли" if wheelie else "Стоппи"
	var key := "best_wheelie_m" if wheelie else "best_stoppie_m"
	var best := float(Game.stats.get(key, 0.0))
	var record := d > best + 0.5
	if record:
		Game.stats[key] = snappedf(d, 0.1)
	_award(name, ["%.1f с · %d м%s" % [t, roundi(d), "  — рекорд!" if record else ""]], reward, {"kind": g["kind"], "t": t, "d": d})

func _land(v: Vehicle, up: Vector3) -> void:
	var a := _air
	_air = {}
	var t := float(a["t"])
	if up.y < 0.45:
		_bail(v, "Неудачное приземление")
		return
	var parts: Array = []
	var names: Array = []
	var reward := 0
	var flips := int((absf(float(a["pitch"])) + FLIP_TOL) / TAU)
	if flips > 0:
		var nm := "Сальто назад" if float(a["pitch"]) > 0.0 else "Сальто вперёд"
		names.append(nm + (" ×%d" % flips if flips > 1 else ""))
		reward += 120 * flips
	var rolls := int((absf(float(a["roll"])) + FLIP_TOL) / TAU)
	if rolls > 0:
		names.append("Бочка" + (" ×%d" % rolls if rolls > 1 else ""))
		reward += 100 * rolls
	var halves := int((absf(float(a["yaw"])) + SPIN_TOL) / PI)
	if halves > 0:
		names.append("Поворот %d°" % (halves * 180))
		reward += 30 * halves
	var start: Vector3 = a["start"]
	var dist := minf(Vector2(v.global_position.x - start.x, v.global_position.z - start.z).length(), 500.0)   # (a teleport in the air is no jump)
	var height := float(a["top"]) - minf(start.y, v.global_position.y)
	if names.is_empty():
		if t < 1.0 and dist < 18.0:
			return
		names.append("Прыжок")
	reward += roundi(dist * 0.6)
	if names.size() >= 2:
		reward *= names.size()
		parts.append("Комбо ×%d" % names.size())
	parts.push_front("%.1f с · %d м · высота %d м" % [t, roundi(dist), roundi(height)])
	Game.stats["best_air_s"] = maxf(float(Game.stats.get("best_air_s", 0.0)), snappedf(t, 0.1))
	if flips > 0:
		Game.stats["bike_flips"] = int(Game.stats.get("bike_flips", 0)) + flips
	_award(" + ".join(names), parts, reward, {"kind": "air", "flips": flips, "rolls": rolls, "spin": halves * 180, "t": t, "d": dist,
		"pitch": float(a["pitch"]), "yaw": float(a["yaw"]), "roll": float(a["roll"])})

func _award(title: String, parts: Array, reward: int, info: Dictionary) -> void:
	Game.add_money(reward, "Трюк на байке: " + title)
	Game.stats["bike_tricks"] = int(Game.stats.get("bike_tricks", 0)) + 1
	last = info.merged({"name": title, "parts": parts, "reward": reward})
	world.hud.show_trick(title.to_upper(), "  ·  ".join(parts) + "   +$%d" % reward, Color(1.0, 0.85, 0.3))
	Audio.play("cash", -10.0)
	print("[tricks] ", title, " | ", " · ".join(parts), " | +$", reward)

func _live_air() -> void:
	var p := absf(float(_air["pitch"]))
	var y := absf(float(_air["yaw"]))
	var r := absf(float(_air["roll"]))
	if p < 1.5 and y < 1.5 and r < 1.5:
		return
	var bits: Array = []
	if p >= 1.5:
		bits.append("сальто %d°" % roundi(rad_to_deg(p)))
	if y >= 1.5:
		bits.append("поворот %d°" % roundi(rad_to_deg(y)))
	if r >= 1.5:
		bits.append("бочка %d°" % roundi(rad_to_deg(r)))
	world.hud.trick_live(" · ".join(bits))

func _bail(v: Vehicle, reason: String) -> void:
	last = {"name": "bail", "reason": reason, "up_y": snappedf(v.global_basis.y.y, 0.01), "pitch": snappedf(v.bike_pitch(), 0.01),
		"air": _air.duplicate(), "contacts": v._contacts.size()}
	_ground = {}
	_air = {}
	bails += 1
	var pl := world.player
	var vel := v.linear_velocity
	world.hud.show_trick("ПАДЕНИЕ", reason, Color(1.0, 0.45, 0.4))
	print("[tricks] bail: ", reason)
	v.lean = 0.0
	pl.exit_vehicle(true)
	pl.velocity = vel * 0.5 + Vector3.UP * 3.0
	pl.take_damage(clampf(vel.length() * 1.2, 8.0, 35.0), null)
	_veh = null

func _reset() -> void:
	if not _ground.is_empty():
		_finish_ground()
	_ground = {}
	_air = {}
	_veh = null
