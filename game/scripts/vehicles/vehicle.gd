class_name Vehicle
extends RigidBody3D
## Drivable vehicle: raycast-suspension car/motorbike physics, kinematic traffic mode, lights, damage & deformation.

signal destroyed(v: Vehicle)

enum Mode {PARKED, TRAFFIC, DRIVEN, WRECK}

var model_id := "mirado"
var spec := {}
var data := {}
var kind := "car"
var mode := Mode.PARKED
var driver: Node = null          # player or null
var npc_driver := false           # an NPC sits inside (traffic/police)
var is_police := false
var owned_id := -1
var max_health := 1000.0
var health := 1000.0
var armor := 1.0
var color1 := Color.RED
var color2 := Color.WHITE
var upgrades := {"engine": 0, "brakes": 0, "suspension": 0, "armor": 0, "turbo": 0}
# controls
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false
var steer_smooth := 0.0
var headlights_manual := -1      # -1 auto
var head_on := false             # headlights currently lit (read by WorldFX for the fake light pool)
# two-wheeler tricks (set by the rider every frame)
var lean := 0.0                  # +1 lean back (wheelie, backflip), -1 lean forward (stoppie, frontflip)
var air_roll := 0.0              # barrel roll input while airborne (+ = to the right)
var hop := false                 # bicycles: one-shot bunny hop request
var air_time := 0.0              # seconds with no wheel on the ground
var _hop_cd := 0.0
var indicator := 0               # -1 left, 1 right, 2 hazard
var siren_on := false
var horn_on := false
# state
var speed := 0.0                 # signed forward m/s
var rpm := 0.0
var gear := 1
var wheels: Array = []
var wheel_nodes: Array[Node3D] = []
var body_mi: MeshInstance3D
var lod_mi: MeshInstance3D
var rest_len := 0.22
var spring_k := 0.0
var spring_pre := 0.0    # preload of sport springs: they hold the car at the same sag however stiff
var ride_drop := 0.0     # how much lower sport suspension carries the car (m)
var damper := 0.0
var top_ms := 50.0
var power := 8000.0
var grip := 1.4
var downforce := 0.0
var traffic_speed := 0.0
var engine_snd: AudioStreamPlayer3D
var skid_snd: AudioStreamPlayer3D
var siren_snd: AudioStreamPlayer3D
var _snd_timer := 0.0
var _prev_vel := Vector3.ZERO
var _contacts: Array = []
var _deform_mesh: ArrayMesh
var _deform_cd := 0.0
var _flip_timer := 0.0
var smoke: GPUParticles3D
var fire: GPUParticles3D
var _blink := 0.0
var _siren_phase := 0.0
var ai: VehicleAI = null
var net_driven := false         # another player of the group is at the wheel (NetWorld moves it)
var seat_node: Node3D
var passengers: Array = []
var fuel_use := 1.0
var stuck_timer := 0.0
var wheel_spin := 0.0
var _query: PhysicsRayQueryParameters3D
var last_hit_by_player := 0.0
var lift_input := 0.0      # heli collective / plane throttle change
var roll_input := 0.0
var plane_throttle := 0.0
var gear_down := true          # the undercarriage of an aeroplane; it takes a moment to go in and out
var gear_k := 1.0
var flaps := 0                 # 0 in, 1 for take-off, 2 for landing
var _legs: MeshInstance3D = null
var rotor: Node3D
var tail_rotor: Node3D
var rotor_speed := 0.0
var in_water := false
var flooded := false        # the engine drowned in deep water: dead until the vehicle is repaired
var water_depth := 0.0      # water above the wheels' contact line (m); 0 on dry land
var _flood := 0.0           # 0..1 water getting into the engine (power fades, then it stalls)
var _cabin_water := 0.0     # 0..1 how full of water the body is: a car floats for a while, then sinks
var _under_t := 0.0         # time the driver has spent completely under water
var reverse_request := false   # set by the AI when it wants to back up
var _idle_t := 0.0
var brake_mult := 1.0          # per-model brakes (spec "brk")
var tank_l := 0.0              # fuel tank volume (l), 0 = no fuel needed
var fuel_l := 0.0              # fuel in the tank (l)
var _empty_warned := false
static var cheat_speed := 1.0  # cheat: engine power / top speed multiplier for the player's vehicle
static var cheat_god := false  # cheat: the player's vehicle takes no damage

static var streamer: Streamer = null
var more_rotors: Array[MeshInstance3D] = []          # (the second engine of a twin)
var rig: SpecialRig = null     # rescue and special machines: ladder, boom, cannon, bucket… (what moves)
## the player's own cars: what design and set-up make of the forces (RaceSetup.coeff); empty for every other car
var rs := {}
var tyre_t := 22.0             # temperature of the tyres (°C)
var eng_t := 0.3               # 1.0: the engine is too hot and gives less
var _thr := 0.0
var _g := 1
var _gap := 0.0                # no pull while the gears change
var _hot_said := false
var loose := 1.0                # what is under the wheels: 1 asphalt … 0.6 deep gravel (RaceWorld)
static var test_surface := {}  # the test ground waters its tracks: {wet, snow}

func setup(id: String, c1: Color, c2 := Color.WHITE) -> void:
	model_id = id
	spec = VehicleCatalog.spec(id)
	kind = String(spec["kind"])
	data = VehicleCatalog.build(id)
	tank_l = VehicleCatalog.tank_of(id)
	brake_mult = float(spec.get("brk", 1.0))
	fuel_l = tank_l * randf_range(0.35, 0.95)
	color1 = c1
	color2 = c2
	is_police = String(spec.get("livery", "")) in ["police", "swat"]
	if String(spec.get("livery", "")) == "police":
		color1 = Color(0.08, 0.08, 0.1); color2 = Color(0.95, 0.95, 0.95)
	elif String(spec.get("livery", "")) == "taxi":
		color1 = Color(0.95, 0.75, 0.1); color2 = Color(0.1, 0.1, 0.1)
	elif String(spec.get("livery", "")) == "ambulance":
		color1 = Color(0.95, 0.95, 0.95); color2 = Color(0.85, 0.1, 0.1)
	elif String(spec.get("livery", "")) == "swat":
		color1 = Color(0.12, 0.13, 0.16); color2 = Color(0.1, 0.1, 0.12)
	armor = float(spec.get("armor", 1.0))
	mass = float(spec["mass"])
	power = float(spec["power"])
	top_ms = float(spec["top"]) / 3.6
	grip = float(spec.get("grip", 1.4))
	downforce = float(spec.get("downforce", 0.0))
	rest_len = float(spec.get("susp", 0.22))
	collision_layer = Layers.VEHICLE
	# not DEBRIS: a knocked-down lamp pole lying across the road hung cars up on it (AI cars got stuck for good)
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	contact_monitor = true
	max_contacts_reported = 6
	# swept collision: at hundreds of km/h a car moves several metres per physics step and would
	# otherwise pass through thin walls, the ground surface or other cars
	continuous_cd = true
	can_sleep = true
	angular_damp = 1.2 if kind == "car" else 2.0
	linear_damp = 0.02
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var sz: Vector3 = data["size"]
	center_of_mass = Vector3(0, float(data["center_y"]) * 0.6, 0) if kind == "car" else Vector3(0, float(data["center_y"]) * 0.5, 0)
	_build_nodes()
	_apply_paint()
	var n := maxi(wheels.size(), 1)
	spring_k = mass * 9.81 / n / (rest_len * 0.5)
	damper = 0.35 * 2.0 * sqrt(spring_k * mass / n)
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	_query.exclude = [get_rid()]
	apply_upgrades(upgrades)
	if spec.has("func"):
		rig = SpecialRig.make(self)

const TURBO_POWER := [0.0, 0.25, 0.45, 0.7]       # extra engine power per turbo level
const TURBO_TOP := [0.0, 0.08, 0.14, 0.22]
const BRAKE_MULT := [1.0, 1.6, 2.3, 3.2]           # brake force per brake level
const BRAKE_GRIP := [1.0, 1.25, 1.5, 1.8]          # how hard the tyres can bite while braking
const LOWER := [0.0, 0.03, 0.06, 0.09]             # body lowered by sport suspension (m)

func apply_upgrades(u: Dictionary) -> void:
	upgrades = u.duplicate()
	_preview_hex = "-"
	var tl := clampi(int(u.get("turbo", 0)), 0, 3)
	power = float(spec["power"]) * (1.0 + 0.12 * int(u.get("engine", 0)) + float(TURBO_POWER[tl]))
	top_ms = float(spec["top"]) / 3.6 * (1.0 + 0.04 * int(u.get("engine", 0)) + float(TURBO_TOP[tl]))
	var sl := clampi(int(u.get("suspension", 0)), 0, 3)
	grip = float(spec.get("grip", 1.4)) * (1.0 + 0.07 * sl)
	armor = float(spec.get("armor", 1.0)) * (1.0 + 0.3 * int(u.get("armor", 0)))
	# sport suspension: stiffer springs and dampers, and the whole car sits lower (the wheels tuck up
	# into the arches). The springs are preloaded so a stiffer spring doesn't lift the car back up.
	var n := maxi(wheels.size(), 1)
	if rest_len > 0.0 and kind == "car":   # (a bike's tuned suspension only grips better: its lean and tricks need its geometry)
		var base_k := mass * 9.81 / n / (rest_len * 0.5)
		spring_k = base_k * (1.0 + 0.35 * sl)
		spring_pre = mass * 9.81 / n if sl > 0 else 0.0
		damper = 0.35 * 2.0 * sqrt(spring_k * mass / n) * (1.0 + 0.15 * sl)
		ride_drop = float(LOWER[sl])
		for w in wheels:
			if w.has("mount0"):
				w["mount"] = (w["mount0"] as Vector3) + Vector3(0, ride_drop, 0)
	if spec.has("eng") or (kind == "car" and u.get("setup") is Dictionary):
		_apply_setup(u)
	elif not rs.is_empty():      # (the factory set-up of a real make is back)
		rs = {}
		downforce = 0.0
		brake_mult = float(spec.get("brk", 1.0))
	_apply_trim()
	_update_tuning_parts()

