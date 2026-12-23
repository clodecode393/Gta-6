class_name BusRooms
extends ShipDecks
## The saloon of a city bus from inside, in the frame of the vehicle (−Z: forward, the road at y = 0): the driver, seats by
## the windows, rails to hold on to, the doors on the right.

const FY := 0.42
var hw := 1.2
var top := 2.85
var z0 := -5.6
var z1 := 5.7
var doors: Array[float] = []
var stands: Array = []

static func room(size: Vector3, tint: Color) -> BusRooms:
	var r := BusRooms.new("", {})
	r._build(size, tint)
	return r

func _build(size: Vector3, tint: Color) -> void:
	hw = size.x * 0.5 - 0.08
	top = size.y - 0.2
	z0 = -size.z * 0.5 + 0.25
	z1 = size.z * 0.5 - 0.3
	var big := size.z > 9.0
	doors.assign([z0 + 1.9, 0.6, z1 - 2.6] if big else [z0 + 1.7])
	var wall := Color(0.9, 0.91, 0.9)
	kit.flat(Rect2(-hw, z0, hw * 2.0, z1 - z0), FY, Color(0.32, 0.34, 0.37))
	kit.box(Vector3(-hw, top, z0), Vector3(hw, top + 0.08, z1), Color(0.95, 0.95, 0.94))
	kit.glow(Vector3(-0.14, top - 0.02, z0 + 1.6), Vector3(0.14, top, z1 - 0.6), Color(1.0, 0.97, 0.9))
	for sd: float in [-1.0, 1.0]:
		_inv(Vector3(sd * hw, FY, z0), Vector3(sd * (hw + 0.3), top, z1))
		kit.box(Vector3(sd * hw, top - 0.42, z0), Vector3(sd * (hw + 0.07), top, z1), wall, false)
		kit.box(Vector3(sd * (hw - 0.02), top - 0.46, z0 + 1.6), Vector3(sd * (hw - 0.05), top - 0.42, z1), tint, false, "gloss")
		# below the windows, with gaps for the doors on the right
		var z := z0
		for d: float in (doors if sd > 0.0 else []):
			kit.box(Vector3(sd * hw, FY, z), Vector3(sd * (hw + 0.07), 1.2, d - 0.65), wall, false)
			for h: float in [-0.65, 0.0, 0.62]:
				kit.box(Vector3(hw, FY, d + h), Vector3(hw + 0.05, top - 0.42, d + h + 0.05), Color(0.2, 0.21, 0.23), false)
			kit.box(Vector3(hw, FY, d - 0.65), Vector3(hw + 0.05, FY + 0.12, d + 0.65), Color(0.95, 0.8, 0.15), false)
			z = d + 0.65
		kit.box(Vector3(sd * hw, FY, z), Vector3(sd * (hw + 0.07), 1.2, z1), wall, false)
		var q := z0 + 1.2
		while q < z1:
			if sd < 0.0 or doors.all(func(d2: float) -> bool: return absf(d2 - q) > 0.75):
				kit.box(Vector3(sd * hw, 1.2, q), Vector3(sd * (hw + 0.06), top - 0.42, q + 0.1), Color(0.14, 0.15, 0.17), false)
			q += 1.5
	# front and back
	kit.box(Vector3(-hw, FY, z0 - 0.06), Vector3(hw, 1.15, z0), Color(0.2, 0.21, 0.24), false)
	kit.box(Vector3(-hw, top - 0.35, z0 - 0.06), Vector3(hw, top, z0), Color(0.2, 0.21, 0.24), false)
	kit.box(Vector3(-hw, FY, z1), Vector3(hw, 1.5, z1 + 0.06), wall, false)
	kit.box(Vector3(-hw, top - 0.35, z1), Vector3(hw, top, z1 + 0.06), wall, false)
	_inv(Vector3(-hw, FY, z0 - 0.3), Vector3(hw, top, z0))
	_inv(Vector3(-hw, FY, z1), Vector3(hw, top, z1 + 0.3))
	# the driver's place, behind a pane
	kit.box(Vector3(-hw + 0.05, FY, z0 + 0.02), Vector3(-0.1, 1.05, z0 + 0.45), Color(0.18, 0.19, 0.21), false)
	kit.box(Vector3(-hw + 0.3, FY + 0.05, z0 + 0.95), Vector3(-hw + 0.85, FY + 0.5, z0 + 1.4), Color(0.15, 0.16, 0.2), false)
	kit.box(Vector3(-hw + 0.3, FY + 0.45, z0 + 1.32), Vector3(-hw + 0.85, FY + 1.2, z0 + 1.42), Color(0.15, 0.16, 0.2), false)
	kit.box(Vector3(-hw, FY, z0 + 1.55), Vector3(-0.15, 1.3, z0 + 1.6), tint * 0.8, false)
	kit.pane(Vector3(-hw, 1.3, z0 + 1.56), Vector3(-0.15, top - 0.4, z0 + 1.58), Color(0.7, 0.82, 0.88, 0.14), false)
	_inv(Vector3(-hw, FY, z0), Vector3(-0.1, top, z0 + 1.62))
	spots.append({"p": Vector3(-hw + 0.57, FY + 0.02, z0 + 1.18), "yaw": 0.0, "anim": "sit", "role": "crew"})
	act("driver", Vector3(0.3, FY, z0 + 1.7), "Спросить водителя", 0.9)
	# seats: pairs on the left, single ones between the doors on the right
	var cloth := tint.lerp(Color(0.18, 0.24, 0.4), 0.55)
	var zs := z0 + 2.3
	while zs < z1 - 0.5:
		for x: float in [-hw + 0.28, -hw + 0.76]:
			_seat(x, zs, cloth)
		_inv(Vector3(-hw, FY, zs - 0.3), Vector3(-hw + 1.0, 1.3, zs + 0.35))
		if doors.all(func(d3: float) -> bool: return absf(d3 - zs) > 1.15):
			_seat(hw - 0.28, zs, cloth)
			_inv(Vector3(hw - 0.52, FY, zs - 0.3), Vector3(hw, 1.3, zs + 0.35))
		zs += 0.86
	# rails and poles
	for x2: float in [-0.12, hw - 0.72]:
		kit.cyl(Vector3(x2, top - 0.32, z0 + 1.9), Vector3(x2, top - 0.32, z1 - 0.6), 0.018, Color(0.95, 0.75, 0.15))
	var zp := z0 + 2.0
	while zp < z1 - 0.6:
		kit.cyl(Vector3(hw - 0.72, FY, zp), Vector3(hw - 0.72, top, zp), 0.02, Color(0.95, 0.75, 0.15))
		stands.append({"p": Vector3(hw - 0.98, FY, zp + 0.4), "yaw": PI * 0.5 if stands.size() % 2 == 0 else 0.0, "anim": "idle" if stands.size() % 3 != 1 else "phone"})
		zp += 2.6
	_lamp(Vector3(0, top - 0.3, 0), 8.0, 0.7)
	start = Vector3(0.15, FY, doors[0])

func _seat(x: float, z: float, c: Color) -> void:
	kit.box(Vector3(x - 0.21, FY + 0.32, z - 0.22), Vector3(x + 0.21, FY + 0.44, z + 0.2), c, false)
	kit.box(Vector3(x - 0.21, FY + 0.42, z + 0.15), Vector3(x + 0.21, FY + 1.05, z + 0.23), c * 0.9, false)
	kit.box(Vector3(x - 0.05, FY, z - 0.1), Vector3(x + 0.05, FY + 0.32, z + 0.1), Color(0.3, 0.31, 0.33), false)
	seats.append({"p": Vector3(x, FY + 0.02, z), "yaw": 0.0, "anim": "sit", "win": absf(x) > hw - 0.4})
