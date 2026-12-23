extends "res://scripts/core/resort_test.gd"
## Tests of the national park: --autotest=nat_…

const NAT := ["nat_num", "nat_walk", "nat_trail", "nat_ui"]

func _groups() -> Array:
	if mode == "nat_trail" and OS.get_environment("RUN") == "":
		return ["nat_trail"]
	return NAT + ([mode] if mode in ["nat_shots", "nat_find"] else [])

func _nat_all() -> void:
	for t: String in NatPark.TORDER:
		if not NatPark.open(t):
			_ok(NatPark.lay(t))
	for p: String in NatPark.ORDER:
		while NatPark.lv(p) < (NatPark.PARTS[p][2] as Array).size():
			_ok(NatPark.build(p))

func _nat_num() -> void:
	_check("none", not NatPark.has() and NatPark.worth() == 0 and NatPark.book().is_empty() and NatPark.upkeep() == 0 and NatPark.guests() == 0.0, "")
	NatPark.tick(1.0)
	NatPark.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", NatPark.found("Туман") != "" and not NatPark.has(), "")
	Game.money = 2000000000
	_ok(NatPark.found("Туман"))
	print("LINE start: guests %d, net %d" % [int(NatPark.guests()), NatPark.net()])
	_check("start_pays", NatPark.net() > 0, str(NatPark.net()))
	_check("twice", NatPark.lay("whale") != "", "")
	_nat_all()
	_check("best", NatPark.build("shuttle") != "", "")
	for h in 700:
		NatPark.tick(1.0)
	var top := 0
	var at_ := 0
	for f in range(5, 121, 5):
		NatPark.set_fee(f)
		if NatPark.net() > top:
			top = NatPark.net()
			at_ = f
	NatPark.set_fee(at_)
	var days := int(NatPark.st()["paid"]) / maxi(top, 1)
	print("LINE all: ticket %d (fair %d), guests %d, calm %d, net %d, paid %d: %d days" % [at_, int(NatPark.fair()), int(NatPark.guests()), int(float(NatPark.st()["calm"])), top, int(NatPark.st()["paid"]), days])
	_check("price_matters", at_ > 20 and at_ < 115, str(at_))
	_check("pays_back", days > 70 and days < 230, str(days))
	var c0 := NatPark.calm_goal()
	NatPark.st()["parts"]["ranger"] = 0
	_check("rangers_help", NatPark.calm_goal() < c0 - 10.0, "%.0f %.0f" % [c0, NatPark.calm_goal()])
	NatPark.st()["parts"]["ranger"] = 3
	_check("photo", NatPark.photo("deer") and not NatPark.photo("deer"), "")
	NatPark.st()["day"] = NatPark._zero()
	NatPark.tick(24.0)
	var m0 := Game.funds()
	NatPark.daily()
	_check("paid_out", Game.funds() > m0 + 50000, str(Game.funds() - m0))
	for t: String in NatPark.TORDER:
		var steep := 0.0
		var w2 := NatPark.way(t)
		for i in w2.size() - 1:
			steep = maxf(steep, absf(w.gen.surface_at(w2[i + 1].x, w2[i + 1].y) - w.gen.surface_at(w2[i].x, w2[i].y)) / w2[i].distance_to(w2[i + 1]))
		for i in w2.size() - 1:
			var g0 := (w.gen.surface_at(w2[i + 1].x, w2[i + 1].y) - w.gen.surface_at(w2[i].x, w2[i].y)) / w2[i].distance_to(w2[i + 1])
			if absf(g0) > 0.6:
				print("LINE steep %s %d of %d: %s %s %.1f %.2f" % [t, i, w2.size(), w2[i], w2[i + 1], w.gen.surface_at(w2[i].x, w2[i].y), g0])
		print("LINE trail %s: %d m, steepest %.2f" % [t, int(NatPark.length(t)), steep])
		_check("walkable_" + t, steep < 0.8, "%.2f" % steep)
	var bef := [NatPark.worth(), int(NatPark.guests()), NatPark.st()["photos"]]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [NatPark.worth(), int(NatPark.guests()), NatPark.st()["photos"]], str(bef))