## an own car: engine, gears, springs, brakes and wings the way they are set up
func _apply_setup(u: Dictionary) -> void:
	var su := RaceSetup.of(spec, u)
	rs = RaceSetup.coeff(spec, su)
	power *= float(rs["pull"])
	top_ms *= float(rs["top"])
	downforce = float(rs["aero"])
	brake_mult = float(spec.get("brk", 1.0)) * float(rs["bpow"])
	fuel_use = float(spec.get("fuel_use", 1.0))
	var n := maxi(wheels.size(), 1)
	var sport := 0.35 * int(spec.get("susp_lvl", 0))
	spring_pre = mass * 9.81 / n
	spring_k = maxf(spring_k, mass * 9.81 / n / (rest_len * 0.5) * (1.0 + sport)) * float(rs["stiff"])
	damper = 0.35 * 2.0 * sqrt(spring_k * mass / n) * float(rs["damp"])
	ride_drop = maxf(ride_drop, 0.02 * int(spec.get("susp_lvl", 0))) + float(rs["drop"])
	for i in wheels.size():
		wheels[i]["mount"] = (wheels[i]["mount0"] as Vector3) + Vector3(0, ride_drop, 0)
		if spec.has("eng"):
			(wheel_nodes[i].get_child(0) as MeshInstance3D).mesh = CustomCar.wheel_of(spec, su)

## the colour of the wheels and the tint of the windows
func _apply_trim() -> void:
	var rh := String(upgrades.get("rims", ""))
	var rc := Color(rh) if rh != "" else (Color(0.82, 0.82, 0.84) if not spec.has("design") else Color(String(spec["design"]["rimc"])))
	for wn in wheel_nodes:
		(wn.get_child(0) as MeshInstance3D).set_instance_shader_parameter("rim_col", rc)
	if not _interior_view:
		_glass_override()

func _glass_override() -> void:
	if body_mi == null or body_mi.mesh == null or kind != "car":
		return
	var t := clampi(int(upgrades.get("tint", 0)), 0, 3)
	var m := body_mi.mesh
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			body_mi.set_surface_override_material(i, VehicleCatalog.glass_mat_tint(t) if t > 0 else null)

# ------------------------------------------------------------------ grip of the road, mileage, the driver's skill
var trip_km := 0.0            # driven since the last save (added to the car's papers)
var road_k := 1.0             # what rain, snow and the tyres leave of the grip
var _road_t := 0.0
var _km_part := 0.0

func _update_road(delta: float, aspeed: float) -> void:
	var player_drives := driver is Player
	if player_drives:
		var km := aspeed * delta * 0.001
		trip_km += km
		_km_part += km
		if _km_part > 1.0:      # practice makes the driver
			_km_part -= 1.0
			Progress.count("km")
			Progress.train("drive" if kind in ["car", "bike"] else "pilot", 0.04)
	_road_t -= delta
	if _road_t > 0.0:
		return
	_road_t = 0.5
	var w := GameWorld.instance
	road_k = 1.0
	if w != null and w.sky != null and kind in ["car", "bike"]:
		var tyre := String(upgrades.get("tyres", "road")) if rs.is_empty() else String(rs["tyre"])
		var wet: float = w.sky.wetness
		var snow: float = w.sky.snow_cover
		if player_drives and not test_surface.is_empty():
			wet = float(test_surface["wet"])
			snow = float(test_surface["snow"])
		elif Autodrome.near(global_position):      # the lanes of the test ground
			var lane := Autodrome.surface(global_position.x, global_position.z)
			if not lane.is_empty():
				wet = float(lane["wet"])
				snow = float(lane["snow"])
		var cond := {}
		if player_drives and (not rs.is_empty() or not tyre in ["road", "sport", "winter"]):
			cond = {"temp": tyre_t, "wear": float(upgrades.get("tyre_wear", 0.0))}
			var sl := 0.0
			for q in wheels:
				sl = maxf(sl, float(q["slip"]))
			tyre_t = Tyres.warm(tyre_t, tyre, aspeed, sl, wet, snow, 0.5)
			if aspeed > 2.0:
				var km2 := aspeed * 0.0005
				upgrades["tyre_wear"] = clampf(float(cond["wear"]) + km2 * 0.01 * float(Tyres.DATA[tyre]["wear"]) * (1.0 + sl * 6.0) * lerpf(0.6, 1.6, clampf(aspeed / 60.0, 0.0, 1.0)), 0.0, 1.0)
		if not rs.is_empty():
			cond["press"] = rs["press"]
			cond["width"] = rs["width"]
		road_k = Tyres.grip(tyre, wet, snow, cond)
		if player_drives:
			road_k *= 1.0 + 0.008 * Progress.skill_level("drive")
		elif not (ai is VehicleAI and (ai as VehicleAI).racer):                    # (racing drivers have the same grip as the player)
			road_k = lerpf(1.0, road_k, 0.4)      # (the others know their city: they brake earlier)

# ------------------------------------------------------------------ tuning parts that show
var _neon: MeshInstance3D = null         # the underglow strip
var _neon_light: OmniLight3D = null
var _flame_t := 0.0
const NEON_COLORS := [["Голубая", "29b6ff"], ["Розовая", "ff3fb4"], ["Зелёная", "39ff6a"], ["Красная", "ff2a2a"],
	["Фиолетовая", "9a4dff"], ["Белая", "ffffff"], ["Жёлтая", "ffd31a"], ["Оранжевая", "ff7a1a"]]

## show an underglow colour without buying it (the tuning menu's preview); "" previews no neon
func preview_neon(hex: String) -> void:
	_preview_hex = hex if hex != String(upgrades.get("neon", "")) else "-"
	_update_tuning_parts()

var _preview_hex := "-"   # "-": no preview, show what was bought

func neon_color() -> Color:
	var h := String(upgrades.get("neon", "")) if _preview_hex == "-" else _preview_hex
	return Color(h) if h != "" else Color(0, 0, 0, 0)

## the parts the tuning shop fits are seen on the car: coil-overs at the wheels, the underglow strip
func _update_tuning_parts() -> void:
	if body_mi == null or kind not in ["car", "bike"]:
		return
	var tl := clampi(int(upgrades.get("turbo", 0)), 0, 3)
	if tl > 0 and kind == "car" and _pipes == null:
		var sz0: Vector3 = data["size"]
		var clear := float(data["center_y"]) - sz0.y * 0.5
		var pm := MeshBuilder.new()
		for sx: float in [-1.0, 1.0]:
			for k in 2:
				var x := sx * sz0.x * 0.28 + sx * (0.11 * k - 0.055)
				var y := clear + 0.07
				pm.col = Color(0.8, 0.82, 0.86)
				pm.add_cylinder(Vector3(x, y, sz0.z * 0.5 - 0.15), Vector3(x, y, sz0.z * 0.5 + 0.08), 0.05, 0.05, 10)
				pm.col = Color(0.05, 0.05, 0.05)
				pm.add_cylinder(Vector3(x, y, sz0.z * 0.5 - 0.1), Vector3(x, y, sz0.z * 0.5 + 0.085), 0.036, 0.036, 8)
		_pipes = MeshInstance3D.new()
		_pipes.mesh = pm.commit(null, Mats.get_mat("vcolor"))
		_pipes.visibility_range_end = 60.0
		_pipes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body_mi.add_child(_pipes)
	elif tl == 0 and _pipes != null:
		_pipes.queue_free()
		_pipes = null
	var nc := neon_color()
	if nc.a > 0.0:
		if _neon == null:
			var sz: Vector3 = data["size"]
			var mb2 := MeshBuilder.new()
			mb2.col = Color(1, 1, 1)
			var hx := sz.x * 0.42
			var hz := sz.z * 0.4
			for sx: float in [-1.0, 1.0]:
				mb2.add_box(Vector3(sx * hx - 0.03, 0.14, -hz), Vector3(sx * hx + 0.03, 0.18, hz), true)
			for sz2: float in [-1.0, 1.0]:
				mb2.add_box(Vector3(-hx, 0.14, sz2 * hz - 0.03), Vector3(hx, 0.18, sz2 * hz + 0.03), true)
			_neon = MeshInstance3D.new()
			_neon.mesh = mb2.commit(null, null)
			_neon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body_mi.add_child(_neon)   # it rides with the body
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = nc
		_neon.material_override = m
		_neon.visible = true
	elif _neon != null:
		_neon.visible = false

