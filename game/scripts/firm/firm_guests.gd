class_name FirmGuests
extends RefCounted
## Visitors of the enterprises while the player is there: they come in from the street, walk along the net of paths that
## the building has (FirmBuild), queue, look at the cars, sit down to eat, ride, talk, and go home again. How many there
## are follows from Firm.here(); what they leave is counted by Firm.tick() whether anybody looks or not.

const SAY := {"look": ["Вот это машина!", "Интересно, сколько она стоит?", "Такую бы мне…", "Сфотографируй меня с ней!"], "eat": ["Очень вкусно!", "Можно счёт?", "Тут всегда так хорошо готовят?", "Попробуй десерт!"],
	"ride": ["Я первый!", "А это не страшно?", "Ещё раз хочу!", "Держись крепче!"], "shop": ["Беру!", "А есть побольше?", "Сколько это стоит?", "Дома покажу — обзавидуются."], "pool": ["Водичка тёплая!", "Вот это отпуск!", "Не забудь крем от солнца."],
	"sun": ["Какое море!", "Останемся ещё на день?", "Солнце сегодня что надо."], "sea": ["Красивые яхты!", "Мне бы такую…", "Пахнет морем."], "desk": ["Здравствуйте, у нас бронь.", "Два билета, пожалуйста.", "А скидки есть?"],
	"bid": ["Ставлю ещё!", "Эта будет моей.", "Слишком дорого…", "Кто это так поднимает цену?"], "lab": ["И это всё придумали здесь?", "Когда это будет в продаже?", "Не трогай, тут всё под током!"], "fix": ["Когда будет готово?", "Стучит что-то справа…", "Поставьте диски получше!"],
	"fish": ["Смотри, какая огромная!", "Она мне улыбнулась!", "Как красиво светятся…", "А акулы нас видят?"], "show": ["Браво!", "Вот это прыжок!", "Невероятно!"], "garden": ["Как пахнет!", "Хочу такой же дома.", "Бабочка села на руку!", "Тишина…"],
	"study": ["Завтра экзамен…", "Ты сделал домашнее?", "Кто понял последнюю лекцию?", "После пар — на пляж!"], "film": ["Это настоящий актёр!", "Тише, снимают!", "Хочу в кино!"], "tv": ["Нас покажут?", "Помаши в камеру!", "Она в жизни ещё красивее."], "wear": ["Мне идёт?", "А другой цвет есть?", "Беру всё!"],
	"gadget": ["Какой тонкий!", "А батареи надолго хватает?", "Хочу такого робота."],
	"spa": ["Как легко дышится…", "Усталость как рукой сняло."], "dance": ["Обожаю эту песню!", "Танцуем!"], "": ["Хорошее место.", "Надо приехать сюда ещё раз.", "Куда теперь?", "Друзьям расскажу!"]}

var ew: EmpireWorld
var _r := RandomNumberGenerator.new()

func _init(e: EmpireWorld) -> void:
	ew = e
	_r.randomize()

static func most() -> int:
	var c := int(Settings.ped_count())
	return 4 if c < 16 else (8 if c < 30 else 13)

func tick(delta: float) -> void:
	for id: String in ew.sites:
		var s: Dictionary = ew.sites[id]
		if not Firm.is_kind(String(s["kind"])) or Land.kind_of(id) != String(s["kind"]):
			continue
		if not near(id):
			if not (s["guests"] as Array).is_empty():
				leave(s)
			continue
		_site(id, s, delta)

func near(id: String) -> bool:
	return ew.world.interactions.inside == null and ew.sites.has(id) and ew.dist(id) < 85.0

func leave(s: Dictionary) -> void:
	for g: Dictionary in s["guests"]:
		var p: Variant = g["ped"]
		if is_instance_valid(p) and ew.world.peds.peds.has(p) and (p as Ped).mission_tag == "guest":
			ew.world.peds.recycle(p)
	(s["guests"] as Array).clear()

func _site(id: String, s: Dictionary, delta: float) -> void:
	var list: Array = s["guests"]
	var info: Dictionary = s["info"]
	if (info["spots"] as Array).is_empty():
		return
	var want := mini(Firm.here(id), mini(most(), (info["spots"] as Array).size()))
	var first := float(s["seen"]) < 0.0
	s["seen"] = 1.0
	s["wait"] = float(s.get("wait", 0.0)) - delta
	if first:
		for k in want:
			_come(id, s, true)
	elif list.size() < want and float(s["wait"]) <= 0.0:
		s["wait"] = 3.5
		_come(id, s, false)
	for g: Dictionary in list.duplicate():
		if not _guest(id, s, g, delta):
			list.erase(g)

func _free(s: Dictionary) -> int:
	var sp: Array = s["info"]["spots"]
	var used := {}
	for g: Dictionary in s["guests"]:
		used[int(g.get("spot", -1))] = true
	for k in 12:
		var i := _r.randi() % sp.size()
		if not used.has(i):
			return i
	return -1

