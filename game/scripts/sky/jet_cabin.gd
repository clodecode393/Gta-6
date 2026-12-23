class_name JetCabin
extends Cabin
## The inside of a private jet: rooms one behind the other — kitchen, armchairs face to face, a table, sofas and a big
## screen, a bedroom, a bath. What there is depends on the length of the aeroplane, the materials on the taste of the owner.

## rooms from the door to the tail: [kind, metres]
const ROOMS := {
	"praetor": [["galley", 1.0], ["club", 2.9], ["sofa", 2.2], ["bath", 1.3]],
	"challenger": [["galley", 1.1], ["club", 3.0], ["dine", 2.4], ["bath", 1.4]],
	"g700": [["galley", 1.6], ["club", 3.1], ["dine", 2.8], ["sofa", 3.0], ["bed", 3.9], ["bath", 1.9]],
	"bbj": [["galley", 1.8], ["sofa", 4.4], ["club", 3.4], ["dine", 4.2], ["office", 2.9], ["bed", 4.4], ["bath", 2.3]],
}
const PAINT := {
	"cream": {"wall": Color(0.93, 0.9, 0.84), "low": Color(0.64, 0.5, 0.37), "floor": Color(0.68, 0.59, 0.49), "seat": Color(0.88, 0.82, 0.7), "wood": Color(0.6, 0.43, 0.29), "gold": Color(0.85, 0.7, 0.42), "soft": Color(0.72, 0.5, 0.32)},
	"night": {"wall": Color(0.66, 0.67, 0.7), "low": Color(0.36, 0.36, 0.39), "floor": Color(0.42, 0.42, 0.46), "seat": Color(0.3, 0.3, 0.33), "wood": Color(0.38, 0.35, 0.34), "gold": Color(0.75, 0.77, 0.8), "soft": Color(0.82, 0.24, 0.22)},
	"ocean": {"wall": Color(0.9, 0.92, 0.94), "low": Color(0.74, 0.62, 0.46), "floor": Color(0.38, 0.46, 0.57), "seat": Color(0.27, 0.41, 0.64), "wood": Color(0.76, 0.62, 0.44), "gold": Color(0.82, 0.84, 0.87), "soft": Color(0.3, 0.66, 0.78)},
	"ruby": {"wall": Color(0.94, 0.9, 0.86), "low": Color(0.56, 0.25, 0.26), "floor": Color(0.62, 0.33, 0.33), "seat": Color(0.64, 0.22, 0.25), "wood": Color(0.5, 0.31, 0.22), "gold": Color(0.92, 0.74, 0.35), "soft": Color(0.93, 0.84, 0.62)},
}

static func trim_of(airline: String) -> String:
	var j := Wings.jet(int(airline.trim_prefix("J"))) if airline.begins_with("J") else {}
	return String(j.get("trim", "cream"))

static func make(t: String, airline: String) -> void:
	var s := Airliner.Shape.new(t, airline)
	var c: Dictionary = PAINT[trim_of(airline)]
	s.paint = c
	var p := rooms(t)
	Cabin._cache[t + airline] = {"plan": p, "shell": _shell(s, {"front": p["front"], "ends": p["ends"], "walls": [], "blocks": [], "stairs": [], "zones": []}), "bins": _furniture(s, p, c), "bins_open": MeshBuilder.new(), "mesh": false}