# ------------------------------------------------------------------ the body moving on its springs
## The body visibly rides on the suspension: the nose dives under braking, the tail squats under power,
## the body leans out of a turn and bounces back. Sport suspension sits lower and leans less.
var _sway := Vector2.ZERO        # x: pitch (+ nose up), y: roll (+ top leans left), radians
var _sway_v := Vector2.ZERO
var _heave := 0.0                # body bob (m)
var _heave_v := 0.0
var _sway_prev := Vector3.ZERO
const SWAY_AMP := [1.0, 0.8, 0.65, 0.5]
const SWAY_HZ := [1.5, 1.9, 2.3, 2.8]

func _update_sway(delta: float, grounded: int) -> void:
	if body_mi == null or delta <= 0.0:
		return
	var b := global_transform.basis
	var acc := (linear_velocity - _sway_prev) / delta
	_sway_prev = linear_velocity
	var sl := clampi(int(upgrades.get("suspension", 0)), 0, 3)
	var amp := float(SWAY_AMP[sl])
	var tgt := Vector2.ZERO
	if grounded >= 3:
		tgt = Vector2(clampf(acc.dot(-b.z) * 0.004, -0.045, 0.03), clampf(acc.dot(b.x) * 0.005, -0.055, 0.055)) * amp
	var w := TAU * float(SWAY_HZ[sl])
	_sway_v += ((tgt - _sway) * w * w - _sway_v * 2.0 * 0.38 * w) * delta
	_sway = (_sway + _sway_v * delta).clamp(Vector2(-0.07, -0.08), Vector2(0.07, 0.08))
	_heave_v += (-_heave * w * w - _heave_v * 2.0 * 0.22 * w) * delta
	_heave = clampf(_heave + _heave_v * delta, -0.08, 0.06)
	var pivot := Vector3(0, float(data["center_y"]) * 0.5, 0)
	var bs := Basis.from_euler(Vector3(_sway.x, 0.0, _sway.y))
	var xf := Transform3D(bs, pivot - bs * pivot + Vector3(0, _heave, 0))
	body_mi.transform = xf
	lod_mi.transform = xf

## height of the road under the car in its own frame, from the suspension state
func ground_y() -> float:
	var comp := 0.0
	var nw := 0
	for wh in wheels:
		if wh["ground"]:
			comp += float(wh["comp"])
			nw += 1
	return rest_len * ((comp / nw if nw > 0 else 0.5) - 0.5) + ride_drop

## a push down on the body: it sinks on the springs and bounces back (the tuning shop shows the suspension)
func bounce(depth := 0.05) -> void:
	_heave_v -= depth * TAU * float(SWAY_HZ[clampi(int(upgrades.get("suspension", 0)), 0, 3)])

func _rest_body() -> void:
	_sway = Vector2.ZERO
	_sway_v = Vector2.ZERO
	_heave = 0.0
	_heave_v = 0.0
	if body_mi:
		body_mi.transform = Transform3D.IDENTITY
		lod_mi.transform = Transform3D.IDENTITY

var _prev_thr := 0.0
var boost := 0.0                              # turbo boost 0..1: spools up with throttle and revs (HUD gauge)
var _turbo_snd: AudioStreamPlayer3D = null
var _pipes: MeshInstance3D = null             # big chrome exhaust tips of a turbo car

func exhaust_pos() -> Vector3:
	var sz: Vector3 = data["size"]
	if kind == "bike":
		return global_transform * Vector3(0.18, 0.42, sz.z * 0.42)
	var clear := float(data["center_y"]) - sz.y * 0.5
	return global_transform * Vector3(sz.x * 0.28, clear + 0.07, sz.z * 0.5 + 0.12)

## turbo: the spool whistle under throttle; lifting off at high boost the blow-off valve hisses and the
## exhaust spits flames; the underglow lights the road at night
func _tuning_fx(delta: float, thr_now: float) -> void:
	var tl := clampi(int(upgrades.get("turbo", 0)), 0, 3)
	_flame_t -= delta
	if tl > 0 and driver != null and health > 0.0:
		if _flame_t <= 0.0 and thr_now < 0.1 and _prev_thr > 0.5 and boost > 0.4:
			_flame_t = 0.45
			var ex := exhaust_pos()
			var back := global_transform.basis.z
			for k in 2 + tl:
				Effects._burst(get_tree(), ex + back * (0.15 * k), Color(1.0, 0.45 + 0.1 * k, 0.12), 6 + 3 * tl, 0.16, 3.0, 0.1 + 0.03 * tl, true)
			if kind == "car":
				var ex2 := ex - global_transform.basis.x * (float((data["size"] as Vector3).x) * 0.56)
				Effects._burst(get_tree(), ex2, Color(1.0, 0.5, 0.15), 6 + 3 * tl, 0.16, 3.0, 0.1 + 0.03 * tl, true)
			Audio.play_at("turbo_bov", global_position, -3.0 + tl, randf_range(0.95, 1.08), 90.0)
			Audio.play_at("turbo_pop", ex, -4.0 + 2.0 * tl, randf_range(0.9, 1.1), 120.0)
		var want := clampf(thr_now, 0.0, 1.0) * clampf((rpm - 0.2) / 0.5, 0.0, 1.0)
		boost = move_toward(boost, want, delta * (0.9 + 0.2 * tl if want > boost else 2.5))
		if _turbo_snd == null:
			_turbo_snd = Audio.make_emitter(self, "turbo_whine", -40.0, 50.0)
			_turbo_snd.play()
		_turbo_snd.pitch_scale = 0.5 + boost * 0.8
		_turbo_snd.volume_db = lerpf(-40.0, -12.0 + 2.0 * tl, boost)
	else:
		boost = 0.0
		if _turbo_snd != null:
			_turbo_snd.queue_free()
			_turbo_snd = null
	_prev_thr = thr_now
	var nc := neon_color()
	var want_light := nc.a > 0.0 and driver != null and Settings.street_light_count() > 0
	if want_light and _neon_light == null:
		_neon_light = OmniLight3D.new()
		_neon_light.position = Vector3(0, 0.2, 0)
		_neon_light.omni_range = 4.5
		_neon_light.light_energy = 2.2
		_neon_light.shadow_enabled = false
		add_child(_neon_light)
	if _neon_light:
		_neon_light.visible = want_light
		_neon_light.light_color = nc

func _build_nodes() -> void:
	var sz: Vector3 = data["size"]
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if kind == "bike":
		box.size = Vector3(0.5, 1.0, sz.z)
		cs.position = Vector3(0, float(data["center_y"]) + 0.05, 0)
	elif kind == "boat":
		box.size = Vector3(sz.x, sz.y * 0.9, sz.z * 0.95)
		cs.position = Vector3(0, sz.y * 0.1, 0)
	elif kind == "heli":
		box.size = Vector3(1.9, 1.9, 4.2)
		cs.position = Vector3(0, 1.35, 0.3)
		var tail := CollisionShape3D.new()
		var tb := BoxShape3D.new()
		tb.size = Vector3(0.5, 0.6, 5.0)
		tail.shape = tb
		tail.position = Vector3(0, 1.75, 4.2)
		add_child(tail)
		var sk := CollisionShape3D.new()
		var sb := BoxShape3D.new()
		sb.size = Vector3(2.0, 0.3, 3.0)
		sk.shape = sb
		sk.position = Vector3(0, 0.15, 0.3)
		add_child(sk)
	elif data.has("boxes"):
		box.size = data["boxes"][0][0]
		cs.position = data["boxes"][0][1]
		for q: Array in (data["boxes"] as Array).slice(1):
			var c2 := CollisionShape3D.new()
			var b2 := BoxShape3D.new()
			b2.size = q[0]
			c2.shape = b2
			c2.position = q[1]
			add_child(c2)
	elif kind == "plane":
		box.size = Vector3(1.3, 1.3, 8.5)
		cs.position = Vector3(0, 1.5, 0.5)
		var wing := CollisionShape3D.new()
		var wbx := BoxShape3D.new()
		wbx.size = Vector3(11.0, 0.2, 1.5)
		wing.shape = wbx
		wing.position = Vector3(0, 1.8, -0.55)
		add_child(wing)
	else:
		box.size = Vector3(sz.x * 0.96, sz.y * 0.85, sz.z * 0.97)
		cs.position = Vector3(0, float(data["center_y"]) + 0.05, 0)
	cs.shape = box
	add_child(cs)
	body_mi = MeshInstance3D.new()
	body_mi.mesh = data["body"]
	add_child(body_mi)
	lod_mi = MeshInstance3D.new()
	lod_mi.mesh = data["lod"]
	add_child(lod_mi)
	if data["lod"] != data["body"]:
		body_mi.visibility_range_end = 70.0
		body_mi.visibility_range_end_margin = 5.0
		lod_mi.visibility_range_begin = 70.0
		lod_mi.visibility_range_end = 700.0
		lod_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		lod_mi.visible = false
		body_mi.visibility_range_end = 900.0
	wheels.clear()
	for w in data.get("wheels", []):
		var wd: Dictionary = (w as Dictionary).duplicate()
		var wr: float = wd["r"]
		var p: Vector3 = wd["pos"]
		wd["mount"] = Vector3(p.x, wr + rest_len * 0.5 + (0.0 if kind != "plane" else 0.45), p.z)
		wd["mount0"] = wd["mount"]
		wd["comp"] = 0.5
		wd["prev_comp"] = 0.5
		wd["spin"] = 0.0
		wd["ground"] = false
		wd["load"] = 0.0
		wd["slip"] = 0.0
		wheels.append(wd)
		var wn := Node3D.new()
		var wm := MeshInstance3D.new()
		wm.mesh = data["wheel"]
		wm.visibility_range_end = 75.0 if kind != "plane" else 300.0
		wn.add_child(wm)
		add_child(wn)
		wn.position = Vector3(float(wd.get("vx", p.x)), wr, p.z)
		wheel_nodes.append(wn)
	if data.has("salon"):
		CustomCar.decorate(body_mi, spec, data)
	elif spec.has("atl"):
		AtelierBuild.decorate(body_mi, spec, data)
	seat_node = Node3D.new()
	seat_node.position = data["seat"]
	add_child(seat_node)
	for k in [["rotor", "rotor_pos"], ["tail_rotor", "tail_pos"], ["prop", "prop_pos"]]:
		if data.has(k[0]):
			var rm := MeshInstance3D.new()
			rm.mesh = data[k[0]]
			rm.position = data[k[1]]
			add_child(rm)
			if k[0] == "tail_rotor":
				tail_rotor = rm
			else:
				rotor = rm
	if data.has("legs"):
		_legs = MeshInstance3D.new()
		_legs.mesh = data["legs"]
		_legs.visibility_range_end = 300.0
		add_child(_legs)
	for at: Vector3 in data.get("more_props", []):
		var r2 := MeshInstance3D.new()
		r2.mesh = data["prop"]
		r2.position = at
		add_child(r2)
		more_rotors.append(r2)