func _nat_walk() -> void:
	await _to_isle(NatPark.ID, w.natpark)
	_check("there", w.is_there(NatPark.ID), str(pl.global_position))
	w.teleport(w.natpark.on(NatParkWorld.GATE + Vector2(-6.4, 2.0), 0.5), 0.0)
	await _secs(1.0)
	_check("for_sale", _prompt_text().contains("8 000 000"), _prompt_text())
	_ok(NatPark.found("Туман"))
	_nat_all()
	await _secs(1.5)
	for i in 3:
		w.teleport(w.natpark.on(NatParkWorld.TOWERS[i] + Vector2(0, 3.8), 0.5), 0.0)
		await _secs(1.0)
		_check("tower_%d" % i, _prompt_text().contains("вышку"), _prompt_text())
		await _key_use()
		await _secs(1.8)
		_check("top_%d" % i, pl.is_on_floor() and pl.global_position.y > w.natpark.on(NatParkWorld.TOWERS[i]).y + 11.0, str(pl.global_position))
		await _key_use()
		await _secs(1.8)
		_check("down_%d" % i, pl.is_on_floor() and pl.global_position.y < w.natpark.on(NatParkWorld.TOWERS[i]).y + 3.0, str(pl.global_position))
	for q: Array in [["camp", NatParkWorld.CAMP + Vector2(1.6, 1.6), "костра"], ["lodge", NatParkWorld.LODGE + Vector2(-8, 8), "выспаться"], ["centre", NatParkWorld.HOUSE + Vector2(0, 6.6), "Альбом"], ["car0", (NatPark.STATIONS[0][1] as Vector2) + Vector2(-7, 6.6), "Электрокар"], ["car4", (NatPark.STATIONS[4][1] as Vector2) + Vector2(-7, 6.6), "Электрокар"]]:
		w.teleport(w.natpark.on(q[1], 0.8), 0.0)
		await _secs(1.0)
		_check("at_" + String(q[0]), _prompt_text().contains(q[2]) and pl.is_on_floor(), "%s %s" % [_prompt_text(), pl.global_position])
	# the animals: creep up, take a picture, scare it
	for b: String in NatPark.BORDER:
		var o: Dictionary = w.natpark._beasts.filter(func(x: Dictionary) -> bool: return String(x["kind"]) == b)[0]
		w.teleport(w.natpark.on((o["p"] as Vector2) + Vector2(12.0, 0), 0.5), 0.0)
		await _secs(1.0)
		_check("sees_" + b, _prompt_text().contains("Сфотографировать"), _prompt_text())
		await _key_use()
		await _secs(0.3)
	_check("album", (NatPark.st()["photos"] as Array).size() >= 4, str(NatPark.st()["photos"]))
	var de: Dictionary = w.natpark._beasts[0]
	w.teleport(w.natpark.on((de["p"] as Vector2) + Vector2(3.0, 0), 0.5), 0.0)
	await _secs(2.5)
	_check("runs_away", Vector2(pl.global_position.x, pl.global_position.z).distance_to(de["p"]) > 9.0, "%.0f m" % Vector2(pl.global_position.x, pl.global_position.z).distance_to(de["p"]))
	w.teleport(w.natpark.on(NatParkWorld.FLIGHT + Vector2(0, 4.2), 0.7), 0.0)
	await _secs(1.0)
	_check("balloon", _prompt_text().contains("шаре"), _prompt_text())
	await _key_use()
	var hi := 0.0
	for i2 in 106:
		await _secs(1.0)
		if pl.ride == null:
			break
		hi = maxf(hi, pl.global_position.y - w.gen.surface_at(pl.global_position.x, pl.global_position.z))
	_check("flew", hi > 60.0 and pl.ride == null and pl.is_on_floor(), "%.0f m up" % hi)

