class_name EmpireWorld
extends Node3D
## The player's buildings in the world: puts them up when he comes near and takes them away when he is far, keeps the
## cars in them as they are in the records, opens doors, burns lamps, lets staff work and customers walk about.

const NEAR := 430.0
const FAR := 560.0

var world: GameWorld
var gen: WorldGen
var sites := {}            # plot id -> {root, col, ccol, kind, sig, info, kit, cars, tags, staff, guests, seen}
var shoppers: Shoppers
var garage: ParkWorld
var guests: FirmGuests
var _dirty := {}
var _t := 0.0
var _slow := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	shoppers = Shoppers.new(self)
	guests = FirmGuests.new(self)
	garage = ParkWorld.new()
	garage.name = "Garage"
	add_child(garage)
	add_child(CityScreens.new(world))
	garage.setup(self)
	Parking.fix_places()
	for id in gen.plots:
		var p: Dictionary = gen.plots[id]
		var at := Land.frame(id) * Vector3(0, 2.2 if String(p.get("size", "")) == "pier" else 0.0, float(p["d"]) * 0.5 - 1.5)
		w.life.add_point("land_" + id, at, 4.0, _land_text.bind(id), land_menu.bind(id))

func _exit_tree() -> void:
	for id in sites.keys():
		_drop(id)

# ------------------------------------------------------------------ what others ask
## the building is out of date (bought, repainted, a car sold)
func refresh(id: String) -> void:
	_dirty[id] = true
	garage.refresh(id)

## only prices have changed
func retag(id: String) -> void:
	if sites.has(id):
		_tags(id)

## is the player there, so that customers and machines are to be seen?
func live(id: String) -> bool:
	return sites.has(id) and _dist(id) < 80.0 and world.interactions.inside == null

func player_inside(id: String) -> bool:
	if garage.open_id == id:
		return true
	if not sites.has(id):
		return false
	var q := Land.frame(id).affine_inverse() * world.player.global_position
	for b: AABB in sites[id]["kit"].inside:
		if b.grow(0.4).has_point(q):
			return true
	return false

## metres to the nearest side of a plot that is long, to the middle of any other
func dist(id: String) -> float:
	var p: Dictionary = gen.plots[id]
	if float(p["w"]) < 300.0:
		return _dist(id)
	var q := Land.frame(id).affine_inverse() * world.player.global_position
	return Vector2(maxf(absf(q.x) - 60.0, 0.0), q.z).length()

func _dist(id: String) -> float:
	var p: Vector3 = gen.plots[id]["pos"]
	var q := world.player.global_position
	return Vector2(p.x - q.x, p.z - q.z).length()

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	for id in sites:
		_animate(sites[id], id, delta)
	shoppers.tick(delta)
	guests.tick(delta)
	_party(delta)
	_far_towers()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.12
	if world.interactions.inside != null:
		return
	for id in gen.plots:
		var d := _dist(id)
		if d < NEAR:
			if not sites.has(id) or _dirty.has(id):
				_dirty.erase(id)
				_build(id)
				return           # (one building at a time)
		elif d > FAR and sites.has(id):
			_drop(id)
	for id2 in sites:
		_cars_step(id2)
	_slow -= 0.12
	if _slow <= 0.0:
		_slow = 0.5
		for id3 in sites.keys():
			_people(id3)

## at once, wherever the player is (tests, the design window)
func rebuild_now(id: String) -> void:
	_dirty.erase(id)
	_build(id)

# ------------------------------------------------------------------ building
func _sig(id: String, b: Dictionary) -> String:
	var k := {"o": Land.owned(id), "k": b.get("kind", ""), "n": b.get("name", ""), "s": b.get("size", ""), "a": b.get("arch", ""), "r": b.get("rooms", []), "l": b.get("look", {}), "g": b.get("gate", "")}
	if b.get("kind", "") == "factory":
		k["t"] = (b["lines"] as Array).map(func(l: Dictionary) -> int: return int(l["tech"]))
	elif Firm.is_kind(String(b.get("kind", ""))):
		k["t"] = [b["parts"], b["slots"], b["show"]]
		if Tower.is_one(b):
			k["x"] = [Tower.style(b), Corp.lives_in(b), [Corp.title(), Corp.logo(), Corp.st()["dep"]] if Corp.lives_in(b) else []]
	k["g2"] = CityGrow.sig(id)
	return JSON.stringify(k)