## the plan: seats (everybody may sit on any of them), the free floor, the things one can use
static func rooms(t: String) -> Dictionary:
	var sp: Dictionary = Air.TYPES[t]
	var sh := Airliner.Shape.new(t, "MR")
	var o := -sh.ln
	var d1 := float(sp["d1"])
	var y := sh.sill
	var seats := {}
	var zones := []
	var blocks := []
	var list := []
	var hw := sh.half_at(d1 + 4.0, y + 0.45) - 0.16
	var wide := hw > 1.5
	zones.append({"r": Rect2(-hw + 0.2, o + d1 - 0.42, hw * 2.0 - 0.4, 0.95), "y0": y, "y1": y})
	var z := d1 + 0.62
	var n := 0
	var id := func(l: String) -> String: return "%d%s" % [n, l]
	var half := 0.26 if not wide else 0.62
	for r: Array in ROOMS[t]:
		n += 1
		var l := float(r[1])
		var z0 := o + z
		var z1 := z0 + l
		var lane := Rect2(-half, z0 - 0.1, half * 2.0, l + 0.2)
		match String(r[0]):
			"galley":
				blocks.append([0.36 if not wide else 0.7, hw, z0 + 0.12, z1 - 0.1, 0, "galley"])
				blocks.append([-hw, -0.36 if not wide else -0.8, z0 + 0.12, z1 - 0.1, 0, "wardrobe"])
			"club":
				# two pairs face to face, a table between them
				var a := z0 + 0.6
				var b := z1 - 0.55
				var x := hw - 0.42 if not wide else hw - 0.5
				for sd: float in [-1.0, 1.0]:
					seats[id.call("A" if sd < 0.0 else "B")] = _seat(sd * x, a, y, PI, "chair")
					seats[id.call("C" if sd < 0.0 else "D")] = _seat(sd * x, b, y, 0.0, "chair")
					list.append(["table", sd * (hw - 0.3), (a + b) * 0.5, 0.56, 0.5])
			"dine":
				# a table for four on the right, a sideboard with a screen on the left
				var x2 := hw - 0.44 if not wide else hw - 0.55
				var a2 := z0 + 0.52
				var b2 := z1 - 0.5
				seats[id.call("A")] = _seat(x2, a2, y, PI, "chair")
				seats[id.call("B")] = _seat(x2, b2, y, 0.0, "chair")
				list.append(["table", x2, (a2 + b2) * 0.5, 0.82, minf(b2 - a2 - 1.0, 1.4)])
				if wide:
					seats[id.call("C")] = _seat(-x2, a2, y, PI, "chair")
					seats[id.call("D")] = _seat(-x2, b2, y, 0.0, "chair")
					list.append(["table", -x2, (a2 + b2) * 0.5, 0.82, minf(b2 - a2 - 1.0, 1.4)])
				else:
					blocks.append([-hw, -hw + 0.5, z0 + 0.2, z1 - 0.2, 0, "bar"])
			"sofa":
				# a long sofa on the left, a screen and two chairs or another sofa on the right
				var c := (z0 + z1) * 0.5
				var ls := minf(l - 0.5, 3.0)
				list.append(["sofa", -hw + 0.36, c, ls, 1.0])
				for k in 3:
					seats[id.call(["A", "B", "C"][k])] = _seat(-hw + 0.42, c + (k - 1) * ls * 0.3, y, -PI * 0.5, "sofa")
				if wide:
					list.append(["sofa", hw - 0.36, c - 0.5, ls - 1.0, -1.0])
					for k2 in 2:
						seats[id.call(["D", "E"][k2])] = _seat(hw - 0.42, c - 0.5 + (k2 - 0.5) * (ls - 1.0) * 0.5, y, PI * 0.5, "sofa")
				else:
					blocks.append([hw - 0.34, hw, z0 + 0.25, z1 - 0.25, 0, "tv"])
			"office":
				blocks.append([-hw, -hw + 0.75, z0 + 0.35, z1 - 0.35, 0, "desk"])
				seats[id.call("A")] = _seat(-hw + 1.12, (z0 + z1) * 0.5, y, PI * 0.5, "chair")
				blocks.append([hw - 0.4, hw, z0 + 0.35, z1 - 0.35, 0, "shelf"])
				lane.position.x = -0.2
				lane.size.x = 0.9
			"bed":
				var bw := 1.5 if not wide else 1.75
				blocks.append([hw - bw, hw, z0 + 0.5, z0 + 2.6, 0, "bed"])
				seats[id.call("Z")] = _seat(hw - bw * 0.5, z0 + 1.55, y, PI, "bed")
				blocks.append([-hw, -hw + 0.32, z1 - 1.3, z1 - 0.15, 0, "wardrobe"])
				lane.position.x = -hw + 0.36
				lane.size.x = hw * 2.0 - bw - 0.62
				# (behind the foot of the bed to the door in the middle of the wall)
				zones.append({"r": Rect2(lane.position.x, z1 - 0.62, 0.3 - lane.position.x, 0.5), "y0": y, "y1": y})
				zones.append({"r": Rect2(-0.26, z1 - 0.62, 0.56, 0.9), "y0": y, "y1": y})
				list.append(["wall", z0, 0.0, 0.0, 0.0])
				list.append(["wall", z1, 0.0, 0.0, 0.0])
			"bath":
				blocks.append([-hw, -0.3, z0 + 0.16, z1 - 0.1, 0, "wc"])
				if hw > 1.15:
					blocks.append([0.34, hw, z0 + 0.16, z1 - 0.1, 0, "shower"])
				lane = Rect2(-0.26, z0 - 0.2, 0.56, l * 0.72)
				if String(ROOMS[t][n - 2][0]) != "bed":
					list.append(["wall", z0, 0.0, 0.0, 0.0])
		zones.append({"r": lane, "y0": y, "y1": y})
		# (rooms whose free floor lies aside are joined by a strip across)
		zones.append({"r": Rect2(minf(lane.position.x, -half), z0 - 0.16, maxf(lane.end.x, half) - minf(lane.position.x, -half), 0.34), "y0": y, "y1": y})
		z += l
	return {"seats": seats, "zones": zones, "walls": [], "blocks": blocks, "secs": [], "stairs": [], "ends": [z + 0.1, 0.0], "front": [d1 - 0.72, 0.0], "list": list, "hw": hw}