func _apply_paint() -> void:
	for mi in [body_mi, lod_mi]:
		mi.set_instance_shader_parameter("paint1", color1)
		mi.set_instance_shader_parameter("paint2", color2)
		mi.set_instance_shader_parameter("dirt", randf_range(0.0, 0.35))
		mi.set_instance_shader_parameter("burnt", 0.0)
		if spec.has("design"):
			mi.set_instance_shader_parameter("metallic_paint", {"gloss": 0.05, "metallic": 0.45, "matte": -1.0, "chrome": 1.0}[String(spec["design"]["finish"])])
		elif spec.has("atl"):
			mi.set_instance_shader_parameter("metallic_paint", AtelierBuild.FINISH[String(spec["finish"])])
	for wn in wheel_nodes:
		(wn.get_child(0) as MeshInstance3D).set_instance_shader_parameter("paint1", Color(0.6, 0.6, 0.62))

func set_colors(c1: Color, c2: Color) -> void:
	color1 = c1
	color2 = c2
	_apply_paint()
	if rig != null:
		rig.paint(c1, c2)

func set_mode(m: int) -> void:
	mode = m
	_idle_t = 0.0
	if m != Mode.DRIVEN:
		reverse_request = false
	_apply_lod_range(m == Mode.PARKED)
	if m != Mode.DRIVEN:
		_rest_body()
	match m:
		Mode.PARKED:
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
		Mode.TRAFFIC:
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			freeze = true
		Mode.DRIVEN, Mode.WRECK:
			freeze = false
			sleeping = false

## Parked vehicles switch to the single-surface LOD model (body + static wheels, 1 draw call
## instead of ~8) much closer to the camera, since nothing on them moves.
func _apply_lod_range(parked: bool) -> void:
	if body_mi == null or lod_mi == null or not lod_mi.visible or kind == "plane":
		return
	var near := 38.0 if parked else 70.0
	body_mi.visibility_range_end = near
	lod_mi.visibility_range_begin = near
	for wn in wheel_nodes:
		if wn.get_child_count() > 0:
			(wn.get_child(0) as GeometryInstance3D).visibility_range_end = near + 3.0

func kmh() -> float:
	return absf(speed) * 3.6

func traffic_pose(xf: Transform3D, spd: float, braking: bool, ind: int, near := true) -> void:
	global_transform = xf
	traffic_speed = spd
	speed = spd
	brake = 1.0 if braking else 0.0
	indicator = ind
	if near:
		_spin_wheels(spd, get_physics_process_delta_time())

func _spin_wheels(spd: float, dt: float) -> void:
	for i in wheel_nodes.size():
		var w: Dictionary = wheels[i]
		w["spin"] = float(w["spin"]) + spd / float(w["r"]) * dt
		var wn := wheel_nodes[i]
		var st := steer_smooth * 0.5 if w["steer"] else 0.0
		wn.basis = Basis(Vector3.UP, -st) * Basis(Vector3.RIGHT, -float(w["spin"]))

# ------------------------------------------------------------------ physics
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_contacts.clear()
	for i in state.get_contact_count():
		_contacts.append([state.get_contact_collider_object(i), state.get_contact_collider_id(i), state.get_contact_collider_shape(i),
			state.get_contact_local_position(i), state.get_contact_local_normal(i)])

func _physics_process(delta: float) -> void:
	_blink += delta
	_siren_phase += delta * 2.5
	if mode == Mode.PARKED and not siren_on:
		_snd_timer -= delta
		if _snd_timer <= 0.0:
			_update_lights()
			_update_sounds(delta)
		return
	_update_lights()
	_update_sounds(delta)
	if mode == Mode.TRAFFIC or mode == Mode.PARKED:
		return
	if ai and mode == Mode.DRIVEN and driver == null:
		ai.update(self, delta)
	_handle_impacts(delta)
	if driver == null and ai == null and not npc_driver and kind != "boat" and mode != Mode.PARKED:
		if linear_velocity.length() < 0.25 and angular_velocity.length() < 0.25:
			_idle_t += delta
			if _idle_t > 3.0:
				_idle_t = 0.0
				set_mode(Mode.PARKED)
				return
		else:
			_idle_t = 0.0
	match kind:
		"car", "bike":
			_drive_car(delta)
			if not upgrades.is_empty() or _preview_hex != "-":
				_tuning_fx(delta, throttle)
		"boat":
			VPhys.boat(self, delta)
		"heli":
			VPhys.heli(self, delta)
		"plane":
			_move_gear(delta)
			_drive_car(delta)
			VPhys.plane(self, delta)
	if rotor:
		var on := (driver != null or ai != null) and health > 0.0
		rotor_speed = move_toward(rotor_speed, 28.0 if on else 0.0, delta * (11.0 if on else 3.0))
		if kind == "plane":
			rotor_speed = 30.0 * plane_throttle + (3.0 if on else 0.0)
			rotor.rotate_object_local(Vector3(0, 0, 1), rotor_speed * delta)
			for r2 in more_rotors:
				r2.rotate_object_local(Vector3(0, 0, -1), rotor_speed * delta)
		else:
			rotor.rotate_object_local(Vector3.UP, rotor_speed * delta)
		if tail_rotor:
			tail_rotor.rotate_object_local(Vector3.RIGHT, rotor_speed * 2.5 * delta)
	_prev_vel = linear_velocity