func _build(id: String) -> void:
	var b := Land.building(id)
	var sig := _sig(id, b)
	if sites.has(id):
		if String(sites[id]["sig"]) == sig:
			_sync(id)
			return
		_drop(id)
	var p: Dictionary = gen.plots[id]
	var col := world.builder.new_collider(self)
	var kit := BuildKit.new(Land.frame(id), col)
	var own := Land.owned(id)
	var info := {}
	var kd := String(b.get("kind", ""))
	var gs := CityGrow.sig(id)
	if gs.begins_with("fest"):
		kd = "fest"
	elif CityGrow.busy(id):
		kd = "works"
	match kd:
		"fest": info = GrowBuild.fest(kit, p, gs.substr(5), id)
		"works": info = GrowBuild.works(kit, p, id)
		"dealer": info = DealerBuild.build(kit, b, p, own, id)
		"factory": info = FactoryBuild.build(kit, b, p, own, id)
		"parking": info = ParkBuild.pavilion(kit, b, p, own, id)
		_:
			if b.has("parts"):
				info = FirmBuild.build(kit, b, p, own, id)
				if not own:          # (somebody else's: one may look round and take the lift, no more)
					kit.points = kit.points.filter(func(q: Dictionary) -> bool: return String(q["id"]).begins_with("lift"))
			elif PrivateIsles.is_site(id):
				vacant(kit, p, own, id)
			else:
				empty(kit, p, own, id)
	if not own and not PrivateIsles.is_site(id) and not kd in ["fest", "works"]:
		sale_board(kit, p, id)
	add_child(kit.finish())
	if kd == "fest":          # the band on the stage is to be heard
		var snd := AudioStreamPlayer3D.new()
		var tune: String = Audio.MUSIC_DIR + "radio_neon_0.ogg"
		if ResourceLoader.exists(tune):
			snd.stream = load(tune)
		snd.bus = "Radio"
		snd.unit_size = 14.0
		snd.max_distance = 130.0
		snd.autoplay = true
		kit.root.add_child(snd)
		snd.position = kit.xf.affine_inverse() * (info["music"] as Vector3)
	for q in kit.points:
		world.life.add_point("emp_%s_%s" % [id, q["id"]], q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
	sites[id] = {"root": kit.root, "col": col, "ccol": null, "kind": kd, "sig": sig, "info": info, "kit": kit, "cars": {}, "want": [], "tags": {}, "staff": [], "guests": [], "lamps": false, "seen": -99.0}
	for e: Dictionary in kit.moving:
		if e.has("model"):
			world.spawner.isle_vehicle(id, e)
		elif e.has("steam"):
			kit.root.add_child(IsleBuild.puffs("steam", e["steam"]))
	_sync(id)

func _drop(id: String) -> void:
	if not sites.has(id):
		return
	var s: Dictionary = sites[id]
	sites.erase(id)
	if Firm.is_kind(String(s["kind"])):
		guests.leave(s)
		if (s["info"] as Dictionary).has("rides"):
			(s["info"]["rides"] as FirmRides).leave()
		if world.spawner != null:
			world.spawner.isle_clear(id)
	else:
		shoppers.leave(s)
	for q in (s["kit"] as BuildKit).points:
		if world.life:
			world.life.remove_point("emp_%s_%s" % [id, q["id"]])
	for c in ["col", "ccol"]:
		_free_col(s[c])
	(s["root"] as Node).queue_free()

func _free_col(c: Variant) -> void:
	if c != null:
		(c as StaticCollider).free_all()
		if world.builder != null:
			world.builder.colliders.erase(c)

## cars, prices and people as they are in the record now
func _sync(id: String) -> void:
	var s: Dictionary = sites[id]
	var b := Land.building(id)
	match String(s["kind"]):
		"dealer": s["want"] = DealerBuild.cars(b, gen.plots[id], s["info"])
		"factory": s["want"] = FactoryBuild.cars(b, gen.plots[id], s["info"])
		_: s["want"] = s["info"].get("cars", [])
	var keep := {}
	for w in s["want"]:
		keep[String(w["key"])] = JSON.stringify([w["rec"]["model"], w["rec"]["color"], w["rec"].get("color2", ""), w["pos"]])
	var gone := false
	for k in (s["cars"] as Dictionary).keys():
		if not keep.has(k) or String(s["cars"][k]["sig"]) != String(keep[k]):
			(s["cars"][k]["node"] as Node).queue_free()
			(s["cars"] as Dictionary).erase(k)
			gone = true
	if gone:
		_car_col(s)
	_tags(id)

## one car after the other, the nearest first (building the mesh of a model takes some milliseconds)
func _cars_step(id: String) -> void:
	var s: Dictionary = sites[id]
	if (s["want"] as Array).size() == (s["cars"] as Dictionary).size() or _dist(id) > 170.0:
		return
	var best := {}
	var bd := 1e9
	for w in s["want"]:
		if (s["cars"] as Dictionary).has(w["key"]):
			continue
		var d := ((s["root"] as Node3D).global_transform * (w["pos"] as Vector3)).distance_squared_to(world.player.global_position)
		if d < bd:
			bd = d
			best = w
	if best.is_empty():
		return
	var n := car_node(best["rec"], bool(best.get("far", false)))
	n.position = best["pos"]
	n.rotation.y = float(best["yaw"])
	(s["root"] as Node).add_child(n)
	(s["cars"] as Dictionary)[String(best["key"])] = {"node": n, "sig": JSON.stringify([best["rec"]["model"], best["rec"]["color"], best["rec"].get("color2", ""), best["pos"]]), "at": best}
	_car_col(s)

func _car_col(s: Dictionary) -> void:
	_free_col(s["ccol"])
	s["ccol"] = null
	if (s["cars"] as Dictionary).is_empty():
		return
	var c := world.builder.new_collider(self)
	var fr: Transform3D = (s["kit"] as BuildKit).xf
	for k in s["cars"]:
		var w: Dictionary = s["cars"][k]["at"]
		var sz: Vector3 = VehicleCatalog.build(String(w["rec"]["model"]))["size"]
		c.add_box(fr * Transform3D(Basis(Vector3.UP, float(w["yaw"])), (w["pos"] as Vector3) + Vector3(0, sz.y * 0.5 + 0.1, 0)), sz)
	s["ccol"] = c

## a car to look at: the full model near, a simple one farther away
static func car_node(rec: Dictionary, far := false, lod := true) -> Node3D:
	var model := String(rec["model"])
	var dm: Dictionary = VehicleCatalog.build(model)
	var root := Node3D.new()
	var c1 := Color(String(rec["color"]))
	var c2 := Color(String(rec.get("color2", "e5e5e5")))
	var near := 28.0 if far else 48.0
	var body: Node3D
	if VehicleCatalog.spec(model).has("own"):
		body = CustomCar.statue(VehicleCatalog.spec(model), c1, c2, rec.get("upgrades", {}))
		root.add_child(body)
	else:
		var holder := Node3D.new()
		LifeInteriors.show_car(holder, rec, Vector3.ZERO, 0.0)
		body = holder
		root.add_child(holder)
	if not lod:
		return root              # (on a stage of its own, always near)
	for g in body.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = near
	if body is GeometryInstance3D:
		(body as GeometryInstance3D).visibility_range_end = near
	if dm.has("lod") and dm["lod"] != null:
		var mi := MeshInstance3D.new()
		mi.mesh = dm["lod"]
		mi.set_instance_shader_parameter("paint1", c1)
		mi.set_instance_shader_parameter("paint2", c2)
		mi.visibility_range_begin = near
		mi.visibility_range_end = 240.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.02
		root.add_child(mi)
	return root

## the plate beside every car in the showroom: what it is, what it costs, a red price when it is reduced
func _tags(id: String) -> void:
	var s: Dictionary = sites[id]
	if String(s["kind"]) != "dealer":
		return
	var b := Land.building(id)
	var sl: Array = s["info"]["slots"]
	for i in sl.size():
		var c: Variant = b["slots"][i] if i < (b["slots"] as Array).size() else null
		var t: Dictionary = (s["tags"] as Dictionary).get(i, {})
		if c == null:
			if not t.is_empty():
				(t["n"] as Node3D).visible = false
			continue
		if t.is_empty():
			t = _new_tag(s, sl[i])
			s["tags"][i] = t
		(t["n"] as Node3D).visible = true
		var full := int(c["price"])
		var now := Dealers.ask(b, c)
		(t["a"] as Label3D).text = CarMarket.title({"model": c["m"]})
		var f := 0.0021
		var w := (t["a"] as Label3D).font.get_string_size((t["a"] as Label3D).text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		(t["a"] as Label3D).pixel_size = minf(f, 0.6 / maxf(w, 1.0))
		(t["b"] as Label3D).text = "$" + Life.fmt(now)
		(t["b"] as Label3D).modulate = Color(0.85, 0.1, 0.1) if now < full else Color(0.08, 0.08, 0.1)

func _new_tag(s: Dictionary, sl: Dictionary) -> Dictionary:
	var n := Node3D.new()
	var look: Vector3 = sl["look"]
	var car: Vector3 = sl["p"]
	n.position = Vector3(car.x + (1.25 if car.x < 0.0 else -1.25), look.y, lerpf(look.z, car.z, 0.32))
	n.rotation.y = PI if look.z < car.z else 0.0
	var mb := MeshBuilder.new()
	mb.col = Color(0.2, 0.2, 0.22)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.95, 0), 0.02, 0.02, 6)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.02, 0), 0.14, 0.14, 10)
	mb.col = Color(0.97, 0.97, 0.97)
	mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 1.02, 0)), Vector3(0.68, 0.36, 0.02))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, BuildKit.mat("matte"))
	mi.visibility_range_end = 30.0
	n.add_child(mi)
	var out := {"n": n}
	UIStyle.theme()
	for k in [["a", 0.075, 40], ["b", -0.06, 60]]:
		var l := Label3D.new()
		l.font = UIStyle.title_font
		l.font_size = k[2]
		l.pixel_size = 0.0021
		l.outline_size = 0
		l.modulate = Color(0.08, 0.08, 0.1)
		l.double_sided = false
		l.visibility_range_end = 22.0
		l.transform = Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 1.02, 0)) * Transform3D(Basis(), Vector3(0, k[1], 0.013))
		n.add_child(l)
		out[k[0]] = l
	(s["root"] as Node).add_child(n)
	return out