func _come(id: String, s: Dictionary, already: bool) -> void:
	var i := _free(s)
	if i < 0:
		return
	var info: Dictionary = s["info"]
	var nav: AStar3D = info["nav"]
	var fr: Transform3D = (s["kit"] as BuildKit).xf
	var sp: Dictionary = info["spots"][i]
	var gate: int = info["gate"]
	var ways := nav.get_point_connections(gate)
	var from := gate
	for w in ways:
		if w > gate and w <= gate + 2 and _r.randf() < 0.6:
			from = w                 # (one of the two ends of the pavement)
	var at: Vector3 = sp["p"] if already else nav.get_point_position(from)
	var look := Humanoid.random_look(_r)
	if String(sp["k"]) in ["pool", "sun"] or String(s["kind"]) == "beach":
		look["sleeves"] = 0
		look["legs"] = 0
	var ped := ew.world.peds.spawn_npc(fr * at, look, "guest")
	ped.floor_y = (fr * at).y
	ped.y_off = 0.0
	ped.speed = _r.randf_range(1.15, 1.6)
	var g := {"ped": ped, "spot": i, "node": int(sp["n"]) if already else from, "left": _r.randi_range(1, 4), "t": 0.0, "mode": "go", "path": [], "said": false, "a": fr * at, "out": false}
	(s["guests"] as Array).append(g)
	if already:
		_stay(g, ped, sp, fr)
	else:
		_way(s, g, i)

## the path along the net to a spot (-1: home)
func _way(s: Dictionary, g: Dictionary, i: int) -> void:
	var info: Dictionary = s["info"]
	var nav: AStar3D = info["nav"]
	var fr: Transform3D = (s["kit"] as BuildKit).xf
	var goal: int = int(info["spots"][i]["n"]) if i >= 0 else int(info["gate"])
	var pts := nav.get_point_path(int(g["node"]), goal)
	var path := []
	for q in pts:
		path.append(fr * (q + Vector3(_r.randf_range(-0.5, 0.5), 0, _r.randf_range(-0.5, 0.5))))
	if i >= 0:
		path.append(fr * (info["spots"][i]["p"] as Vector3))
	else:
		var nb := nav.get_point_connections(goal)
		if not nb.is_empty():
			path.append(fr * nav.get_point_position(nb[0]))
	g["node"] = goal
	g["spot"] = i
	g["path"] = path
	g["mode"] = "go"
	g["out"] = i < 0
	var ped: Ped = g["ped"]
	ped.play("idle")
	_next(g, ped)

func _next(g: Dictionary, ped: Ped) -> void:
	g["a"] = ped.global_position
	var q: Vector3 = (g["path"] as Array).pop_front()
	g["b"] = q
	Shoppers._to(ped, Vector3(q.x, ped.global_position.y, q.z))

func _stay(g: Dictionary, ped: Ped, sp: Dictionary, fr: Transform3D) -> void:
	g["mode"] = "stay"
	g["t"] = (float(sp["t"]) if float(sp["t"]) > 0.0 else 12.0) * _r.randf_range(0.7, 1.5)
	g["said"] = _r.randf() > 0.55
	var q := fr * (sp["p"] as Vector3)
	ped.state = Ped.S.IDLE
	ped.timer = 1e9
	ped.floor_y = q.y
	ped.global_position = q
	ped.rotation.y = fr.basis.get_euler().y + float(sp["yaw"])
	ped.face_dir = -ped.global_basis.z
	ped.play(String(sp["anim"]))

func _guest(_id: String, s: Dictionary, g: Dictionary, delta: float) -> bool:
	var pv: Variant = g["ped"]
	if not is_instance_valid(pv) or not ew.world.peds.peds.has(pv) or (pv as Ped).mission_tag != "guest" or not (pv as Ped).state in [Ped.S.IDLE, Ped.S.GOTO, Ped.S.TALK]:
		# frightened or hurt: he runs as everybody does
		if is_instance_valid(pv) and ew.world.peds.peds.has(pv) and (pv as Ped).mission_tag == "guest":
			(pv as Ped).mission_tag = ""
			(pv as Ped).floor_y = NAN
			(pv as Ped).y_off = 0.15
		var b := Land.site(String(_id))
		if b.has("rep"):
			b["rep"] = maxf(5.0, float(b["rep"]) - 1.0)
		return false
	var ped: Ped = pv
	var info: Dictionary = s["info"]
	match String(g["mode"]):
		"go":
			var a: Vector3 = g["a"]
			var q: Vector3 = g["b"]
			var l := Vector2(q.x - a.x, q.z - a.z).length()
			var f := clampf(Vector2(ped.global_position.x - a.x, ped.global_position.z - a.z).length() / maxf(l, 0.1), 0.0, 1.0)
			ped.floor_y = lerpf(a.y, q.y, f)
			if ped.state == Ped.S.IDLE:
				if not (g["path"] as Array).is_empty():
					_next(g, ped)
				elif bool(g["out"]):
					ew.world.peds.recycle(ped)
					return false
				else:
					_stay(g, ped, info["spots"][int(g["spot"])], (s["kit"] as BuildKit).xf)
		"stay":
			g["t"] = float(g["t"]) - delta
			if not bool(g["said"]) and float(g["t"]) < 6.0 and ped.global_position.distance_to(ew.world.player.global_position) < 14.0:
				g["said"] = true
				var l2: Array = SAY.get(String(info["spots"][int(g["spot"])]["k"]), SAY[""])
				ew.world.peds.show_bubble(ped, Lang.t(String(l2[_r.randi() % l2.size()])))
			if float(g["t"]) <= 0.0:
				g["left"] = int(g["left"]) - 1
				var i := _free(s) if int(g["left"]) > 0 else -1
				_way(s, g, i)
	return true