func _drive_car(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var xf := global_transform
	var up := xf.basis.y
	var fwd := -xf.basis.z
	var right := xf.basis.x
	speed = linear_velocity.dot(fwd)
	var aspeed := absf(speed)
	var can_drive := mode == Mode.DRIVEN and health > 0.0 and (driver != null or npc_driver or ai != null)
	_update_road(delta, aspeed)
	var pw := _car_water(delta) if kind in ["car", "bike"] else 1.0   # engine power left in deep water
	var thr := throttle if can_drive else 0.0
	if driver != null and tank_l > 0.0 and fuel_l <= 0.0:
		thr = 0.0   # empty tank: the engine has nothing to burn
	# nobody at the wheel: parking brake, never any drive force
	var brk := brake if can_drive else 1.0
	var hb := handbrake if can_drive else true
	# reverse gear only on request: the player holding "brake" at a standstill, or the AI explicitly backing up
	var reverse := false
	if can_drive and (driver != null or reverse_request) and brk > 0.1 and speed < 1.0 and thr < 0.1:
		reverse = true
	var own := not rs.is_empty()
	if own:
		_thr = move_toward(_thr, thr, delta * float(rs["resp"])) if thr > _thr else thr
		thr = _thr
	# steering: speed sensitive
	var max_steer := (0.62 if kind == "car" else 0.5) * lerpf(1.0, 0.28, clampf(aspeed / 42.0, 0.0, 1.0)) * (float(rs["steer"]) if own else 1.0)
	steer_smooth = move_toward(steer_smooth, steer * max_steer, delta * 2.5)
	var n := wheels.size()
	var driven := 0
	for w in wheels:
		if w["drive"]:
			driven += 1
	driven = maxi(driven, 1)
	var drive_force := 0.0
	var pm := cheat_speed if driver != null else 1.0
	if pw < 1.0:
		thr *= pw
		if pw <= 0.0:
			reverse = false
	if reverse:
		drive_force = -power * pm * 0.55 * brk * clampf(1.0 - aspeed / 9.0, 0.0, 1.0)
	elif thr > 0.0:
		var ratio := clampf(aspeed / (top_ms * pm), 0.0, 1.2)
		drive_force = power * pm * thr * clampf(1.0 - pow(ratio, 3.0), 0.0, 1.0) * (1.0 + 0.6 * clampf(1.0 - aspeed / 8.0, 0.0, 1.0))
	var load_sum := 0.0
	if own:
		drive_force = _own_engine(delta, drive_force, thr, aspeed, pm)
		for q in wheels:
			if q["drive"]:
				load_sum += float(q["load"])
	var bl := clampi(int(upgrades.get("brakes", 0)), 0, 3)
	var brake_force := (0.0 if reverse else brk) * mass * 9.0 * brake_mult * float(BRAKE_MULT[bl]) / n
	var grounded := 0
	var m_wheel := mass / n
	for i in n:
		var w: Dictionary = wheels[i]
		var mount: Vector3 = xf * (w["mount"] as Vector3)
		var r: float = w["r"]
		var ray_len := rest_len + r
		if gear_k < 1.0:
			ray_len *= gear_k
			if gear_k < 0.35:
				w["ground"] = false
				w["comp"] = 0.0
				continue
		_query.from = mount + up * 0.1
		_query.to = mount - up * ray_len
		var hit := space.intersect_ray(_query)
		var wn := wheel_nodes[i]
		if hit.is_empty():
			w["ground"] = false
			w["comp"] = 0.0
			wn.position.y = (w["mount"] as Vector3).y - rest_len
			w["spin"] = float(w["spin"]) + (drive_force / driven * 0.0005 if w["drive"] else 0.0)
			continue
		grounded += 1
		w["ground"] = true
		var dist: float = (hit["position"] as Vector3).distance_to(mount + up * 0.1) - 0.1
		var comp := clampf((ray_len - dist) / rest_len, 0.0, 1.5)
		var comp_v := (comp - float(w["prev_comp"])) * rest_len / delta
		w["prev_comp"] = comp
		w["comp"] = comp
		var fz := maxf(0.0, (spring_pre + spring_k * (comp - 0.5) * rest_len if spring_pre > 0.0 else spring_k * comp * rest_len) + damper * comp_v)
		fz = minf(fz, mass * 9.81 * 3.0)
		w["load"] = fz
		var contact: Vector3 = hit["position"]
		var nrm: Vector3 = hit["normal"]
		w["nrm"] = nrm
		var offset := contact - global_position
		apply_force(nrm * fz, offset)
		# tyre frame
		var steer_a := steer_smooth if w["steer"] else 0.0
		if kind == "plane":
			steer_a = steer * 0.4 if w["steer"] else 0.0
		var wf := fwd.rotated(up, -steer_a)
		wf = (wf - nrm * wf.dot(nrm)).normalized()
		var ws := nrm.cross(wf).normalized()  # points right-ish? (up x fwd = left) -> invert below
		ws = -ws
		var pv := linear_velocity + angular_velocity.cross(offset)
		var v_long := pv.dot(wf)
		var v_lat := pv.dot(ws)
		var mu := grip * road_k * (0.9 if kind == "car" else 1.0) * loose
		if hb and not w["steer"]:
			mu *= 0.38
		if kind == "plane":
			mu = 0.6
		if own:
			mu *= float(rs["front"] if w["steer"] else rs["rear"]) * (float(rs["corner"]) if absf(v_lat) > 0.3 else 1.0)
		var f_lat := clampf(-v_lat * m_wheel * 28.0, -mu * fz, mu * fz)
		var f_long := 0.0
		if w["drive"]:
			var share := 1.0 / driven
			if own:
				if driven == 4:
					share = (float(rs["pfront"]) if w["steer"] else 1.0 - float(rs["pfront"])) * 0.5
				if load_sum > 0.0:
					share = lerpf(share, float(w["load"]) / load_sum, 0.35 + 0.65 * float(rs["diff"]))
			var df := drive_force * share
			if own:      # traction control keeps the wheels from spinning; without it they do
				df = signf(df) * minf(absf(df), mu * fz * lerpf(3.0, 0.98, float(rs["tc"])))
			f_long += df
		if brake_force > 0.0 or (hb and not w["steer"]):
			var bf := brake_force * (1.0 if not own else 2.0 * (float(rs["bbal"]) if w["steer"] else 1.0 - float(rs["bbal"]))) + (m_wheel * 12.0 if hb and not w["steer"] else 0.0)
			var stop_f := absf(v_long) * m_wheel / delta
			f_long -= signf(v_long) * minf(bf, stop_f)
		f_long -= v_long * m_wheel * 0.02   # rolling resistance
		var lim := mu * fz * 1.05
		if brake_force > 0.0 and road_k < 1.0:
			lim *= lerpf(1.0, road_k, 0.6)      # locked wheels slide on snow and on wet asphalt
		if brake_force > 0.0 and bl > 0:
			lim *= float(BRAKE_GRIP[bl])   # sports brakes and tyres: the car stops in a much shorter distance
		if own:
			if brake_force > 0.0:
				lim *= float(rs["brake_c"])
				if not bool(rs["abs"]) and aspeed > 3.0 and brake_force * 1.2 > lim:
					lim *= 0.8          # locked wheels
					f_lat *= 0.25
			elif absf(f_long) > lim * 1.05:
				lim *= lerpf(1.0, 0.78, clampf(absf(f_long) / maxf(lim, 1.0) - 1.05, 0.0, 1.0))   # spinning wheels pull less
		var tot := Vector2(f_long, f_lat)
		var slip := 0.0
		if tot.length() > lim and lim > 0.0:
			slip = (tot.length() - lim) / lim
			tot = tot.normalized() * lim
		w["slip"] = clampf(slip + absf(v_lat) * 0.08, 0.0, 2.0)
		apply_force(wf * tot.x + ws * tot.y, offset)
		# visual wheel
		wn.position = Vector3(float(w.get("vx", (w["mount"] as Vector3).x)), (w["mount"] as Vector3).y - (1.0 - comp) * rest_len, (w["mount"] as Vector3).z)
		w["spin"] = float(w["spin"]) + v_long / r * delta
		wn.basis = Basis(Vector3.UP, -steer_a) * Basis(Vector3.RIGHT, -float(w["spin"]))
	# stability assist (cars on the ground, not with the handbrake): turn as the wheels steer, no tighter
	# than the tyres can hold, instead of the tail swinging out as if drifting in a hard low-speed turn
	if kind == "car" and grounded >= 3 and can_drive and not hb and aspeed > 0.8:
		var sz: Vector3 = data.get("size", Vector3(1.8, 1.4, 4.5))
		var wb := maxf(sz.z * 0.6, 0.9)
		var ideal := -speed * tan(steer_smooth) / wb
		var cap := grip * road_k * 9.81 * 0.85 / maxf(aspeed, 1.0)
		ideal = clampf(ideal, -cap, cap)
		var actual := angular_velocity.dot(up)
		var fade := 1.0 - clampf((aspeed - 22.0) / 30.0, 0.0, 0.65)
		var yaw_i := mass * (sz.z * sz.z + sz.x * sz.x) / 12.0
		if own:
			fade = clampf(fade * maxf(float(rs["esc"]), 0.12), 0.0, 1.5)
		apply_torque(up * (ideal - actual) * yaw_i * 5.0 * fade)
		var v_side := linear_velocity.dot(right)
		apply_central_force(-right * v_side * mass * 2.2 * fade)
	# the general damping of the physics world (0.1) used to stop a small hatchback at 110 km/h instead of the
	# 155 in its papers: with the throttle open it is taken back, so cars really get near their top speed
	if thr > 0.0 and not reverse and grounded > 0 and (driver is Player or ai is VehicleAI and (ai as VehicleAI).racer) and kind in ["car", "bike"] and aspeed < top_ms * pm:
		apply_central_force(linear_velocity * mass * 0.1 * thr)
	# aerodynamics
	var drag := power * pm * 0.3 / (top_ms * top_ms * pm * pm)
	apply_central_force(-linear_velocity * linear_velocity.length() * drag * 0.5)
	if kind == "car":
		_update_sway(delta, grounded)
	if downforce > 0.0 and grounded > 0:
		apply_central_force(-up * aspeed * aspeed * downforce * 0.8)
	# anti-roll / bike balance
	if kind == "bike":
		var tricks_in_air := _bike_tricks(delta, grounded, fwd, right, up, aspeed, thr, brk)
		# in the air steering spins the bike instead of leaning it into a turn
		var target_roll := -steer_smooth * clampf(aspeed / 12.0, 0.0, 1.0) * 1.1 if grounded > 0 else 0.0
		var roll := asin(clampf(right.dot(Vector3.UP), -1.0, 1.0))
		var roll_rate := angular_velocity.dot(fwd)
		var k := mass * 30.0
		if not (grounded == 0 and absf(air_roll) > 0.05):
			apply_torque(fwd * ((roll - target_roll) * k - roll_rate * mass * 6.0))
		if grounded == 0 and not tricks_in_air:
			apply_torque(-angular_velocity * mass * 0.5)
	else:
		if grounded == 0:
			apply_torque(-angular_velocity * mass * 0.3)
		# keep cars from rolling over too easily
		var roll2 := right.dot(Vector3.UP)
		apply_torque(fwd * roll2 * mass * 4.0)
	# engine model (for sound / HUD)
	var gear_count := 6
	var gs := clampf(aspeed / top_ms, 0.0, 1.0) * gear_count
	gear = clampi(int(gs) + 1, 1, gear_count)
	var frac := gs - floorf(gs)
	rpm = lerpf(rpm, (0.25 + 0.7 * frac) if aspeed > 0.5 else (0.18 + 0.4 * thr), clampf(delta * 8.0, 0.0, 1.0))
	if own:
		var gc := RaceSetup.gear_curve(rs, aspeed, top_ms)
		gear = _g
		rpm = lerpf(rpm, 0.2 + 0.78 * float(gc[1]) if aspeed > 0.5 else 0.18 + 0.5 * thr, clampf(delta * 10.0, 0.0, 1.0))
	if reverse:
		gear = -1
	# self-righting when stuck upside down
	if up.y < 0.3 and aspeed < 2.0:
		_flip_timer += delta
		if _flip_timer > 3.0:
			_flip_timer = 0.0
			var y := global_rotation.y
			global_transform = Transform3D(Basis(Vector3.UP, y), global_position + Vector3(0, 1.5, 0))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		_flip_timer = 0.0
	# fuel: every car has its own tank; the player's driving burns it
	if driver != null and tank_l > 0.0:
		if thr > 0.0 and fuel_l > 0.0:
			fuel_l = maxf(0.0, fuel_l - tank_l * thr * delta * 0.00035 * fuel_use)
		Game.fuel = fuel_frac()
		if fuel_l <= 0.0 and not _empty_warned:
			_empty_warned = true
			Game.notify.emit("Бензин закончился! Дотолкайте машину до заправки или вызовите механика.", 4.0)
		elif fuel_l > 0.5:
			_empty_warned = false

## what the engine of an own car gives now: its torque in this gear, the pause of a gear change, heat - and the
## experimental "Impulse", which takes the car to 100 km/h in 50 ms by itself (the tyres could never do that)
func _own_engine(delta: float, force: float, thr: float, aspeed: float, pm: float) -> float:
	var gc := RaceSetup.gear_curve(rs, aspeed, top_ms * pm)
	if int(gc[0]) > _g:
		_g = int(gc[0])
		if thr > 0.3 and aspeed > 1.0:
			_gap = float(rs["gap"])
	elif int(gc[0]) < _g and int(RaceSetup.gear_curve(rs, aspeed * 1.09 + 0.5, top_ms * pm)[0]) < _g:
		_g = int(gc[0])          # (changes down later than it changed up: no hunting between two gears)
	_gap = maxf(_gap - delta, 0.0)
	if bool(rs["x"]) and driver is Player and throttle > 0.6 and fuel_l > 0.0 and speed > -1.0 and not handbrake:
		_impulse(delta, throttle)
	if force <= 0.0:
		return force
	force *= float(gc[2]) * (0.15 if _gap > 0.0 else 1.0)
	var heat := thr * (0.4 + 0.6 * float(gc[1])) * float(rs["heat"]) * 0.018 - 0.011 * (0.4 + aspeed / 45.0)
	eng_t = clampf(eng_t + heat * delta, 0.2, 1.25)
	if eng_t > 1.0:
		force *= 0.7
		if not _hot_said and driver is Player:
			_hot_said = true
			Game.notify.emit("Двигатель перегрелся: мощность упала. Сбавьте или улучшите охлаждение.", 4.0)
	elif eng_t < 0.85:
		_hot_said = false
	return force

func _impulse(delta: float, thr: float) -> void:
	var on_ground := 0
	for w in wheels:
		if w["ground"]:
			on_ground += 1
	if on_ground < 3:
		return
	var up := global_transform.basis.y
	var dir := -global_transform.basis.z
	var v := maxf(speed, 0.0)
	var add := 0.0
	if v < 27.78:
		add = minf(27.9 / 0.05 * delta, 27.9 - v)
		angular_velocity *= 0.15           # the car stays straight while it is thrown forward
	else:
		add = 42.0 * thr * delta * clampf(1.0 - pow(v / maxf(top_ms, 1.0), 2.0), 0.0, 1.0)
	# never into something it could not even see coming
	var nose := global_position + up * 0.6 + dir * (float((data["size"] as Vector3).z) * 0.5)
	var ahead := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(nose, nose + dir * maxf(v * 0.25, 7.0), Layers.WORLD | Layers.VEHICLE, [get_rid()]))
	if not ahead.is_empty() and (ahead["normal"] as Vector3).y < 0.5:
		return
	linear_velocity += dir * add