## walks a whole trail by itself: straight at the next marker
func _nat_trail() -> void:
	await _to_isle(NatPark.ID, w.natpark)
	_ok(NatPark.found("Туман"))
	_nat_all()
	await _secs(1.5)
	for t: String in ([OS.get_environment("RUN")] if OS.get_environment("RUN") != "" else NatPark.TORDER):
		w.teleport(w.natpark.on(NatPark.point(t, 3.0), 0.5), 0.0)
		await _secs(1.2)
		_check("start_" + t, _prompt_text().contains("тропу"), _prompt_text())
		await _key_use()
		await _secs(0.4)
		var tm := 0.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		var along := 6.0
		var stuck := 0.0
		while tm < 420.0 and not w.natpark.walk.is_empty():
			var me := Vector2(pl.global_position.x, pl.global_position.z)
			while along < NatPark.length(t) and NatPark.point(t, along).distance_to(me) < 7.0:
				along += 4.0
			var d := NatPark.point(t, along) - me
			pl.yaw = atan2(-d.x, -d.y)
			var before := pl.global_position
			await _secs(0.25)
			tm += 0.25
			stuck = stuck + 0.25 if pl.global_position.distance_to(before) < 0.25 else 0.0
			if stuck > 1.0:
				Input.action_press("jump")
				await _secs(0.1)
				Input.action_release("jump")
			if stuck > 8.0:
				break
		Input.action_release("move_forward")
		Input.action_release("sprint")
		_check("walked_" + t, (NatPark.st()["best"] as Dictionary).has(t), "%.0f s, %d m of %d, at %s" % [tm, int(along), int(NatPark.length(t)), pl.global_position])

## finds good trails (run by hand: --autotest=nat_find): the shortest way that is never steep
func _nat_find() -> void:
	const S := 8.0
	for q: Array in [["tower strip", Vector2(-10880, -9420), 6.0, 90.0], ["tower fork", Vector2(-11460, -9560), 6.0, 90.0], ["tower ridge", Vector2(-10580, -10470), 6.0, 90.0], ["camp", Vector2(-11404, -9480), 14.0, 90.0], ["lodge", Vector2(-11600, -9735), 24.0, 60.0], ["centre", Vector2(-10420, -9110), 9.0, 45.0], ["gate", Vector2(-10400, -9090), 6.0, 25.0], ["balloon", Vector2(-10420, -9150), 8.0, 70.0],
			["fork", Vector2(-11404, -9504), 7.0, 50.0], ["radar", Vector2(-10985, -10325), 7.0, 40.0], ["bunker", Vector2(-10215, -10680), 7.0, 40.0], ["village", Vector2(-11640, -9725), 7.0, 40.0], ["deer", Vector2(-10700, -9270), 26.0, 120.0], ["fox", Vector2(-11200, -9300), 20.0, 150.0], ["bear", Vector2(-11480, -9960), 20.0, 120.0], ["goat", Vector2(-10760, -10420), 20.0, 120.0], ["turtle", Vector2(-11320, -8968), 8.0, 40.0]]:
		var best := [1e9, Vector2.ZERO, 0.0]
		for a in 24:
			for r in range(0, int(q[3]) + 1, 5):
				var c: Vector2 = (q[1] as Vector2) + Vector2(cos(a * TAU / 24.0), sin(a * TAU / 24.0)) * r
				var lo := 1e9
				var hi := -1e9
				for b in 12:
					for r2: float in [0.0, float(q[2]) * 0.5, float(q[2])]:
						var y0 := w.gen.surface_at(c.x + cos(b * TAU / 12.0) * r2, c.y + sin(b * TAU / 12.0) * r2)
						lo = minf(lo, y0)
						hi = maxf(hi, y0)
				if lo > 1.4 and hi - lo + r * 0.004 < float(best[0]):
					best = [hi - lo + r * 0.004, c, lo]
		print("LINE place %s: %s differs %.1f m, height %.1f" % [q[0], best[1], best[0], best[2]])
	var o := Vector2(-12300, -11400)
	var n := Vector2i(300, 330)
	var h := PackedFloat32Array()
	h.resize(n.x * n.y)
	for j in n.y:
		for i in n.x:
			h[j * n.x + i] = w.gen.surface_at(o.x + i * S, o.y + j * S)
	for t: Array in [["whale", [Vector2(-10404, -9104), Vector2(-10700, -9080), Vector2(-11292, -8992)]], ["village", [Vector2(-11668, -9800), Vector2(-11350, -10050)]], ["ridge", [Vector2(-11350, -10050), Vector2(-10985, -10325), Vector2(-10500, -10500), Vector2(-10215, -10680)]]]:
		var out := []
		for k in (t[1] as Array).size() - 1:
			var a := Vector2i(((t[1][k] as Vector2) - o) / S)
			var b := Vector2i(((t[1][k + 1] as Vector2) - o) / S)
			var cost := {a: 0.0}
			var from := {}
			var heap := [[0.0, a]]
			while not heap.is_empty():
				var bi := 0
				for q in heap.size():
					if float(heap[q][0]) < float(heap[bi][0]):
						bi = q
				var cur: Vector2i = heap[bi][1]
				heap.remove_at(bi)
				if cur == b:
					break
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-2, -1), Vector2i(1, 2), Vector2i(1, -2), Vector2i(-1, 2), Vector2i(-1, -2)]:
					var nx := cur + d
					if nx.x < 0 or nx.y < 0 or nx.x >= n.x or nx.y >= n.y:
						continue
					var ln := Vector2(d).length() * S
					var y := h[nx.y * n.x + nx.x]
					if y < 1.6:
						continue
					var s := absf(y - h[cur.y * n.x + cur.x]) / ln
					var c := float(cost[cur]) + ln * (1.0 + (s * 2.2) * (s * 2.2) * 3.0 + (60.0 if s > 0.5 else 0.0))
					if not cost.has(nx) or c < float(cost[nx]) - 0.001:
						cost[nx] = c
						from[nx] = cur
						heap.append([c + Vector2(nx - b).length() * S, nx])
			var way := [b]
			while from.has(way[0]) and way[0] != a:
				way.push_front(from[way[0]])
			for q2 in way.size():
				if q2 % 2 == 0 or q2 == way.size() - 1:
					var p := o + Vector2(way[q2]) * S
					if out.is_empty() or (out[-1] as Vector2).distance_to(p) > 12.0:
						out.append(p)
		var txt := ""
		for p2: Vector2 in out:
			txt += "%d, %d, " % [int(p2.x), int(p2.y)]
		print("LINE way %s: %s" % [t[0], txt])