# ------------------------------------------------------------------ people who work there
func _people(id: String) -> void:
	var s: Dictionary = sites[id]
	var b := Land.building(id)
	var near := dist(id) < 75.0
	var kit: BuildKit = s["kit"]
	var lamps := dist(id) < 95.0
	if lamps != bool(s["lamps"]):
		s["lamps"] = lamps
		for l: OmniLight3D in kit.lamps:
			l.visible = lamps
	if String(s["kind"]) == "":
		return
	var want: Array = []
	if near:
		match String(s["kind"]):
			"fest", "works": want = s["info"]["staff"] if String(s["kind"]) == "fest" or Factory.shift({"night": false}, Game.time_hours) else []
			"dealer": want = DealerBuild.people(b, gen.plots[id], s["info"]) if Dealers.is_open() and Land.owned(id) else []
			"factory": want = FactoryBuild.people(b, gen.plots[id], s["info"]) if Land.owned(id) and Factory.shift(b, Game.time_hours) else []
			"parking": want = ParkBuild.people(b, s["info"]) if Land.owned(id) else []
			_: want = firm_people(id, b, s)
	var sig := JSON.stringify(want.map(func(q: Dictionary) -> Array: return [q["role"], q["pos"], q["key"]]))
	(s["staff"] as Array).assign((s["staff"] as Array).filter(func(p: Variant) -> bool: return is_instance_valid(p) and (p as Ped).mission_tag == "staff"))
	if sig == String(s.get("psig", "")):
		return
	s["psig"] = sig
	for p in s["staff"]:
		world.peds.recycle(p)
	(s["staff"] as Array).clear()
	for q in want.slice(0, 14 if int(Settings.ped_count()) > 25 else 8):
		(s["staff"] as Array).append(put_person(kit.xf, q))

