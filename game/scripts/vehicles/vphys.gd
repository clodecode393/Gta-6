class_name VPhys
extends RefCounted
## Boat, helicopter and plane flight/float models (shared Vehicle body).

static var wave_h := 0.5
static var time := 0.0

## must match shaders/water.gdshader
static func water_height(x: float, z: float) -> float:
	var h := 0.0
	h += _w(x, z, Vector2(1.0, 0.3).normalized(), 38.0, 0.55, 5.0)
	h += _w(x, z, Vector2(0.6, 1.0).normalized(), 21.0, 0.30, 4.0)
	h += _w(x, z, Vector2(-0.4, 0.9).normalized(), 11.0, 0.12, 3.0)
	return h * wave_h

static func _w(x: float, z: float, d: Vector2, wl: float, amp: float, spd: float) -> float:
	var k := TAU / wl
	return sin(k * (d.x * x + d.y * z - spd * time)) * amp

static func boat(v: Vehicle, delta: float) -> void:
	var xf := v.global_transform
	var sz: Vector3 = v.data["size"]
	var pts := [Vector3(-sz.x * 0.4, -sz.y * 0.35, -sz.z * 0.35), Vector3(sz.x * 0.4, -sz.y * 0.35, -sz.z * 0.35),
		Vector3(-sz.x * 0.4, -sz.y * 0.35, sz.z * 0.4), Vector3(sz.x * 0.4, -sz.y * 0.35, sz.z * 0.4), Vector3(0, -sz.y * 0.4, 0)]
	var n := pts.size()
	var submerged := 0
	var fwd := -xf.basis.z
	for p in pts:
		var wp: Vector3 = xf * (p as Vector3)
		var wh := water_height(wp.x, wp.z)
		var depth := wh - wp.y
		if depth > 0.0:
			submerged += 1
			var off := wp - v.global_position
			var pv := v.linear_velocity + v.angular_velocity.cross(off)
			var f := Vector3.UP * minf(depth, 1.2) * v.mass * 9.81 / n * 2.6 - Vector3(0, pv.y, 0) * v.mass / n * 1.8
			v.apply_force(f, off)
	v.in_water = submerged > 0
	v.speed = v.linear_velocity.dot(fwd)
	if submerged > 0:
		var right := xf.basis.x
		var v_lat := v.linear_velocity.dot(right)
		v.apply_central_force(-right * v_lat * v.mass * 1.6 - fwd * v.speed * absf(v.speed) * v.mass * 0.004)
		# (a long yacht has a hundred times the inertia of a motor boat: rudder and water push it with a long lever)
		var lev := maxf(sz.z * sz.z / 70.0, 1.0)
		v.apply_torque(-v.angular_velocity * v.mass * 1.2 * lev)
		var can := v.health > 0.0 and (v.driver != null or v.ai != null or v.npc_driver)
		var thr := v.throttle - (v.brake * 0.45 if v.speed < 2.0 else v.brake * 0.8) if can else 0.0
		var top := v.top_ms
		var drive := v.power * thr * clampf(1.0 - absf(v.speed) / top, 0.0, 1.0)
		v.apply_force(fwd * drive, xf.basis * Vector3(0, -sz.y * 0.3, sz.z * 0.45))
		var turn := -v.steer * v.mass * clampf(absf(v.speed) / 6.0, 0.15, 1.0) * 2.2 * signf(v.speed if absf(v.speed) > 0.5 else 1.0) * lev / maxf(sqrt(sz.z / 8.4), 1.0) * float(v.spec.get("helm", 1.0))
		v.apply_torque(Vector3.UP * turn)
		# bow lift at speed & lean into turns
		v.apply_torque(xf.basis.x * clampf(v.speed / top, 0.0, 1.0) * v.mass * 0.8)
		v.apply_torque(fwd * v.steer * clampf(v.speed / top, 0.0, 1.0) * v.mass * 0.6)
		v.rpm = clampf(absf(thr), 0.15, 1.0)
	else:
		v.apply_torque(-v.angular_velocity * v.mass * 0.2)