# ------------------------------------------------------------------ aeroplanes: undercarriage and flaps
func has_gear() -> bool:
	return kind == "plane" and _legs != null and not wheels.is_empty()

func on_wheels() -> bool:
	return wheels.any(func(w: Dictionary) -> bool: return bool(w["ground"]))

func airborne() -> bool:
	return not wheels.is_empty() and not on_wheels()

## "" or why it does not move
func toggle_gear() -> String:
	if not has_gear():
		return "У этого самолёта шасси не убирается."
	if gear_down and on_wheels():
		return "Шасси убирают только в воздухе."
	gear_down = not gear_down
	Audio.play_at("car_door", global_position, -4.0, 0.6)
	return ""

func _move_gear(delta: float) -> void:
	if not has_gear():
		return
	if not gear_down and (driver == null and ai == null or health <= 0.0):
		gear_down = true              # (nobody aboard: it stands on its wheels again)
	var was := gear_k
	gear_k = move_toward(gear_k, 1.0 if gear_down else 0.0, delta / 1.6)
	if was == gear_k:
		return
	_legs.visible = gear_k > 0.04
	_legs.scale = Vector3(1.0, maxf(gear_k, 0.05), 1.0)
	_legs.position.y = (1.0 - gear_k) * 1.0
	for i in wheel_nodes.size():
		wheel_nodes[i].visible = gear_k > 0.12
		if gear_k < 1.0:
			wheel_nodes[i].position.y = (wheels[i]["mount"] as Vector3).y - rest_len * gear_k + (1.0 - gear_k) * 0.35

# ------------------------------------------------------------------ two-wheeler tricks
func is_bicycle() -> bool:
	return String(spec.get("cls", "")) == "bicycle"

## pitch of the bike relative to the ground under the rear wheel (+ = nose up), radians
func bike_pitch() -> float:
	var fwd := -global_basis.z
	var gn := Vector3.UP
	for w in wheels:
		if not w["steer"] and w["ground"] and w.has("nrm"):
			gn = w["nrm"]
	return asin(clampf(fwd.dot(gn), -1.0, 1.0))

## wheel contact of a two-wheeler: [front on ground, rear on ground]
func bike_contact() -> Array:
	var f := false
	var r := false
	for w in wheels:
		if w["steer"]:
			f = f or bool(w["ground"])
		else:
			r = r or bool(w["ground"])
	return [f, r]

## Arcade rider control: wheelie / stoppie on the ground, flips, spins and barrel rolls in the air,
## bunny hop on bicycles. Works on the body's angular velocity, so it behaves the same for every bike.
## Returns true while the rider is actively rotating the bike in the air.
func _bike_tricks(delta: float, grounded: int, fwd: Vector3, right: Vector3, up: Vector3, aspeed: float, thr: float, brk: float) -> bool:
	if driver == null or health <= 0.0:
		air_time = 0.0
		return false
	var bicycle := is_bicycle()
	_hop_cd = maxf(_hop_cd - delta, 0.0)
	if hop:
		hop = false
		if grounded == wheels.size() and _hop_cd <= 0.0:
			_hop_cd = 0.7
			linear_velocity += Vector3.UP * (4.6 if bicycle else 3.0)
	var pitch_rate := angular_velocity.dot(right)
	if grounded == 0:
		air_time += delta
		if air_time < 0.1:
			return false
		var k := clampf(delta * 6.0, 0.0, 1.0)
		var k2 := clampf(delta * 4.0, 0.0, 1.0)
		if absf(lean) > 0.05:
			angular_velocity += right * (lean * (7.0 if bicycle else 5.4) - pitch_rate) * k
		else:
			# released: the flip stops, and a nearly upright bike settles towards level for the landing
			var lvl := clampf(-asin(clampf(fwd.y, -1.0, 1.0)) * 1.5, -1.5, 1.5) if up.y > 0.6 else 0.0
			angular_velocity += right * (lvl - pitch_rate) * k2
		var yaw_rate := angular_velocity.dot(up)
		if absf(steer) > 0.05 and air_time > 0.15:
			angular_velocity += up * (-steer * 5.6 - yaw_rate) * k
		else:
			angular_velocity += up * (-yaw_rate) * k2
		if absf(air_roll) > 0.05:
			angular_velocity += fwd * (air_roll * 5.0 - angular_velocity.dot(fwd)) * k
		return true
	air_time = 0.0
	var c := bike_contact()
	var front_g: bool = c[0]
	var rear_g: bool = c[1]
	var pitch := bike_pitch()
	var kk := clampf(delta * 9.0, 0.0, 1.0)
	if lean > 0.05 and rear_g and speed > (1.0 if bicycle else 1.8):
		# wheelie: lean back; more throttle (pedalling) lifts the front higher
		var target := lean * (0.32 + 0.32 * thr)
		angular_velocity += right * (clampf((target - pitch) * 4.5, -2.5, 3.0) - pitch_rate) * kk
		if not front_g:
			# no front grip on one wheel: steer by leaning, as tightly as the speed allows (it used to spin at
			# the same rate at walking pace, and the rear wheel slid out sideways)
			var yr := -steer * clampf(absf(speed) / 6.0, 0.12, 0.7)
			angular_velocity += Vector3.UP * (yr - angular_velocity.dot(Vector3.UP)) * clampf(delta * 4.0, 0.0, 1.0)
			var flat_r := Vector3(right.x, 0.0, right.z).normalized()
			linear_velocity -= flat_r * linear_velocity.dot(flat_r) * clampf(delta * 5.0, 0.0, 1.0)
	elif lean < -0.05 and front_g and brk > 0.25 and speed > 3.0:
		# stoppie: lean forward while braking hard lifts the rear wheel
		var target2 := lean * (0.22 + 0.18 * brk)
		angular_velocity += right * (clampf((target2 - pitch) * 4.5, -3.0, 2.5) - pitch_rate) * kk
	elif (not front_g or not rear_g) and absf(pitch) > 0.06:
		# trick released: let the raised wheel come down softly
		angular_velocity += right * (clampf(-pitch * 3.0, -2.0, 2.0) - pitch_rate) * clampf(delta * 5.0, 0.0, 1.0)
	return false