## who is to be seen: the staff at their places, some guests who do not walk about
func firm_people(id: String, b: Dictionary, s: Dictionary) -> Array:
	if not Land.owned(id) or not Firm.is_open(b):
		return []
	var out: Array = (s["info"]["staff"] as Array).duplicate()
	var more: Array = (s["kit"] as BuildKit).people
	out = out.slice(0, 9 if int(Settings.ped_count()) > 25 else 6)
	out.append_array(more)
	return out

func put_person(fr: Transform3D, q: Dictionary) -> Ped:
	var r := RandomNumberGenerator.new()
	r.seed = hash(String(q["key"]) + String(q["role"]))
	var role := String(q["role"])
	var look := Humanoid.random_look(r, float(q.get("f", 0.5)))
	match role:
		"seller", "manager", "office":
			look["shirt"] = Color("f2f2f2") if r.randf() < 0.5 else Color("20304a")
			look["pants"] = Color("1c1d24")
			look["sleeves"] = 2
			look["legs"] = 1
		"guard":
			look["shirt"] = Color("15171c")
			look["pants"] = Color("15171c")
			look["sleeves"] = 2
			look["legs"] = 1
		"mech", "worker", "driver":
			look["shirt"] = Color("ff7a1a") if role == "worker" else Color("2a4a7a")
			look["pants"] = Color("2a4a7a")
			look["sleeves"] = 2
			look["legs"] = 1
			look["hat"] = role == "worker"
			look["hat_color"] = Color(0.95, 0.8, 0.1)
		"cleaner", "barista":
			look["shirt"] = Color("3a8a5a")
		"lab":
			look["shirt"] = Color("f4f6f8")
			look["pants"] = Color("dfe5ea")
			look["sleeves"] = 2
			look["legs"] = 1
		"gardener":
			look["shirt"] = Color("2f7d4f")
			look["pants"] = Color("4a3b2a")
			look["hat"] = true
			look["hat_color"] = Color("d9c18a")
		"show":
			look["shirt"] = Color.from_hsv(r.randf(), 0.75, 0.9)
			look["pants"] = Color.from_hsv(r.randf(), 0.5, 0.35)
		"beach":
			look["sleeves"] = 0
			look["legs"] = 0
			look["pants"] = Color.from_hsv(r.randf(), 0.7, 0.8)
	look.merge(q.get("look", {}), true)
	var p := world.peds.spawn_npc(fr * (q["pos"] as Vector3), look, "staff")
	p.floor_y = p.global_position.y
	p.y_off = 0.0
	p.rotation.y = fr.basis.get_euler().y + float(q["yaw"])
	p.face_dir = -p.global_basis.z
	p.play(String(q["anim"]))
	p.set_meta("role", role)
	return p