static func _seat(x: float, z: float, y: float, yaw: float, what: String) -> Dictionary:
	return {"x": x, "z": z, "y": y, "cls": "first", "up": false, "w": 0.8, "pitch": 1.0, "yaw": yaw, "what": what}

# ------------------------------------------------------------------ furniture
static func _b(mb: MeshBuilder, t: Transform3D, mn: Vector3, mx: Vector3, c: Color) -> void:
	mb.col = c
	mb.add_box_t(t * Transform3D(Basis(), (mn + mx) * 0.5), mx - mn)

static func _furniture(s: Airliner.Shape, p: Dictionary, c: Dictionary) -> MeshBuilder:
	var mb := MeshBuilder.new()
	var y := s.sill
	var hw := float(p["hw"])
	var front := float(p["front"][0])
	var top := minf(2.32, s.top_at(front + 3.0) - y - 0.12)
	var seat: Color = c["seat"]
	var wood: Color = c["wood"]
	var gold: Color = c["gold"]
	for id: String in p["seats"]:
		var q: Dictionary = p["seats"][id]
		if String(q["what"]) != "chair":
			continue
		var t := Transform3D(Basis(Vector3.UP, float(q["yaw"])), Vector3(q["x"], y, q["z"]))
		# a wide armchair on a round foot (it looks along its own -Z)
		mb.col = gold
		mb.add_cylinder(t.origin, t.origin + Vector3(0, 0.05, 0), 0.24, 0.24, 12)
		mb.col = Color(0.2, 0.2, 0.22)
		mb.add_cylinder(t.origin, t.origin + Vector3(0, 0.3, 0), 0.1, 0.1, 8)
		_b(mb, t, Vector3(-0.29, 0.28, -0.32), Vector3(0.29, 0.46, 0.26), seat)
		_b(mb, t * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.42, 0.24)), Vector3(-0.28, 0.0, -0.02), Vector3(0.28, 0.76, 0.13), seat)
		_b(mb, t * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.98, 0.23)), Vector3(-0.17, 0.0, -0.05), Vector3(0.17, 0.2, 0.06), c["soft"])
		for sd: float in [-1.0, 1.0]:
			_b(mb, t, Vector3(sd * 0.35 - 0.06, 0.3, -0.3), Vector3(sd * 0.35 + 0.06, 0.64, 0.3), seat)
			_b(mb, t, Vector3(sd * 0.35 - 0.05, 0.64, -0.28), Vector3(sd * 0.35 + 0.05, 0.66, 0.2), wood)
	for e: Array in p["list"]:
		match String(e[0]):
			"table":
				var at := Vector3(e[1], y, e[2])
				var hx := float(e[3]) * 0.5
				var hz := float(e[4]) * 0.5
				_b(mb, Transform3D(Basis(), at), Vector3(-hx, 0.68, -hz), Vector3(hx, 0.72, hz), wood)
				_b(mb, Transform3D(Basis(), at), Vector3(-hx - 0.012, 0.69, -hz - 0.012), Vector3(hx + 0.012, 0.71, hz + 0.012), gold)
				_b(mb, Transform3D(Basis(), at), Vector3(-0.05, 0.0, -0.05), Vector3(0.05, 0.68, 0.05), wood)
				# a glass and a bowl of fruit
				mb.col = Color(0.85, 0.93, 0.96)
				mb.add_cylinder(at + Vector3(-hx * 0.4, 0.72, hz * 0.5), at + Vector3(-hx * 0.4, 0.84, hz * 0.5), 0.028, 0.034, 8)
				mb.col = gold
				mb.add_cylinder(at + Vector3(hx * 0.2, 0.72, -hz * 0.2), at + Vector3(hx * 0.2, 0.76, -hz * 0.2), 0.05, 0.1, 10)
				for k in 4:
					mb.col = [Color(0.85, 0.2, 0.15), Color(0.95, 0.65, 0.15), Color(0.5, 0.75, 0.25), Color(0.9, 0.45, 0.1)][k]
					mb.add_sphere(at + Vector3(hx * 0.2 + cos(k * 1.6) * 0.045, 0.79, -hz * 0.2 + sin(k * 1.6) * 0.045), Vector3(0.036, 0.036, 0.036), 7, 5)
			"sofa":
				var m := Transform3D(Basis(Vector3.UP, 0.0 if float(e[4]) > 0.0 else PI), Vector3(e[1], y, e[2]))
				var h2 := float(e[3]) * 0.5
				_b(mb, m, Vector3(-0.34, 0.08, -h2), Vector3(0.36, 0.44, h2), seat)
				_b(mb, m, Vector3(-0.36, 0.4, -h2), Vector3(-0.18, 0.88, h2), seat)
				for sd2: float in [-1.0, 1.0]:
					_b(mb, m, Vector3(-0.34, 0.08, sd2 * h2 - 0.07), Vector3(0.36, 0.62, sd2 * h2 + 0.07), wood)
				for k2 in 4:
					_b(mb, m * Transform3D(Basis(Vector3.BACK, -0.35), Vector3(-0.12, 0.46, lerpf(-h2 + 0.3, h2 - 0.3, k2 / 3.0))), Vector3(-0.05, 0.0, -0.17), Vector3(0.06, 0.32, 0.17), c["soft"] if k2 % 2 == 0 else gold)
			"wall":
				var zz := float(e[1])
				for sd3: float in [-1.0, 1.0]:
					var w := s.half_at(zz + s.ln, y + 0.7) - 0.1
					_b(mb, Transform3D(), Vector3(minf(sd3 * 0.36, sd3 * w), y, zz - 0.04), Vector3(maxf(sd3 * 0.36, sd3 * w), y + top - 0.02, zz + 0.04), wood)
					_b(mb, Transform3D(), Vector3(sd3 * 0.36 - 0.02, y, zz - 0.05), Vector3(sd3 * 0.36 + 0.02, y + top - 0.04, zz + 0.05), gold)
				_b(mb, Transform3D(), Vector3(-0.36, y + top - 0.16, zz - 0.04), Vector3(0.36, y + top - 0.02, zz + 0.04), wood)
	for b: Array in p["blocks"]:
		var a0 := Vector3(b[0], y, b[2])
		var a1 := Vector3(b[1], y, b[3])
		var zm := (a0.z + a1.z) * 0.5
		var right := a0.x > 0.0
		var fx := a0.x if right else a1.x          # the side towards the aisle
		var ou := 1.0 if right else -1.0
		var up := Vector3(0, top - 0.06, 0)
		match String(b[5]):
			"galley", "wardrobe", "shelf":
				var cut := s.half_at(a0.z + s.ln, y + top - 0.3) - 0.12          # (the wall leans in above)
				_b(mb, Transform3D(), a0, a1 + Vector3(0, 0.94, 0), wood)
				var lo := Vector3(minf(fx, ou * cut), y + 1.32, a0.z)
				var hi := Vector3(maxf(fx, ou * cut), y + top - 0.06, a1.z)
				if String(b[5]) == "wardrobe":
					_b(mb, Transform3D(), Vector3(lo.x, y + 0.9, lo.z), hi, wood)
					_b(mb, Transform3D(), Vector3(fx - 0.012, y + 0.05, zm - 0.006), Vector3(fx + 0.012, hi.y, zm + 0.006), gold)
					for sd4: float in [-1.0, 1.0]:
						_b(mb, Transform3D(), Vector3(fx - 0.03, y + 0.95, zm + sd4 * 0.07 - 0.01), Vector3(fx + 0.03, y + 1.2, zm + sd4 * 0.07 + 0.01), gold)
				else:
					_b(mb, Transform3D(), lo, hi, wood)
					_b(mb, Transform3D(), a0 + Vector3(-0.02, 0.94, -0.0), a1 + Vector3(0.02, 0.98, 0.0), Color(0.9, 0.9, 0.88))
					_b(mb, Transform3D(), Vector3(fx - 0.02 * ou + (0.0 if right else -0.02), y + 1.29, a0.z + 0.05), Vector3(fx + 0.03 * ou + (0.0 if right else 0.02), y + 1.31, a1.z - 0.05), Color(1.0, 0.9, 0.7, 0.0))
					for k3 in maxi(int((a1.z - a0.z) / 0.4), 1):
						var cz := a0.z + 0.22 + k3 * 0.4
						if String(b[5]) == "galley":
							mb.col = [Color(0.8, 0.82, 0.85), Color(0.6, 0.12, 0.1), Color(0.25, 0.5, 0.3)][k3 % 3]
							mb.add_cylinder(Vector3(fx + ou * 0.22, y + 0.98, cz), Vector3(fx + ou * 0.22, y + 1.2, cz), 0.045, 0.03, 8)
						else:
							for q3 in 5:
								_b(mb, Transform3D(), Vector3(fx + ou * 0.12 - 0.08, y + 0.98, cz - 0.14 + q3 * 0.055), Vector3(fx + ou * 0.12 + 0.08, y + 1.16 + 0.03 * (q3 % 3), cz - 0.1 + q3 * 0.055), Color.from_hsv(fposmod(q3 * 0.23 + k3 * 0.4, 1.0), 0.5, 0.5))
			"bar", "tv", "desk":
				var hh := 0.8 if String(b[5]) != "desk" else 0.72
				if String(b[5]) == "desk":
					_b(mb, Transform3D(), a0 + Vector3(0, hh - 0.05, 0), a1 + Vector3(0, hh, 0), wood)
					_b(mb, Transform3D(), a0, Vector3(a1.x - 0.1, y + hh - 0.05, a0.z + 0.35), wood)
					_b(mb, Transform3D(), Vector3(a0.x + 0.2, y + hh, zm - 0.3), Vector3(a0.x + 0.24, y + hh + 0.38, zm + 0.3), Color(0.1, 0.1, 0.12))
					_b(mb, Transform3D(), Vector3(a0.x + 0.24, y + hh + 0.03, zm - 0.27), Vector3(a0.x + 0.246, y + hh + 0.35, zm + 0.27), Color(0.2, 0.5, 0.8, 0.0))
				else:
					_b(mb, Transform3D(), a0, a1 + Vector3(0, hh, 0), wood)
					_b(mb, Transform3D(), a0 + Vector3(-0.01, hh, -0.01), a1 + Vector3(0.01, hh + 0.03, 0.01), gold)
					var sx := ou * (s.half_at(zm + s.ln, y + 1.58) - 0.18)          # (the wall leans in above)
					_b(mb, Transform3D(), Vector3(minf(sx, sx - ou * 0.04), y + 0.88, zm - 0.62), Vector3(maxf(sx, sx - ou * 0.04), y + 1.55, zm + 0.62), Color(0.06, 0.06, 0.07))
					_b(mb, Transform3D(), Vector3(minf(sx - ou * 0.04, sx - ou * 0.046), y + 0.91, zm - 0.59), Vector3(maxf(sx - ou * 0.04, sx - ou * 0.046), y + 1.52, zm + 0.59), Color(0.13, 0.4, 0.68, 0.0))
			"bed":
				_b(mb, Transform3D(), a0, a1 + Vector3(0, 0.3, 0), wood)
				_b(mb, Transform3D(), a0 + Vector3(0.04, 0.3, 0.04), a1 + Vector3(-0.06, 0.5, -0.04), Color(0.95, 0.95, 0.94))
				_b(mb, Transform3D(), a0 + Vector3(0.0, 0.42, 0.0), Vector3(a1.x - 0.04, y + 0.54, a1.z - 0.62), c["soft"])
				_b(mb, Transform3D(), a0 + Vector3(-0.0, 0.5, 0.15), Vector3(a1.x - 0.04, y + 0.55, a0.z + 0.45), gold)
				for sd5: float in [-1.0, 1.0]:
					var px := (a0.x + a1.x) * 0.5 + sd5 * (a1.x - a0.x) * 0.23
					_b(mb, Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(px, y + 0.56, a1.z - 0.3)), Vector3(-0.27, -0.05, -0.18), Vector3(0.27, 0.09, 0.18), Color(0.98, 0.98, 0.97))
				_b(mb, Transform3D(), Vector3(a0.x, y, a1.z), Vector3(a1.x - 0.05, y + 1.05, a1.z + 0.08), seat)
				_b(mb, Transform3D(), Vector3(a0.x + 0.1, y + 1.25, a1.z + 0.0), Vector3(a0.x + 0.18, y + 1.45, a1.z + 0.08), Color(1.0, 0.85, 0.55, 0.0))
			"wc", "shower":
				var cut2 := s.half_at(a1.z + s.ln, y + top - 0.3) - 0.12
				var glassy := String(b[5]) == "shower"
				var pc := Color(0.7, 0.78, 0.82) if glassy else wood
				_b(mb, Transform3D(), Vector3(minf(fx, ou * hw), y, a0.z), Vector3(maxf(fx, ou * hw), y + 1.0, a1.z), pc)
				_b(mb, Transform3D(), Vector3(minf(fx, ou * cut2), y + 1.0, a0.z), Vector3(maxf(fx, ou * cut2), y + top - 0.05, a1.z), pc)
				_b(mb, Transform3D(), Vector3(fx - 0.015, y + 0.04, zm - 0.31), Vector3(fx + 0.015, y + minf(top - 0.1, 1.85), zm + 0.31), gold if glassy else Color(0.75, 0.76, 0.78))
				_b(mb, Transform3D(), Vector3(fx - 0.02, y + 0.06, zm - 0.29), Vector3(fx + 0.02, y + minf(top - 0.12, 1.83), zm + 0.29), Color(0.82, 0.9, 0.93) if glassy else wood)
				_b(mb, Transform3D(), Vector3(fx - 0.035, y + 0.95, zm + 0.2), Vector3(fx + 0.035, y + 1.05, zm + 0.23), gold)
	# soft light along the ceiling
	return mb

