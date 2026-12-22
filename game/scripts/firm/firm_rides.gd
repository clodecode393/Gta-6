class_name FirmRides
extends RefCounted
## The rides of one park: every one really turns, swings, falls or drives round its track. The player gets on, sees all of
## it from his seat (or from outside, V), and is put down where he got on.

class Ride extends RefCounted:
	var kind := ""
	var title := ""
	var price := 0
	var node: Node3D
	var seats: Array = []           # Node3D
	var cars: Array = []            # of a train or the boats
	var path: Curve3D
	var eye := Vector3(0, 1.1, 0)
	var reach := 8.0
	var exit := Vector3.ZERO
	var at := Vector3.ZERO
	var top := 0.0                  # highest place of a track
	var lift := Vector2.ZERO        # from-to: the chain pulls
	var home := 0.0
	var splash_at := Vector3.ZERO
	var t := 0.0
	var s := 0.0
	var v := 0.0
	var runs := 0                   # rounds done
	var rider: FirmSeat

	func prompt() -> String:
		return "" if rider != null else "Прокатиться: %s%s" % [title, " — $%d" % price if price > 0 else ""]

	func board() -> void:
		var w := GameWorld.instance
		if rider != null or w.player.ride != null or w.player.train_car != null:
			return
		if price > 0 and not Game.spend(price, title):
			w.hud.notify("Не хватает денег")
			return
		var seat: Node3D = seats[0]
		if kind == "wheel":
			# the cabin that is lowest now
			for q: Node3D in seats:
				if q.global_position.y < seat.global_position.y:
					seat = q
		elif kind != "carousel":
			t = 0.0
			s = home
			v = 0.0
			step(0.0)
		runs = 0
		rider = FirmSeat.new()
		rider.begin(self, seat)
		Progress.count("rides")
		w.hud.notify("%s: мышь — смотреть, V — вид со стороны, E — сойти" % title, 4.5)

	## how long one ride lasts for the player
	func length() -> float:
		return {"wheel": 62.0, "carousel": 36.0, "tower": 34.0, "ship": 44.0, "splash": 999.0, "coaster": 999.0}.get(kind, 40.0)

	func step(d: float) -> void:
		t += d
		match kind:
			"wheel":
				node.rotation.z = fposmod(t * TAU / 60.0, TAU)
				for k in seats.size():
					var a := node.rotation.z + TAU * k / seats.size()
					(seats[k].get_parent() as Node3D).position = node.position + Vector3(cos(a), sin(a), 0) * 17.0
					(seats[k] as Node3D).rotation.z = 0.04 * sin(t * 1.3 + k)
			"carousel":
				node.rotation.y = -t * TAU / 9.0
				for k2 in seats.size():
					(seats[k2] as Node3D).position.y = 0.42 + 0.32 * sin(t * 2.4 + k2 * 1.9)
			"tower":
				node.position.y = 1.0 + tower_y(fposmod(t, 34.0))
			"ship":
				var c := fposmod(t, 44.0)
				var amp := 1.25 * smoothstep(1.0, 17.0, c) * (1.0 - smoothstep(30.0, 41.0, c))
				node.rotation.z = amp * sin(c * TAU / 6.6)
			"splash":
				var ln := path.get_baked_length()
				var y := _y(s)
				if d > 0.0:
					var goal := 2.3
					var dn := _y(s + 1.0) - y
					if dn < -0.35:
						goal = 15.0
						v = minf(v + 9.0 * d, goal)
					else:
						v = move_toward(v, goal, (7.0 if y < 1.6 else 3.0) * d)
					if s + v * d >= ln:
						runs += 1
					s = fposmod(s + v * d, ln)
				for k3 in cars.size():
					(cars[k3] as Node3D).transform = FirmRides.on(path, fposmod(s + ln * k3 / cars.size(), ln))
			"coaster":
				var ln2 := path.get_baked_length()
				if d > 0.0:
					_train(d, ln2)
				for k4 in cars.size():
					(cars[k4] as Node3D).transform = FirmRides.on(path, fposmod(s - k4 * 2.35, ln2), true)

	static func tower_y(c: float) -> float:
		if c < 5.0:
			return 0.0
		if c < 17.0:
			return 35.0 * smoothstep(5.0, 17.0, c)
		if c < 20.5:
			return 35.0
		var f := c - 20.5
		if f < 2.45:
			return 35.0 - 0.5 * 9.8 * f * f           # free fall…
		if f < 4.4:
			var g := (f - 2.45) / 1.95                 # …the brakes catch it
			return lerpf(5.6, 3.2, 1.0 - (1.0 - g) * (1.0 - g))
		return 3.2 * (1.0 - smoothstep(4.4, 8.0, f))

	func _y(q: float) -> float:
		return path.sample_baked(fposmod(q, path.get_baked_length())).y

	var _wait := 0.0

	func _train(d: float, ln: float) -> void:
		if _wait > 0.0:
			_wait -= d
			v = 0.0
			return
		var y := _y(s)
		if s >= home - 0.5 and s < lift.x:
			v = move_toward(v, 5.0, 2.5 * d)
		elif s < lift.y and s >= lift.x:
			v = move_toward(v, 6.2, 2.0 * d)
		else:
			# what is left of the height is speed; rails and wind take some of it
			var goal := sqrt(maxf(2.0 * 9.8 * (top + 0.6 - y) * 0.82, 9.0))
			v = move_toward(v, goal, 14.0 * d)
			var left := fposmod(home - s, ln)
			if left < 34.0:
				v = minf(v, sqrt(2.0 * 6.0 * left + 1.0))
		var before := s
		s = fposmod(s + v * d, ln)
		if fposmod(home - before, ln) < ln * 0.5 and absf(before - home) > 0.001 and fposmod(home - s, ln) > ln * 0.5:
			s = home
			_wait = 7.0
			runs += 1