# ------------------------------------------------------------------ damage
func _handle_impacts(delta: float) -> void:
	_deform_cd = maxf(0.0, _deform_cd - delta)
	var dv := (linear_velocity - _prev_vel).length()
	for c in _contacts:
		var oid: int = c[1]
		if streamer and streamer.is_prop_body(oid):
			if _prev_vel.length() > 4.0:
				var t := streamer.break_prop(oid, int(c[2]), _prev_vel * 0.5)
				if t != "" and t.trim_suffix("_tall") in PropLib.BREAKABLE:
					linear_velocity = _prev_vel * 0.88
					angular_velocity *= 0.5
					dv = 0.0
		else:
			# the collider may have been freed since the contact was recorded (streamed-out district, removed car)
			var other := instance_from_id(oid) as Vehicle
			if other == null:
				continue
			if other.mode == Mode.TRAFFIC or other.mode == Mode.PARKED:
				other.knock(_prev_vel * 0.6, self)
	if dv > 5.0 and not _contacts.is_empty() and kind == "bike" and global_basis.y.y > 0.7 and (_contacts[0][4] as Vector3).y > 0.6:
		# a two-wheeler landing upright after a jump (the suspension bottoms out): no crash damage
		# unless the drop is huge; landing on the side / the head still counts in full
		if dv < 16.0:
			return
		dv = 5.0 + (dv - 16.0) * 0.4
	if dv > 5.0 and not _contacts.is_empty():
		# one crash, however fast, takes at most 60 % of the health: a car survives a big hit and
		# burns out after the next one instead of blowing up on the first touch at 400 km/h
		var amount := minf((dv - 4.0) * 22.0 / armor, max_health * 0.6)
		damage(amount, "crash")
		var c0: Array = _contacts[0]
		var local_p: Vector3 = to_local(c0[3])
		if _deform_cd <= 0.0:
			_deform_cd = 0.15
			_deform(local_p, clampf((dv - 4.0) * 0.035, 0.02, 0.35))
		Audio.play_at("crash_heavy" if dv > 12.0 else "crash_light", global_position, clampf(dv - 12.0, -8.0, 4.0), randf_range(0.9, 1.1))
		if dv > 9.0 and randf() < 0.3:
			Audio.play_at("glass_break", global_position, -4.0)
		if driver != null and driver.has_method("on_vehicle_impact"):
			driver.on_vehicle_impact(dv)

## a traffic/parked car got hit: becomes a physics wreck and keeps the momentum
func knock(impulse: Vector3, by: Vehicle) -> void:
	if mode == Mode.TRAFFIC or mode == Mode.PARKED:
		set_mode(Mode.WRECK)
		apply_central_impulse(impulse * by.mass * 0.35 / maxf(mass, 1.0) * mass * 0.5)
		npc_driver = false
		if by and by.driver != null:
			last_hit_by_player = Time.get_ticks_msec() / 1000.0
		damage(80.0, "crash")
		get_tree().call_group("traffic_manager", "on_car_knocked", self)
		# no longer driven by the traffic system: the spawner cleans it up once the player is far away
		# (knocked traffic cars used to stay in the world for ever and pile up in chases)
		if GameWorld.instance and GameWorld.instance.spawner:
			GameWorld.instance.spawner.track_loose(self)
			set_meta("hit_at", GameWorld.instance.spawner._clock)

## Cars and bikes in deep water (the sea, the river): the water brakes them hard, the engine fills
## with water and fades out, then stalls for good (until the vehicle is repaired); the body floats for
## a little while and then sinks to the bottom. Bicycles can't be pedalled in deep water either.
## Returns the share of engine power left (0..1).
func _car_water(delta: float) -> float:
	var gp := global_position
	var gw := GameWorld.instance
	var ground := gw.gen.height_at(gp.x, gp.z) if gw != null and gw.gen != null else 99.0
	var wh := VPhys.water_height(gp.x, gp.z) if ground < 0.25 else -1e6
	water_depth = maxf(0.0, wh - gp.y)
	in_water = water_depth > 0.12
	var bicycle := String(spec.get("cls", "")) == "bicycle"
	if not in_water:
		_under_t = 0.0
		_flood = maxf(0.0, _flood - delta * 0.05)
		_cabin_water = maxf(0.0, _cabin_water - delta * 0.02)
		return 0.0 if flooded else 1.0
	var roof := maxf(float(data["center_y"]) * 2.0, 0.9)
	var sub := clampf(water_depth / roof, 0.0, 1.0)
	# drag: very strong at speed (hitting water at 300 km/h is like hitting a wall of foam),
	# written so that one step can never reverse the velocity
	var v := linear_velocity
	var hv := Vector3(v.x, 0.0, v.z)
	var kh := minf(sub * (1.2 + 0.03 * hv.length()) * delta, 0.8)
	var kv := minf(sub * (2.5 + 0.03 * absf(v.y)) * delta, 0.8)
	apply_central_force(-(hv * kh + Vector3(0.0, v.y * kv, 0.0)) * mass / delta)
	apply_torque(-angular_velocity * mass * 2.0 * sub)
	# buoyancy: a closed car floats, then fills with water and sinks slowly
	_cabin_water = minf(1.0, _cabin_water + delta * (0.03 + 0.05 * sub) * (1.0 if sub > 0.25 else 0.0))
	var buoy := lerpf(1.2, 0.3, _cabin_water) if kind == "car" else 0.25
	apply_central_force(Vector3.UP * mass * 9.81 * buoy * sub)
	# the engine: wading is fine, water at the air intake floods it
	var intake := 0.45 if kind == "bike" else 0.6
	var power_left := 1.0 - 0.5 * clampf(water_depth / intake, 0.0, 1.0)
	if bicycle:
		return power_left * (1.0 - clampf((water_depth - 0.5) / 0.4, 0.0, 1.0))
	if water_depth > intake and not flooded:
		_flood += delta * (0.2 + 0.25 * clampf(water_depth - intake, 0.0, 1.0))
		if _flood >= 1.0:
			_flood = 1.0
			flooded = true
			throttle = 0.0
			if driver != null and driver.is_in_group("player") and gw != null and gw.hud != null:
				gw.hud.notify("Двигатель захлебнулся водой — машина заглохла. Нужен ремонт.", 5.0, Color(1.0, 0.7, 0.4))
	elif water_depth < intake * 0.7:
		_flood = maxf(0.0, _flood - delta * 0.1)
	# the driver can't stay in a car that is completely under water
	if driver != null and driver.is_in_group("player") and water_depth > roof + 0.2:
		_under_t += delta
		if _under_t > 6.0 and driver.has_method("exit_vehicle"):
			_under_t = 0.0
			driver.exit_vehicle(true)
	else:
		_under_t = 0.0
	if flooded:
		return 0.0
	return power_left * (1.0 - _flood * 0.85)

func fuel_frac() -> float:
	return clampf(fuel_l / tank_l, 0.0, 1.0) if tank_l > 0.0 else 1.0

func refuel_full() -> void:
	fuel_l = tank_l
	_empty_warned = false

func damage(amount: float, _source := "") -> void:
	if health <= 0.0 or net_driven:      # (the game of whoever drives it knows what it takes)
		return
	if cheat_god and driver != null:
		return
	if driver is Player:      # a good driver (pilot) saves the machine
		amount *= 1.0 - (0.04 * Progress.skill_level("drive") if kind in ["car", "bike"] else 0.06 * Progress.skill_level("pilot"))
	if _source == "crash" and driver == null and String(get_meta("mission", "")) == "city" and Time.get_ticks_msec() / 1000.0 - last_hit_by_player > 4.0:
		# the car of an accident scene that a patrol car or the traffic brushes against does not blow up
		amount = clampf(amount, 0.0, maxf(0.0, health - max_health * 0.2))
	health -= amount
	if health < max_health * 0.35 and smoke == null:
		smoke = _particles(Color(0.25, 0.25, 0.25, 0.5), 2.0, 0.6)
	if health < max_health * 0.15 and fire == null:
		fire = _particles(Color(1.0, 0.45, 0.1, 0.9), 0.6, 0.35, true)
	if health <= 0.0:
		_explode()

func _particles(c: Color, life: float, size: float, emissive := false) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 24
	g.lifetime = life
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.5
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emissive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.albedo_color = c
	m.vertex_color_use_as_albedo = false
	q.material = m
	g.draw_pass_1 = q
	var sz: Vector3 = data["size"]
	g.position = Vector3(0, float(data["center_y"]) + sz.y * 0.4, -sz.z * 0.35)
	add_child(g)
	return g