func _nat_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "natpark")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, "")
	_ok(NatPark.found("Туман"))
	w.hud.open_phone("firm", "natpark")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 22, str(ph.body.get_child_count()))
	w.hud._close_overlay()

func _nat_shots() -> void:
	Game.time_hours = 11.0
	Game.life["phone"]["dnd"] = true
	await _to_isle(NatPark.ID, w.natpark)
	_ok(NatPark.found("Туманный берег"))
	_nat_all()
	await _secs(2.0)
	var n := w.natpark
	await _view("00_gate", n.on(NatParkWorld.GATE + Vector2(16, 26), 8.0) + Vector3(0, 3, 0), n.on(NatParkWorld.GATE + Vector2(-12, -8), 2.5), 75.0)
	w.teleport(n.on(NatParkWorld.CAMP + Vector2(6, 6), 0.5), 0.0)
	await _secs(2.0)
	await _view("01_camp", n.on(NatParkWorld.CAMP + Vector2(18, 16), 6.0), n.on(NatParkWorld.CAMP, 0.6), 70.0)
	w.teleport(n.on(Vector2(-10700, -9323), 0.5), 0.0)
	await _secs(2.0)
	var de: Vector2 = n._beasts[0]["p"]
	await _view("02_deer", n.on(de + Vector2(7, 4), 1.7), n.on(de, 0.9), 55.0)
	w.teleport(n.on(NatParkWorld.TOWERS[1], 13.0), 0.0)
	await _secs(2.0)
	await _view("03_tower", n.on(NatParkWorld.TOWERS[1] + Vector2(22, 18), 9.0), n.on(NatParkWorld.TOWERS[1], 8.0), 70.0)
	w.teleport(n.on(NatParkWorld.LODGE + Vector2(-8, 14), 0.5), 0.0)
	await _secs(2.0)
	await _view("04_lodge", n.on(NatParkWorld.LODGE + Vector2(-24, 26), 8.0), n.on(NatParkWorld.LODGE + Vector2(6, 4), 2.0), 70.0)
	n._fly()
	await _secs(40.0)
	await _shot("05_balloon")
	pl.ride.next_camera()
	await _secs(1.0)
	await _shot("06_balloon")