# ------------------------------------------------------------------ doors, belts
func _animate(s: Dictionary, id: String, delta: float) -> void:
	var kit: BuildKit = s["kit"]
	if Firm.is_kind(String(s["kind"])) and Land.kind_of(id) == String(s["kind"]):
		_firm(s, id, delta)
	if dist(id) > 90.0:
		return
	for d in kit.doors:
		var open := false
		var at: Vector3 = d["at"]
		if at.distance_squared_to(world.player.global_position) < float(d["r"]) * float(d["r"]) * (5.0 if world.player.vehicle != null else 1.0):
			open = true
		else:
			for g in s["guests"]:
				if is_instance_valid(g["ped"]) and at.distance_squared_to((g["ped"] as Ped).global_position) < float(d["r"]) * float(d["r"]):
					open = true
					break
		if d.has("ask"):
			open = bool((d["ask"] as Callable).call(open))
		var n: Node3D = d["node"]
		var goal: Vector3 = d["open"] if open else d["shut"]
		if not n.position.is_equal_approx(goal):
			n.position = n.position.move_toward(goal, delta * float(d.get("v", 2.6)))
			if d.has("shape"):
				(s["col"] as StaticCollider).set_disabled(int(d["shape"]), n.position.distance_to(d["shut"]) > 1.2)
	if String(s["kind"]) == "factory" and Land.owned(id):
		FactoryBuild.animate(s, Land.site(id), id, delta)

## what moves in an enterprise: rides, wind wheels, cars on turning stages, coloured lights
func _firm(s: Dictionary, id: String, delta: float) -> void:
	var info: Dictionary = s["info"]
	if info.has("rides"):
		var b := Land.site(id)
		if Firm.is_open(b) or (info["rides"] as FirmRides).list.any(func(r: FirmRides.Ride) -> bool: return r.rider != null):
			(info["rides"] as FirmRides).tick(delta)
	for e: Dictionary in info.get("spin", []):
		(e["node"] as Node3D).rotate_z(delta * float(e["v"]) * (0.4 + world.sky.cur["wind"]))
	for w: Dictionary in s["want"]:
		if w.has("turn") and (s["cars"] as Dictionary).has(w["key"]):
			(s["cars"][w["key"]]["node"] as Node3D).rotate_y(delta * 0.35)
	for c: Variant in info.get("cranes", []):
		(c as PortCrane).tick(delta)
	if info.has("live"):
		info["live_t"] = float(info.get("live_t", 0.0)) - delta
		if float(info["live_t"]) <= 0.0:
			info["live_t"] = 2.0
			for e2: Array in info["live"]:
				var t := String((e2[1] as Callable).call())
				if (e2[0] as Label3D).text != t:
					BuildKit.write(e2[0], t, float(e2[2]), float(e2[3]))
	for l: Variant in info.get("show", []):
		(l as OmniLight3D).light_color = Color.from_hsv(fposmod(Time.get_ticks_msec() * 0.00006 + (l as OmniLight3D).position.x * 0.05, 1.0), 0.6, 1.0)