static func heli(v: Vehicle, delta: float) -> void:
	var xf := v.global_transform
	var up := xf.basis.y
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var on := v.health > 0.0 and (v.driver != null or v.ai != null)
	var spool := clampf(v.rotor_speed / 28.0, 0.0, 1.0)
	v.speed = v.linear_velocity.dot(fwd)
	if v.health <= 0.0 or (not on and spool < 0.1):
		return   # a wreck drops like a stone: no lift and no attitude control from a burnt-out rotor
	var collective := 1.0 + v.lift_input * 0.65
	var lift := v.mass * 9.81 * collective * spool
	# lift fades at very high altitude
	lift *= clampf(1.0 - (xf.origin.y - 600.0) / 300.0, 0.2, 1.0)
	v.apply_central_force(up * lift)
	# attitude control (PD): pitch from fwd/back input, roll from roll input, yaw from steer
	var want_pitch := -v.throttle * 0.38 + v.brake * 0.3
	var want_roll := v.roll_input * 0.38 + v.steer * 0.12 * clampf(absf(v.speed) / 20.0, 0.0, 1.0)
	var pitch := asin(clampf(fwd.y, -1.0, 1.0))
	var roll := asin(clampf(-right.y, -1.0, 1.0))
	var k := v.mass * 9.0 * spool
	var c := v.mass * 3.0
	var t_pitch := (want_pitch - pitch) * k - v.angular_velocity.dot(right) * c
	var t_roll := (want_roll - roll) * k - v.angular_velocity.dot(fwd) * c
	var t_yaw := -v.steer * v.mass * 2.2 * spool - v.angular_velocity.dot(up) * c * 0.8
	v.apply_torque(right * t_pitch + fwd * t_roll + up * t_yaw)
	v.apply_central_force(-v.linear_velocity * v.mass * 0.12)
	v.rpm = clampf(0.5 + v.lift_input * 0.3 + v.throttle * 0.2, 0.2, 1.0)

static func plane(v: Vehicle, delta: float) -> void:
	var xf := v.global_transform
	var up := xf.basis.y
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var on := v.health > 0.0 and (v.driver != null or v.ai != null)
	if on:
		v.plane_throttle = clampf(v.plane_throttle + v.lift_input * delta * 0.5, 0.0, 1.0)
	else:
		v.plane_throttle = move_toward(v.plane_throttle, 0.0, delta * 0.3)
	var airspeed := v.linear_velocity.dot(fwd)
	v.speed = airspeed
	v.apply_central_force(fwd * v.power * v.plane_throttle * 1.6)
	var vel := v.linear_velocity
	var spd := vel.length()
	if spd > 1.0:
		var vdir := vel / spd
		var aoa := -asin(clampf(vdir.dot(up), -1.0, 1.0))
		var k := v.mass * 9.81 / (36.0 * 36.0)
		var cl := clampf(0.35 + aoa * 4.0 + v.flaps * 0.14, -0.4, 1.4 + v.flaps * 0.2)      # (flaps: more lift at the same speed…)
		if absf(aoa) > 0.4:
			cl *= 0.4   # stall
		v.apply_central_force(up * k * airspeed * absf(airspeed) * cl)
		v.apply_central_force(-vdir * spd * spd * v.mass * 0.00045 * float(v.spec.get("drag", 1.0)) * (1.0 + v.flaps * 0.45 - (0.12 if v.gear_k < 0.5 else 0.0)))     # (…and more drag)
		# side-slip stability
		v.apply_central_force(-right * vel.dot(right) * v.mass * 0.4)
	var eff := clampf(absf(airspeed) / 30.0, 0.0, 1.5)
	var pitch_in := v.brake - v.throttle   # S = nose up, W = nose down
	var c := v.mass * 1.6
	var t := right * pitch_in * v.mass * 3.2 * eff + fwd * v.steer * v.mass * 4.0 * eff + up * -v.roll_input * v.mass * 1.5 * eff
	v.apply_torque(t - v.angular_velocity * c * (0.6 + eff))
	v.rpm = clampf(0.3 + v.plane_throttle * 0.7, 0.2, 1.0)
	v.throttle = 0.0 if not on else v.throttle