# ------------------------------------------------------------------ instead of rows and passengers
func _seats() -> void:
	open_bins.visible = false

func _people(_f: Dictionary) -> void:
	pass

func fill(_k: float) -> void:
	pass

func draw_near(_at: Vector3, _most := 7) -> void:
	pass

func seat_xf(id: String) -> Transform3D:
	var q: Dictionary = plan["seats"][id]
	return Transform3D(Basis(Vector3.UP, float(q["yaw"])), Vector3(q["x"], q["y"], q["z"]))

## the seat one could take from here ("" = none)
func seat_near(p: Vector3) -> String:
	var best := ""
	var bd := 1.05
	for id: String in plan["seats"]:
		var d := Vector2(float(plan["seats"][id]["x"]) - p.x, float(plan["seats"][id]["z"]) - p.z).length()
		if String(plan["seats"][id]["what"]) == "bed":
			d -= 0.45
		if d < bd:
			bd = d
			best = id
	return best

func block_near(p: Vector3) -> String:
	var best := ""
	var bd := 1e9
	for b: Array in plan["blocks"]:
		var d := Vector2(p.x - clampf(p.x, b[0], b[1]), p.z - clampf(p.z, b[2], b[3])).length()
		if d < (0.7 if String(b[5]) in ["tv", "bar"] else 0.45) and d < bd:
			bd = d
			best = String(b[5])
	return best

func aisle_of(id: String) -> Vector3:
	var s := seat_xf(id).origin
	var best := s
	var bd := 1e9
	for z: Dictionary in zones:
		var r: Rect2 = z["r"]
		var q := Vector3(clampf(s.x, r.position.x + 0.03, r.end.x - 0.03), s.y, clampf(s.z, r.position.y + 0.03, r.end.y - 0.03))
		if q.distance_to(s) < bd:
			bd = q.distance_to(s)
			best = q
	return best

func door_pos() -> Vector3:
	return Vector3(-float(plan["hw"]) + 0.28, shape.sill, -shape.ln + float(spec["d1"]))