# ------------------------------------------------------------------ an empty plot, the board
## a building site on a private island: the ground as it is, pegs with a rope, a little board
static func vacant(kit: BuildKit, p: Dictionary, own: bool, id: String) -> void:
	var w := float(p["w"]) * 0.5 - 1.0
	var d := float(p["d"]) * 0.5 - 1.0
	var sz := String(p["size"])
	if sz == "pier":
		var x := 1.7
		kit.box(Vector3(x - 0.06, 2.2, 8.4), Vector3(x + 0.06, 3.6, 8.52), Color(0.45, 0.33, 0.2))
		kit.box(Vector3(x - 1.0, 3.3, 8.38), Vector3(x + 0.7, 4.5, 8.46), Color(0.96, 0.8, 0.12), false)
		for yaw: float in [0.0, PI]:
			var s := 1.0 if yaw == 0.0 else -1.0
			var z := 8.42 + s * 0.05
			kit.text(PrivateIsles.isle_name(PrivateIsles.isle_of(id)), Vector3(x - 0.15, 4.2, z), 0.26, Color(0.08, 0.08, 0.1), yaw, 60.0, false, 1.6)
			kit.text("Место для марины" if own else "ОСТРОВ ПРОДАЁТСЯ", Vector3(x - 0.15, 3.86, z), 0.2, Color(0.08, 0.08, 0.1), yaw, 60.0, false, 1.6)
			if not own:
				kit.text("$" + Life.fmt(PrivateIsles.price(PrivateIsles.isle_of(id))), Vector3(x - 0.15, 3.54, z), 0.26, Color(0.65, 0.08, 0.08), yaw, 80.0, false, 1.6)
		return
	var c := Color(0.55, 0.42, 0.28)
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			kit.box(Vector3(sx * w - 0.07, 0, sz2 * d - 0.07), Vector3(sx * w + 0.07, 1.1, sz2 * d + 0.07), c)
	if sz != "run":
		kit.beam(Vector3(-w, 0.9, -d), Vector3(w, 0.9, -d), 0.03, Color(0.9, 0.88, 0.8), "matte")
		for sx2: float in [-1.0, 1.0]:
			kit.beam(Vector3(sx2 * w, 0.9, -d), Vector3(sx2 * w, 0.9, d), 0.03, Color(0.9, 0.88, 0.8), "matte")
	kit.box(Vector3(2.94, 0, d - 0.06), Vector3(3.06, 1.5, d + 0.06), c)
	kit.box(Vector3(2.0, 1.2, d + 0.06), Vector3(4.0, 2.0, d + 0.12), Color(0.95, 0.95, 0.9), false)
	kit.text("Участок %d" % (int(id.get_slice(".", 1)) + 1), Vector3(3.0, 1.75, d + 0.13), 0.28, Color(0.1, 0.1, 0.12), 0.0, 50.0, false, 1.9)
	kit.text(PrivateIsles.SIZE_NAMES[sz], Vector3(3.0, 1.4, d + 0.13), 0.2, Color(0.3, 0.3, 0.34), 0.0, 50.0, false, 1.9)

static func empty(kit: BuildKit, p: Dictionary, own: bool, _id: String) -> void:
	var w := float(p["w"])
	var d := float(p["d"])
	kit.flat(Rect2(-w * 0.5, -d * 0.5, w, d), 0.03, Color(0.42, 0.37, 0.29), "matte", 0.5)
	kit.paint(Rect2(-7.0, d * 0.5 - 0.02, 14.0, float(p["apron"])), 0.045, Color(0.3, 0.3, 0.31))
	# worn tracks and a few heaps of earth
	for k in 5:
		kit.paint(Rect2(-w * 0.4 + k * w * 0.17, -d * 0.35 + (k % 3) * d * 0.2, 9.0, 6.0), 0.036, Color(0.36, 0.31, 0.24))
	if own:
		for q: Vector3 in [Vector3(-w * 0.3, 0, -d * 0.3), Vector3(w * 0.28, 0, -d * 0.25)]:
			kit.ball(q, Vector3(4.5, 1.7, 3.6), Color(0.38, 0.32, 0.24))
	# a fence of mesh with a gap for the way in
	for sd: float in [-1.0, 1.0]:
		_fence(kit, Vector3(sd * 8.5, 0, d * 0.5 - 0.5), Vector3(sd * (w * 0.5 - 0.5), 0, d * 0.5 - 0.5))
		_fence(kit, Vector3(sd * (w * 0.5 - 0.5), 0, d * 0.5 - 0.5), Vector3(sd * (w * 0.5 - 0.5), 0, -d * 0.5 + 0.5))
	_fence(kit, Vector3(-w * 0.5 + 0.5, 0, -d * 0.5 + 0.5), Vector3(w * 0.5 - 0.5, 0, -d * 0.5 + 0.5))