# ------------------------------------------------------------------ all of them
var list: Array = []

func tick(d: float) -> void:
	for r: Ride in list:
		r.step(minf(d, 0.1))
		if r.rider != null:
			r.rider.update(d)

func leave() -> void:
	for r: Ride in list:
		if r.rider != null:
			r.rider.stop()

# ------------------------------------------------------------------ tracks
## a closed smooth curve through the points
static func closed(pts: Array, tight: float) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.4
	var m := pts.size()
	for i in m + 1:
		var a: Vector3 = pts[(i - 1 + m) % m]
		var q: Vector3 = pts[i % m]
		var e: Vector3 = pts[(i + 1) % m]
		var dir := (e - a).normalized()
		c.add_point(q, -dir * q.distance_to(a) * tight, dir * q.distance_to(e) * tight)
	return c

static func where(c: Curve3D, q: Vector3) -> float:
	return c.get_closest_offset(q)

## place on the track, -Z ahead; bank: leaning into the bends
static func on(c: Curve3D, s: float, bank := false) -> Transform3D:
	var ln := c.get_baked_length()
	var a := c.sample_baked(fposmod(s - 0.6, ln))
	var p := c.sample_baked(fposmod(s, ln))
	var e := c.sample_baked(fposmod(s + 0.6, ln))
	var dir := (e - a).normalized()
	var up := Vector3.UP
	if bank:
		var f := c.sample_baked(fposmod(s + 5.0, ln)) - p
		var g := p - c.sample_baked(fposmod(s - 5.0, ln))
		f.y = 0.0
		g.y = 0.0
		var turn := (f.normalized() - g.normalized()) * 1.1
		up = (Vector3.UP + turn.limit_length(0.9)).normalized()
	if absf(dir.dot(up)) > 0.985:
		up = Vector3.BACK
	return Transform3D(Basis.looking_at(dir, up), p)

## the shooting gallery: the better the shot skill, the better the prize
static func shoot(own: bool) -> void:
	var w := GameWorld.instance
	if not own and not Game.spend(5, "Тир"):
		w.hud.notify("Не хватает денег")
		return
	w.player.play_emote("aim", 1.6)
	Audio.play("gun_pistol", -14.0)
	var hits := 0
	for k in 5:
		hits += int(randf() < 0.62)
	Progress.count("tir")
	var t: String = ["Мимо! Ничего, бывает", "Один из пяти: леденец", "Два из пяти: воздушный шар", "Три из пяти: брелок", "Четыре из пяти: мягкий мишка", "Пять из пяти! Огромный медведь"][hits]
	w.hud.notify(t, 3.0, Color(0.5, 1.0, 0.6) if hits >= 3 else Color.WHITE)
	if hits >= 4:
		Progress.add_xp(8, "fun")