func _explode() -> void:
	health = 0.0
	npc_driver = false
	if mode != Mode.DRIVEN:
		set_mode(Mode.WRECK)
	for mi in [body_mi, lod_mi]:
		mi.set_instance_shader_parameter("burnt", 1.0)
	body_mi.set_instance_shader_parameter("broken", 1.0)
	Audio.play_at("explosion", global_position, 6.0, 1.0, 400.0)
	if kind == "heli" or kind == "plane":
		linear_velocity.y = minf(linear_velocity.y, 0.0)      # shot down while climbing: it falls, it is not thrown over the hill
		apply_central_impulse(Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * mass)
	else:
		apply_central_impulse(Vector3(randf_range(-1, 1), 6.0, randf_range(-1, 1)) * mass)
	Effects.explosion(get_tree(), global_position + Vector3(0, 1, 0))
	get_tree().call_group("damageable", "on_explosion", global_position, 9.0, self)
	destroyed.emit(self)
	if fire == null:
		fire = _particles(Color(1.0, 0.45, 0.1, 0.9), 0.6, 0.4, true)
	get_tree().create_timer(18.0).timeout.connect(func() -> void:
		if is_instance_valid(fire):
			fire.emitting = false)

func repair() -> void:
	health = max_health
	flooded = false
	_flood = 0.0
	_cabin_water = 0.0
	if smoke:
		smoke.queue_free(); smoke = null
	if fire:
		fire.queue_free(); fire = null
	for mi in [body_mi, lod_mi]:
		mi.set_instance_shader_parameter("burnt", 0.0)
		mi.set_instance_shader_parameter("dirt", 0.0)
	body_mi.mesh = data["body"]
	_deform_mesh = null

## dents the body mesh around a local point (copy-on-write mesh)
func _deform(local_p: Vector3, depth: float) -> void:
	if cheat_god and driver != null:
		return
	if _deform_mesh == null:
		_deform_mesh = (data["body"] as ArrayMesh).duplicate(true)
		body_mi.mesh = _deform_mesh
	var arrays := _deform_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var center := Vector3(0, float(data["center_y"]), 0)
	var dir := (center - local_p)
	dir.y *= 0.3
	dir = dir.normalized()
	var radius := 0.9
	var changed := false
	for i in verts.size():
		var d := verts[i].distance_to(local_p)
		if d < radius:
			var f := (1.0 - d / radius)
			verts[i] += dir * depth * f * f + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * depth * 0.15 * f
			changed = true
	if not changed:
		return
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mats := []
	for s in _deform_mesh.get_surface_count():
		mats.append(_deform_mesh.surface_get_material(s))
	var others := []
	for s in range(1, _deform_mesh.get_surface_count()):
		others.append(_deform_mesh.surface_get_arrays(s))
	_deform_mesh.clear_surfaces()
	_deform_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for o in others:
		_deform_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	for s in mats.size():
		_deform_mesh.surface_set_material(s, mats[s])
	if depth > 0.15 and local_p.z < 0.0:
		body_mi.set_instance_shader_parameter("broken", 1.0)

# ------------------------------------------------------------------ lights & sounds
func lights_auto() -> bool:
	return Game.is_night() or Game.weather in ["rain", "heavy_rain", "storm", "fog"]

func _update_lights() -> void:
	var head := 0.0
	if mode == Mode.DRIVEN or mode == Mode.TRAFFIC:
		if headlights_manual == -1:
			head = 1.0 if lights_auto() and (npc_driver or driver != null) else 0.0
		else:
			head = float(headlights_manual)
	if health <= 0.0:
		head = 0.0
	head_on = head > 0.5
	var blink := 1.0 if fmod(_blink, 0.7) < 0.35 else 0.0
	var il := blink if indicator == -1 or indicator == 2 else 0.0
	var ir := blink if indicator == 1 or indicator == 2 else 0.0
	var br := 1.0 if brake > 0.1 and speed > -0.5 and mode != Mode.PARKED else 0.0
	var rv := 1.0 if gear == -1 and mode == Mode.DRIVEN else 0.0
	var key := Vector4i(int(head * 10.0) + int(br) * 100 + int(rv) * 1000, int(il) + int(ir) * 2, int(siren_on), 0)
	if key != _light_key:
		_light_key = key
		body_mi.set_instance_shader_parameter("headlights", head)
		body_mi.set_instance_shader_parameter("brake", br)
		body_mi.set_instance_shader_parameter("reverse", rv)
		body_mi.set_instance_shader_parameter("ind_l", il)
		body_mi.set_instance_shader_parameter("ind_r", ir)
		body_mi.set_instance_shader_parameter("siren", 1.0 if siren_on else 0.0)
	if siren_on:
		body_mi.set_instance_shader_parameter("siren_phase", _siren_phase)
	_headlight_beams(head > 0.5)
	if kind == "bike" and not _beams.is_empty():
		# on the back wheel (or the front) the lamp keeps lighting the road, not the sky
		var p := bike_pitch()
		for b in _beams:
			b.rotation.x = -0.06 - p

var _beams: Array[SpotLight3D] = []
var _light_key := Vector4i(-1, -1, -1, -1)
var _interior_view := false
## first-person view from the driver's seat: draw the inside of the body (see VehicleCatalog.paint_mat_inside)
func set_interior_view(on: bool) -> void:
	if on == _interior_view or body_mi == null or body_mi.mesh == null:
		return
	_interior_view = on
	var m := body_mi.mesh
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		var over: Material = null
		# compare by kind: a dented car carries deep copies of the materials
		if on and mat is ShaderMaterial and (mat as ShaderMaterial).shader == VehicleCatalog.paint_mat().shader:
			over = VehicleCatalog.paint_mat_inside()
		elif on and mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			over = VehicleCatalog.glass_mat_inside()
		body_mi.set_surface_override_material(i, over)
	if not on:
		_glass_override()

func has_real_beams() -> bool:
	return not _beams.is_empty()

func _headlight_beams(on: bool) -> void:
	# real spot lights only for the player's car / nearby police (cheap emissive otherwise)
	var want := on and (driver != null or (siren_on and _near_camera(60.0))) and Settings.street_light_count() > 0
	if want and _beams.is_empty():
		var sz: Vector3 = data["size"]
		for sd: float in ([-1.0, 1.0] if kind == "car" else [0.0]):
			var s := SpotLight3D.new()
			s.spot_range = 55.0
			s.spot_angle = 40.0
			s.spot_angle_attenuation = 0.55   # fill the cone, not just a narrow bright core
			s.light_energy = 3.4
			s.light_color = Color(1.0, 0.95, 0.85)
			s.shadow_enabled = false
			s.position = Vector3(sd * sz.x * 0.33, float(data.get("head_y", 0.7)), -sz.z * 0.5 - 0.1)
			s.rotation.x = -0.06
			add_child(s)
			_beams.append(s)
	elif not want and not _beams.is_empty():
		for b in _beams:
			b.queue_free()
		_beams.clear()

func _near_camera(d: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(global_position) < d * d

func _update_sounds(delta: float) -> void:
	_snd_timer -= delta
	if _snd_timer <= 0.0:
		_snd_timer = 0.5
		var near := _near_camera(70.0 if driver == null else 1000.0)
		var running := (mode == Mode.DRIVEN or mode == Mode.TRAFFIC) and health > 0.0 and not flooded and (driver != null or npc_driver or ai != null or net_driven)
		if near and running and engine_snd == null:
			engine_snd = Audio.make_emitter(self, String(spec.get("sound", "engine_car")), -6.0 if driver == null else -2.0, 70.0)
			engine_snd.play(randf() * 0.5)
		elif (not near or not running) and engine_snd != null:
			engine_snd.queue_free()
			engine_snd = null
		if siren_on and siren_snd == null and near:
			siren_snd = Audio.make_emitter(self, "siren_wail", 0.0, 200.0)
			siren_snd.play()
		elif (not siren_on or not near) and siren_snd != null:
			siren_snd.queue_free()
			siren_snd = null
		if driver != null and skid_snd == null and kind == "car":
			skid_snd = Audio.make_emitter(self, "skid", -60.0, 60.0)
			skid_snd.play()
		elif driver == null and skid_snd != null:
			skid_snd.queue_free()
			skid_snd = null
	if engine_snd:
		var base := 0.55 if kind != "heli" else 0.9
		var r := rpm if mode == Mode.DRIVEN else clampf(absf(traffic_speed) / 25.0, 0.15, 0.8)
		if kind in ["heli", "plane", "boat"]:
			r = clampf(throttle * 0.6 + 0.3, 0.2, 1.0)
		engine_snd.pitch_scale = (base + r * 1.5) * float(spec.get("pitch", 1.0))
		engine_snd.volume_db = lerpf(-12.0, -2.0, clampf(throttle, 0.0, 1.0)) + (4.0 if driver != null else 0.0)
	if skid_snd:
		var slip := 0.0
		for w in wheels:
			if w["ground"]:
				slip = maxf(slip, float(w["slip"]))
		var target := -40.0 if slip < 0.35 or absf(speed) < 3.0 else lerpf(-14.0, -2.0, clampf(slip - 0.35, 0.0, 1.0))
		skid_snd.volume_db = lerpf(skid_snd.volume_db, target, clampf(delta * 10.0, 0.0, 1.0))

func honk() -> void:
	Audio.play_at("horn_truck" if String(spec.get("cls", "")) in ["truck", "bus"] else "horn", global_position, 2.0)
	get_tree().call_group("peds", "on_horn", global_position)

## seat world transform for the occupant
func seat_transform() -> Transform3D:
	return seat_node.global_transform

func exit_position() -> Vector3:
	var ex: Vector3 = data["exit"]
	return global_transform * ex