static func _fence(kit: BuildKit, a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	var n := int(l / 4.0)
	for k in n + 1:
		var q := a.lerp(b, float(k) / n)
		kit.cyl(q, q + Vector3(0, 1.9, 0), 0.035, Color(0.6, 0.62, 0.64), "metal", 5)
	for y: float in [0.35, 1.1, 1.85]:
		kit.beam(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.03, Color(0.6, 0.62, 0.64))
	if kit.col != null:
		var mid := (a + b) * 0.5
		kit.col.add_box(kit.xf * Transform3D(Basis(), mid + Vector3(0, 1.0, 0)), Vector3(maxf(absf(b.x - a.x), 0.12), 2.0, maxf(absf(b.z - a.z), 0.12)))

static func sale_board(kit: BuildKit, p: Dictionary, id: String) -> void:
	var x := 11.5
	var z := float(p["d"]) * 0.5 - 2.2
	var made := Land.offer(id)
	for sx: float in [-2.0, 2.0]:
		kit.box(Vector3(x + sx - 0.08, 0, z - 0.08), Vector3(x + sx + 0.08, 4.4, z + 0.08), Color(0.45, 0.33, 0.2))
	kit.box(Vector3(x - 2.6, 1.7, z - 0.06), Vector3(x + 2.6, 4.4, z + 0.06), Color(0.96, 0.8, 0.12), false)
	for yaw: float in [0.0, PI]:
		var s := 1.0 if yaw == 0.0 else -1.0
		kit.text("ПРОДАЁТСЯ", Vector3(x, 3.85, z + s * 0.08), 0.62, Color(0.08, 0.08, 0.1), yaw, 200.0, false, 4.7)
		kit.text(Land.kind_name(String(made.get("kind", ""))), Vector3(x, 3.15, z + s * 0.08), 0.42, Color(0.08, 0.08, 0.1), yaw, 130.0, false, 4.7)
		kit.text("$" + Life.fmt(Land.price(id)), Vector3(x, 2.35, z + s * 0.08), 0.62, Color(0.65, 0.08, 0.08), yaw, 200.0, false, 4.7)

# ------------------------------------------------------------------ menus on the spot
func _land_text(id: String) -> String:
	if not Land.owned(id):
		if PrivateIsles.is_site(id):
			return "Купить весь остров: %s" % PrivateIsles.isle_name(PrivateIsles.isle_of(id))
		var o := Land.offer(id)
		if CityGrow.busy(id):
			return "Стройка: %s" % String(CityGrow.site(id)["who"])
		return "%s: осмотреть и купить" % (Land.kind_name(String(o["kind"])) if not o.is_empty() else "Участок")
	return "Построить здание" if Land.kind_of(id) == "" else ""

func land_menu(id: String) -> void:
	var items := []
	if not Land.owned(id) and PrivateIsles.is_site(id):
		var il := PrivateIsles.isle_of(id)
		items.append({"text": "Участков для строительства: %d" % PrivateIsles.sites(il).size(), "act": Callable(), "disabled": true})
		items.append({"text": "Купить остров за $%s" % Life.fmt(PrivateIsles.price(il)), "act": func() -> void:
			var e := PrivateIsles.buy(il)
			world.hud.notify(e if e != "" else "Остров ваш: стройте что хотите!", 4.0, Color(1, 0.5, 0.4) if e != "" else Color(0.5, 1, 0.6))
			if e == "":
				Audio.play("cash")
				world.hud.close_menu()})
	elif not Land.owned(id):
		var o := Land.offer(id)
		var p := Land.place(id)
		items.append({"text": "Участок %d × %d м, земля $%s" % [int(p["w"]), int(p["d"]), Life.fmt(int(Land.row(id)[4]))], "act": Callable(), "disabled": true})
		if not o.is_empty():
			items.append({"text": "%s «%s» — готовое здание" % [Land.kind_name(String(o["kind"])), o["name"]], "act": Callable(), "disabled": true})
		if CityGrow.busy(id):
			var s := CityGrow.site(id)
			items.append({"text": "%s строит: %s «%s», готово %d %%" % [s["who"], Lang.t(String(Firm.KINDS[s["b"]["kind"]]["name"])).to_lower(), s["b"]["name"], int(CityGrow.part(id) * 100.0)], "act": Callable(), "disabled": true})
			items.append({"text": "Продаётся, когда будет достроено", "act": Callable(), "disabled": true})
			world.hud.open_menu(Land.plot_name(id), items)
			return
		items.append({"text": "Купить за $%s" % Life.fmt(Land.price(id)), "act": func() -> void:
			var e := Land.buy(id)
			world.hud.notify(e if e != "" else "Теперь это ваше: «%s»!" % Land.plot_name(id), 4.0, Color(1, 0.5, 0.4) if e != "" else Color(0.5, 1, 0.6))
			if e == "":
				Audio.play("cash")
				world.hud.close_menu()
				if Land.kind_of(id) == "":
					land_menu(id)})
	elif Land.kind_of(id) == "":
		for k in ([] if PrivateIsles.is_site(id) or Land.place(id).has("size") else ["dealer", "factory", "parking"]) + Firm.kinds_for(id):
			var kind: String = k
			items.append({"text": "Построить: %s" % Land.kind_name(kind).to_lower(), "act": func() -> void:
				world.hud.close_menu()
				BuildPanel.open(world, id, kind)})
		if not PrivateIsles.is_site(id):
			items.append({"text": "Продать участок за $%s" % Life.fmt(Land.value(id)), "act": func() -> void:
				world.hud.close_menu()
				var e := Land.sell(id)
				world.hud.notify(e if e != "" else "Участок продан.", 3.5)})
	world.hud.open_menu(Land.plot_name(id), items)

func open_desk(id: String) -> void:
	world.hud.open_phone("empire", "site_" + id)

func coffee() -> void:
	world.player.play_emote("eat", 2.0)
	world.hud.notify("Отличный кофе: +%d здоровья" % Game.heal(25.0), 2.5)

func panel(id: String) -> void:
	BuildPanel.open(world, id, Land.kind_of(id))

# ------------------------------------------------------------------ festivals in the evening, towers seen from afar
var _boom := 0.0

func _party(delta: float) -> void:
	var f := CityGrow.fest()
	if f.is_empty() or not sites.has(String(f["plot"])) or String(sites[f["plot"]]["kind"]) != "fest":
		return
	if Game.time_hours < 20.5 and Game.time_hours > 1.0 or world.interactions.inside != null:
		return
	_boom -= delta
	if _boom <= 0.0:
		_boom = randf_range(1.2, 3.2)
		var fr := Land.frame(String(f["plot"]))
		GrowBuild.firework(self, fr * Vector3(randf_range(-22, 22), randf_range(38, 60), -float(Land.place(String(f["plot"]))["d"]) * 0.5 - 12.0))

var _far := {}                   # plot -> [height, MeshInstance3D]
var _far_t := 0.0

## a skyscraper is seen over half of the city: a plain block stands there where the real one is not built up
func _far_towers() -> void:
	_far_t -= 1.0
	if _far_t > 0.0:
		return
	_far_t = 45.0
	for id: String in Land.ids():
		var b := Land.building(id)
		var h := 0.0
		if Tower.is_one(b):
			h = Tower.height(b)
		elif CityGrow.busy(id) and Tower.is_one(CityGrow.site(id)["b"]):
			h = Tower.height(CityGrow.site(id)["b"]) * CityGrow.part(id)
		if absf(h - float((_far.get(id, [0.0, null]) as Array)[0])) > 0.5:
			if _far.has(id):
				(_far[id][1] as Node).queue_free()
				_far.erase(id)
			if h > 8.0:
				_far[id] = [h, _far_block(id, h, Color(String(b["look"]["wall"])) if b.has("look") else GrowBuild.CONC)]
		if _far.has(id):
			(_far[id][1] as Node3D).visible = not sites.has(id)

func _far_block(id: String, h: float, c: Color) -> MeshInstance3D:
	var mb := MeshBuilder.new()
	mb.col = c.darkened(0.25).lerp(FirmTower.GLASS, 0.35)
	mb.add_box(Vector3(-13, 0, -13), Vector3(13, h, 13))
	mb.col = c
	var y := 8.0
	while y < h - 2.0:
		mb.add_box(Vector3(-13.3, y, -13.3), Vector3(13.3, y + 1.2, 13.3))
		y += 7.0
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, BuildKit.mat("matte"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Land.frame(id) * Transform3D(Basis(), Vector3(0, 0, -float(Land.place(id)["d"]) * 0.5 + 23.0))
	add_child(mi)
	return mi
