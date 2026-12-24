class_name Interactions
extends Node3D
## Doors, markers, interiors, shops and services.

const DOOR_TYPES := ["food", "store", "bar", "club", "clothes", "guns", "dealer", "hotel", "hospital", "police", "bank", "mall", "tower",
	"property", "marina", "hangar", "carwash", "taxi_co", "autoshop", "gas", "jobcenter", "metro",
	"atm", "office", "garage", "biz", "fun"]
const DEALER_STOCK := {
	"dealer_midtown": ["kronos", "bison", "strela", "vesper", "volt", "phantom", "grizzly", "skat", "chopper"],
	"dealer_rust": ["bee", "mirado", "farmer", "courier", "ranger", "taxi", "bmx"],
	"marina": ["jetski", "mako"],
	"hangar": ["kolibri", "albatros"],
}
const FOOD := [["Бургер «Двойной»", 9, 30], ["Пицца «Маргарита»", 12, 40], ["Суши-сет", 22, 55], ["Тако", 6, 25], ["Кофе", 4, 10], ["Газировка", 2, 5]]
const STORE := [["Сэндвич", 5, 20], ["Энергетик", 4, 8], ["Аптечка", 120, 100], ["Чипсы", 2, 5], ["Вода", 1, 4]]
const BAR := [["Лимонад", 4, 5], ["Мохито (б/а)", 8, 10], ["Фирменный коктейль", 15, 15]]
const COLORS := [["Красный", "b3261e"], ["Чёрный", "151515"], ["Белый", "eeeeee"], ["Синий", "2a4fa0"], ["Зелёный", "2e7d32"], ["Жёлтый", "f2c12e"],
	["Оранжевый", "e8741a"], ["Фиолетовый", "6a2f8f"], ["Розовый", "e05a9b"], ["Серый", "777a80"], ["Бежевый", "c8b48a"], ["Бирюзовый", "1f9e9e"]]

var gen: WorldGen
var inside = null           # current interior dict
var _interior_cache := {}
var _interior_npcs: Array = []
var _markers: Array[MeshInstance3D] = []
var _t := 0.0
var current: Dictionary = {}  # current interactable {text, action, poi}
var _return_pos := Vector3.ZERO
var _return_yaw := 0.0
var _marker_mat: StandardMaterial3D
var _busy_since := -1
var _own_station := -1       # the player's radio station while the music of a bar or shop plays

## A transition is running (a door, going to sleep, a taxi, boarding the metro): pressing E again must not
## start another one. Two quick presses at an exit ran it twice, the second time on a room that was already
## gone, and the release build closed without a word.
func busy() -> bool:
	return _busy_since >= 0 and Time.get_ticks_msec() - _busy_since < 8000   # (never locked for good)

func set_busy(on: bool) -> void:
	_busy_since = Time.get_ticks_msec() if on else -1

func setup(g: WorldGen) -> void:
	gen = g
	PropertyCatalog.gen = g
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.albedo_color = Color(1.0, 0.85, 0.2, 0.55)
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.emission_enabled = true
	_marker_mat.emission = Color(1.0, 0.8, 0.2)
	for i in 12:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.9
		cyl.bottom_radius = 0.9
		cyl.height = 0.12
		m.mesh = cyl
		m.material_override = _marker_mat
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_markers.append(m)

## the rooms nobody is in (a phone short of memory)
func forget_rooms() -> void:
	if inside == null:
		_exit_tree()
		_interior_cache.clear()

func _exit_tree() -> void:
	for k in _interior_cache.keys():
		var root: Node = _interior_cache[k]["root"]
		if root.has_meta("collider"):
			(root.get_meta("collider") as StaticCollider).free_all()
		if root.get_parent() == null:
			root.free()

func world() -> GameWorld:
	return GameWorld.instance

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	var pl := world().player
	if pl == null:
		return
	current = {}
	var p := pl.global_position
	if world().life != null and world().life.fun.busy() and world().life.fun.game != "":
		return           # (a mini-game shows its own keys)
	if pl.ride != null:
		current = pl.ride.prompt()
		world().hud.set_prompt(current.get("text", ""), "interact")
		return
	if inside != null:
		for pt in inside["points"]:
			if (pt["pos"] as Vector3).distance_to(p) < 1.8:
				current = {"text": world().fuel.pay_text() if pt["action"] == "pay_fuel" else pt["text"], "action": pt["action"], "poi": inside["poi"]}
				if pt.has("cb"):
					current["cb"] = pt["cb"]
				break
		if inside.has("prompt"):
			current = (inside["prompt"] as Callable).call(p)
		_place_markers_interior()
	else:
		_place_markers(p, pl)
		var best := 99.0
		for poi in gen.pois:
			var t := String(poi["type"])
			if not t in DOOR_TYPES:
				continue
			var pp: Vector3 = poi.get("shop", poi["pos"]) if t == "gas" else poi["pos"]
			var d := pp.distance_to(p)
			if d > 40.0:
				continue
			if pl.vehicle:
				if t in ["autoshop", "dealer", "property", "carwash", "garage", "office"] and pl.vehicle.kind in ["car", "bike"]:
					var dd := d
					if t == "gas":
						dd = _nearest_pump(p)
					var vt := _vehicle_text(t, poi)
					# (a house that is not yours has no prompt here, yet E still put the car into its garage: gone)
					if vt != "" and dd < (9.0 if t != "gas" else 5.0) and dd < best:
						best = dd
						current = {"text": vt, "action": "veh_" + t, "poi": poi}
			elif d < (2.2 if t != "atm" else 1.7) and d < best and not bool(poi.get("open", false)):
				best = d
				current = {"text": _door_text(t, poi), "action": "door", "poi": poi}
		if current.is_empty() and pl.vehicle == null and _roof_lift().distance_to(p) < 2.5:
			current = {"text": "Спуститься на лифте", "action": "roof_down", "poi": gen.poi_by_id["kane_tower"]}
		if current.is_empty() and world().life != null:
			current = world().life.prompt(p, pl.vehicle == null)
		if current.is_empty() and pl.vehicle == null and world().streets != null:
			current = world().streets.prompt(p)
		# talk to pedestrians
		if current.is_empty() and pl.vehicle == null and not pl.aiming:
			var ped := world().peds.nearest_ped(p, 2.0)
			if ped and not ped.cop and ped.mission_tag in ["", "resident", "bus"] and ped.state in [Ped.S.WALK, Ped.S.IDLE, Ped.S.CHAT, Ped.S.WAIT_CROSS, Ped.S.TALK, Ped.S.BEACH, Ped.S.GOTO]:
				current = {"text": "Поговорить", "action": "talk", "ped": ped}
			elif ped and ped.mission_tag == "client" and ped.state != Ped.S.DEAD and world().empire.shoppers.can_talk(ped):
				current = {"text": "Помочь покупателю", "action": "life", "cb": world().empire.shoppers.talk.bind(ped)}
		# trains: boarding / waiting on a platform, getting off at a station
		if current.is_empty() and pl.vehicle == null and world().railway != null:
			var rt := world().railway.prompt_text()
			if rt != "":
				current = {"text": rt, "action": "rail"}
			elif not world().railway._surf_target().is_empty():
				current = {"text": "Зацепиться за поезд снаружи (опасно!)", "action": "", "key": "enter_vehicle"}
	if world().life != null and (world().life.furnisher.busy() or (world().life.city as CityLife).busy()):
		return      # (it shows its own hint)
	world().hud.set_prompt(current.get("text", ""), String(current.get("key", "interact")))

## the lift on the roof of the Kane tower (without the helicopter the only other way down was to jump)
func _roof_lift() -> Vector3:
	var kt: Dictionary = gen.poi_by_id.get("kane_tower", {})
	return (kt["roof"] as Vector3) + Vector3(6, 0, 6) if kt.has("roof") else Vector3.INF

func _nearest_pump(p: Vector3) -> float:
	var best := 999.0
	for pp in world().builder.landmarks.pump_points:
		best = minf(best, (pp as Vector3).distance_to(p))
	return best

func _door_text(t: String, poi: Dictionary) -> String:
	var name := String(poi["name"])
	match t:
		"metro":
			return "Спуститься в " + name
		"atm": return "Банкомат"
		"property", "office", "garage":
			var id := String(poi["id"])
			if not Estate.tenant(id).is_empty():
				return name + ": здесь живут жильцы"
			if Game.has_property(id):
				return "Войти: " + name + (" (ваше)" if id in Game.owned_properties else " (снимаете)")
			return "%s — купить за $%s%s" % [name, _fmt(int(poi.get("price", 0))), " или снять" if t == "property" else ""]
		"carwash", "taxi_co", "club", "biz":
			var bid := String(poi["id"])
			var own := bid in Game.owned_properties
			if _enterable(poi):
				return "Войти: %s   [Q — %s]" % [name, "управлять, прибыль ≈$%s/день" % _fmt(Business.estimate(bid)) if own else "купить за $%s" % _fmt(int(poi.get("price", 0)))]
			if own:
				return "Управлять: %s (прибыль ≈$%s/день)" % [name, _fmt(Business.estimate(bid))]
			return "Купить бизнес «%s» за $%s (прибыль ≈$%d/день)" % [name, _fmt(int(poi.get("price", 0))), int(poi.get("income", 0))]
		"gas":
			var fs := world().fuel
			return ("Магазин при заправке: оплатить топливо — $%d" % fs.debt_amount()) if not fs.debt.is_empty() else "Магазин при заправке"
		"autoshop":
			return name + " (заезжайте на машине)"
		"jobcenter":
			return name + ": все работы и профессии"
	return "Войти: " + name

func _vehicle_text(t: String, poi: Dictionary) -> String:
	match t:
		"autoshop": return "Тюнинг и ремонт: " + String(poi["name"])
		"dealer": return "Тюнинг: %s — турбина, тормоза, подвеска, неон" % String(poi["name"])
		"property", "garage", "office":
			var id := String(poi["id"])
			if Game.has_property(id) and Estate.tenant(id).is_empty() and int(poi.get("garage", 0)) > 0:
				return "Поставить машину %s (занято %d из %d)" % ["на своё место" if bool(poi.get("open", false)) else "в гараж", CarMarket.cars_in(id).size(), int(poi["garage"])]
			if bool(poi.get("open", false)):
				return "%s — купить за $%s" % [poi["name"], _fmt(int(poi.get("price", 0)))]
			return ""
		"carwash": return "Помыть машину ($20)"
	return ""

func _place_markers(p: Vector3, pl: Player) -> void:
	var list := []
	for poi in gen.pois:
		if not String(poi["type"]) in DOOR_TYPES:
			continue
		var d := (poi.get("shop", poi["pos"]) as Vector3).distance_to(p)
		if d < 70.0:
			list.append([d, poi])
	var lift := _roof_lift()
	if lift.distance_to(p) < 70.0:
		list.append([lift.distance_to(p), {"pos": lift, "type": "tower", "id": "roof_lift"}])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _markers.size():
		var m := _markers[i]
		if i < list.size():
			var poi: Dictionary = list[i][1]
			m.visible = true
			var pp: Vector3 = poi["pos"]
			if String(poi["type"]) == "gas":
				pp = poi.get("shop", pp)
			m.global_position = pp + Vector3(0, 0.08, 0)
			var big := String(poi["type"]) in ["autoshop", "dealer"] and pl.vehicle != null
			m.scale = Vector3.ONE * (3.0 if big else 1.0)
		else:
			m.visible = false

func _place_markers_interior() -> void:
	var pts: Array = inside["points"]
	for i in _markers.size():
		var m := _markers[i]
		if i < pts.size():
			m.visible = true
			m.global_position = (pts[i]["pos"] as Vector3) + Vector3(0, 0.08, 0)
			m.scale = Vector3.ONE * 0.6
		else:
			m.visible = false

func _unhandled_input(event: InputEvent) -> void:
	var pl := world().player
	if pl == null or not pl.input_enabled or pl.dead or world().respawning or busy() or world().hud.menu_open():
		return
	if event.is_action_pressed("interact") and not current.is_empty() and String(current.get("action", "")) != "":
		get_viewport().set_input_as_handled()
		_do(String(current["action"]), current.get("poi", {}))
	elif event.is_action_pressed("roll_left") and not current.is_empty():        # (Q)
		var poi: Dictionary = current.get("poi", {})
		if poi.has("income") and String(current.get("action", "")) == "door":
			get_viewport().set_input_as_handled()
			if String(poi["id"]) in Game.owned_properties:
				world().hud.open_phone("biz", String(poi["id"]))
			else:
				_buy_business(poi)

# =============================================================== actions
func _do(action: String, poi: Dictionary) -> void:
	if busy():
		return
	var hud := world().hud
	if action == "life":
		var cb: Variant = current.get("cb")
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
		return
	if action == "rail":
		world().railway.interact()
		return
	if action == "metro":
		world().metro.open_menu()
		return
	if action.begins_with("mission_"):
		world().missions.mission_action(action.trim_prefix("mission_"))
		return
	if action == "talk":
		var ped: Ped = current.get("ped")
		if is_instance_valid(ped):
			if ped.mission_tag == "resident":
				var said: Array = (world().life.city as CityLife).talk(ped)
				world().peds.talk_to(ped, String(said[1]))
				world().player.play_emote("talk", 2.5)
				hud.subtitle(said[0], said[1], Color(0.7, 0.9, 1.0), 6.0)
				return
			var txt := world().peds.talk_to(ped)
			world().player.play_emote("talk", 2.5)
			hud.subtitle("Прохожий" if not ped.female else "Прохожая", txt, Color(0.85, 0.85, 0.9), 3.0)
		return
	match action:
		"door":
			var t := String(poi["type"])
			if t == "atm":
				world().life.bank_menu(false)
			elif t in ["property", "office", "garage"] and not Estate.tenant(String(poi["id"])).is_empty():
				hud.open_phone("estate", String(poi["id"]))
			elif t in ["property", "office", "garage"] and not Game.has_property(String(poi["id"])):
				_buy_property(poi)
			elif t in ["carwash", "taxi_co", "biz"] and not _enterable(poi):
				if not String(poi["id"]) in Game.owned_properties:
					_buy_business(poi)
				else:
					hud.open_phone("biz", String(poi["id"]))
			elif t == "autoshop":
				Game.notify.emit("Заезжайте в мастерскую на машине.", 3.0)
			elif t == "jobcenter":
				_jobcenter_menu()
			else:
				enter_interior(poi)
		"exit":
			leave_interior()
		"atm": world().life.bank_menu(false)
		"shop_food": _food_menu(String(poi.get("name", "Меню")), _menu_of(poi))
		"shop_gym": _food_menu("Бар фитнес-клуба", Life.MENUS["gym"])
		"shop_store":
			if String(poi.get("type", "")) == "gas":
				_gas_shop_menu()
			else:
				_food_menu("Магазин", STORE)
		"pay_fuel": world().fuel.pay_debt()
		"shop_bar": _food_menu("Бар", BAR)
		"dance":
			world().player.play_emote("dance")
			Game.notify.emit("Вы танцуете! (двигайтесь, чтобы остановиться)", 3.0)
		"shop_clothes": _clothes_menu(poi)
		"shop_hair": _hair_menu()
		"shop_guns": _guns_menu()
		"shop_dealer": _dealer_menu(poi, _dealer_stock(String(poi["id"])))
		"shop_marina": _dealer_menu(poi, DEALER_STOCK["marina"])
		"shop_hangar": _dealer_menu(poi, DEALER_STOCK["hangar"])
		"hotel":
			if Game.spend(Prices.at(250, poi), "Номер в отеле"):
				_sleep_and_save()
		"bed":
			_sleep_and_save()
		"wardrobe": _clothes_menu({"id": "home", "tier": 0.0})
		"tv":
			# the world's news and, one after the other, what the player's own empire is talked about for
			var said: Array = Game.life["firm"].get("log", [])
			var turn := int(Game.stats.get("tv_turn", 0))
			Game.stats["tv_turn"] = turn + 1
			if said.is_empty() or turn % 4 == 3:
				Game.notify.emit("Новости: «Застройщик Виктор Кейн обещает «новое лицо» Ржавого квартала. Жители протестуют.»", 6.0)
			else:
				Game.notify.emit(Lang.t("Новости") + ": " + Lang.t(String(said[turn % said.size()])), 6.0)
		"heal":
			if Game.health >= Game.max_health:
				Game.notify.emit("Вы здоровы.", 2.0)
			elif Game.spend(Law.med_price(150), "Лечение"):
				Game.set_health(Game.max_health, Game.armor)
		"hospital_desk":
			_hospital_menu()
		"hospital_er":
			if Game.health < Game.max_health * 0.5:
				if Game.spend(Law.med_price(60), "Приёмное отделение"):
					Game.notify.emit("Врач обработал раны: +%d здоровья." % Game.heal(50.0), 3.0)
			else:
				Game.notify.emit("Дежурный врач: «Срочная помощь — для тяжёлых. Вам в регистратуру.»", 3.5)
		"hospital_exam":
			if Game.day != int(Game.stats.get("last_checkup_day", -1)):
				Game.stats["last_checkup_day"] = Game.day
				Game.heal(25.0)
				Game.notify.emit("Осмотр пройден: «Здоровы как бык!» (+25 здоровья, раз в день, бесплатно)", 4.0)
			else:
				Game.notify.emit("Врач: «Сегодня вы уже были на осмотре. Приходите завтра.»", 3.0)
		"hospital_ward":
			var lines := ["Пациент: «Спасибо, что заглянули. Здесь скучно…»", "Пациентка: «Говорят, новый парамедик — настоящий герой!»",
				"Пациент: «Меня привезли со стройки. Каску носите, серьёзно!»", "Медсестра: «Часы посещений до 20:00.»"]
			world().hud.subtitle("", lines[randi() % lines.size()], Color.WHITE, 4.0)
		"police_desk":
			if Game.wanted > 0:
				var fine := 1000 * Game.wanted
				if Game.spend(fine, "Штраф"):
					world().police.reset_all()
					Game.notify.emit("Штраф оплачен. Розыск снят.", 3.0)
			else:
				Game.notify.emit("Дежурный: «У нас к вам вопросов нет. Пока.»", 3.0)
		"bank":
			world().life.bank_menu(true)
		"info":
			Game.notify.emit("Аэропорт: самолёты и вертолёты продаются в Ангаре №3.", 4.0)
		"elevator":
			var kt: Dictionary = gen.poi_by_id.get("kane_tower", {})
			if kt.has("roof"):
				leave_interior(true)
				world().teleport(_roof_lift() + Vector3(0, 0.5, 0), 0.0)
		"roof_down": enter_interior(poi)
		"veh_autoshop", "veh_dealer": _tuning_menu(poi)
		"veh_gas": _refuel()
		"veh_property", "veh_garage", "veh_office":
			if Game.has_property(String(poi["id"])):
				_store_in_garage(poi)
			else:
				_buy_property(poi)
		"veh_carwash":
			if Game.spend(20, "Автомойка"):
				for mi in [world().player.vehicle.body_mi, world().player.vehicle.lod_mi]:
					mi.set_instance_shader_parameter("dirt", 0.0)
				Game.notify.emit("Машина сияет!", 2.0)

func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _income_total() -> int:
	var t := 0
	for id in Game.owned_properties:
		t += PropertyCatalog.daily_income(String(id))
	return t

# =============================================================== interiors
func enter_interior(poi: Dictionary) -> void:
	if busy():
		return
	set_busy(true)
	if inside != null:
		leave_interior(true)
	var t := String(poi["type"])
	var itype := _itype(poi)
	var pl := world().player
	var door_p: Vector3 = poi.get("shop", poi["pos"]) if t == "gas" else poi["pos"]
	_return_pos = door_p + Vector3((poi.get("face", Vector2(0, 1)) as Vector2).x, 0.3, (poi.get("face", Vector2(0, 1)) as Vector2).y) * 2.0
	_return_yaw = float(poi["yaw"]) + PI
	await world().hud.fade(1.0, 0.35)
	if pl.dead or world().respawning or pl.vehicle != null:
		set_busy(false)   # shot down at the door: off to the hospital, not inside; or got into a car that moment
		await world().hud.fade(0.0, 0.2)
		return
	var it := _interior(poi, itype)
	if not it.has("poi"):
		it["poi"] = poi
		if t == "gas":
			# the station kiosk has a till where the fuel bill is paid
			for pt in (it["points"] as Array).duplicate():
				if pt["action"] == "shop_store":
					(it["points"] as Array).append({"pos": (pt["pos"] as Vector3) + Vector3(-3.4, 0, 0), "text": "Касса: оплатить топливо", "action": "pay_fuel"})
	_go_in(it, itype)
	Progress.visit("inside", t)
	await world().hud.fade(0.0, 0.35)
	set_busy(false)

## the same place from another side: from the flat into its garage and back, or a room without a door in the
## street (the prison). dark: the screen is black already
func enter_as(poi: Dictionary, itype: String, dark := false) -> void:
	if busy() and not dark:
		return
	set_busy(true)
	if not dark:
		await world().hud.fade(1.0, 0.25)
	if inside != null:
		var back := [_return_pos, _return_yaw]
		leave_interior(true)
		_return_pos = back[0]
		_return_yaw = back[1]
	else:
		var f: Vector2 = poi.get("face", Vector2(0, 1))
		_return_pos = (poi["pos"] as Vector3) + Vector3(f.x, 0.3, f.y) * 2.0
		_return_yaw = float(poi["yaw"]) + PI
	var kind := itype if itype != "" else _itype(poi)
	var it := _interior(poi, kind)
	it["poi"] = poi
	_go_in(it, kind)
	if not dark:
		await world().hud.fade(0.0, 0.25)
	set_busy(false)

## which rooms a place has
func _itype(poi: Dictionary) -> String:
	var t := String(poi["type"])
	match t:
		"gas": return "store"
		"property":
			var k := String(poi.get("kind", ""))
			return "property" if k == "" or String(poi["id"]) == "safehouse_rustside" else "home_" + k
		"biz": return String({"cafe": "food", "market": "store", "gym": "gym"}.get(String(poi.get("biz", "")), "store"))
	return t

func _enterable(poi: Dictionary) -> bool:
	return String(poi["type"]) == "club" or String(poi.get("biz", "")) in ["cafe", "market", "gym"]

func _menu_of(poi: Dictionary) -> Array:
	if String(poi.get("type", "")) == "fun":
		return Life.MENUS["fun"]
	return Life.MENUS.get(String(poi.get("menu", poi.get("biz", ""))), FOOD)

## a built room from the cache, or a new one. A garage is built each time: the cars in it change.
func _interior(poi: Dictionary, itype: String) -> Dictionary:
	var key := String(poi["id"]) + ("" if itype != "garage" else "#garage")
	if itype in ["garage", "office"] and _interior_cache.has(key):
		var old: Node = _interior_cache[key]["root"]
		if old.has_meta("collider"):
			(old.get_meta("collider") as StaticCollider).free_all()
		old.queue_free()
		_interior_cache.erase(key)
	if not _interior_cache.has(key):
		_interior_cache[key] = Interiors.build(itype, poi)
	return _interior_cache[key]

func _go_in(it: Dictionary, itype: String) -> void:
	var pl := world().player
	if (it["root"] as Node).get_parent() == null:
		add_child(it["root"])
	inside = it
	Audio.play("door_open", -6.0)
	pl.indoor = true
	world().teleport(it["spawn"], 0.0)
	pl.global_position = it["spawn"]
	pl.yaw = 0.0
	_spawn_interior_npcs(it)
	if itype.begins_with("home_"):
		world().life.furnisher.fill(it, String((it["poi"] as Dictionary)["id"]))
	world().sky.indoor = true
	world().sky.sun.visible = false
	world().traffic.process_mode = Node.PROCESS_MODE_DISABLED
	world().peds.process_mode = Node.PROCESS_MODE_DISABLED
	_own_station = Audio.radio_station
	if itype in ["club", "bar", "fun", "gym"]:
		Audio.radio_station = 0
		Audio.radio_enable(true)
	elif itype in ["store", "food", "mall", "clothes"]:
		Audio.radio_station = 3
		Audio.radio_enable(true)

func _spawn_interior_npcs(it: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var duty := {}
	if world().life != null and world().life.city != null and it.get("poi") is Dictionary:
		duty = (world().life.city as CityLife).on_duty(String((it["poi"] as Dictionary).get("id", "")))
	for n in it["npcs"]:
		var look := ServiceHub.look_for(String(n[3]), rng) if String(n[3]) in ["doctor", "nurse", "patient", "paramedic"] else Humanoid.random_look(rng)
		if n[3] == "clerk" and not duty.is_empty():
			look = duty["look"]      # the resident who works here is on duty
		var p := world().peds.spawn_npc(n[0], look, "interior")
		world().peds.animate_inside(p)
		p.rotation.y = float(n[1])
		p.play(String(n[2]))
		p.y_off = 0.0
		if n[3] == "cop":
			p.set_cop(true)
			p.armed = false
		_interior_npcs.append(p)

func leave_interior(silent := false) -> void:
	if inside == null or (not silent and busy()):
		return
	if not silent:
		set_busy(true)
		await world().hud.fade(1.0, 0.3)
		if inside == null:
			# closed meanwhile (taken to the hospital, a cheat teleport): nothing left to leave
			await world().hud.fade(0.0, 0.3)
			set_busy(false)
			return
	for p in _interior_npcs:
		if is_instance_valid(p):
			world().peds.recycle(p)
	_interior_npcs.clear()
	var root: Node = inside["root"]
	if root.get_parent():
		remove_child(root)
	var after: Callable = inside.get("on_leave", Callable())
	inside = null
	if after.is_valid():
		after.call()
	var pl := world().player
	pl.indoor = false
	world().sky.indoor = false
	world().sky.sun.visible = true
	world().traffic.process_mode = Node.PROCESS_MODE_INHERIT
	world().peds.process_mode = Node.PROCESS_MODE_INHERIT
	Audio.radio_enable(false)
	Audio.radio_station = _own_station   # the car radio was on the bar's station afterwards
	if not silent:
		world().teleport(_return_pos, _return_yaw)
		Audio.play("door_open", -6.0)
		await world().hud.fade(0.0, 0.3)
		set_busy(false)

func _sleep_and_save() -> void:
	if busy():
		return
	set_busy(true)
	var hud := world().hud
	await hud.fade(1.0, 0.6)
	Game.skip_hours(8.0)
	Game.set_health(Game.max_health, Game.armor)
	await get_tree().create_timer(0.5).timeout
	await hud.fade(0.0, 0.6)
	set_busy(false)
	hud.open_save_menu()

# =============================================================== shops
func _gas_shop_menu() -> void:
	var fs := world().fuel
	var extra := []
	if not fs.debt.is_empty():
		extra.append({"text": "Оплатить топливо (%.1f л)" % float(fs.debt["liters"]), "price": fs.debt_amount(), "act": func() -> void:
			if fs.pay_debt():
				world().hud.close_menu()})
	_food_menu("Магазин при заправке" + (" — к оплате за топливо $%d" % fs.debt_amount() if not fs.debt.is_empty() else ""), STORE, extra)

func _food_menu(title: String, list: Array, extra: Array = []) -> void:
	var items := extra.duplicate()
	var place: Dictionary = inside["poi"] if inside != null else {}
	for f in list:
		var price := Prices.at(int(f[1]), place)
		var hp: int = f[2]
		var name: String = f[0]
		items.append({"text": "%s  (+%d здоровья)" % [name, hp], "price": price, "act": func() -> void:
			if Game.spend(price, name):
				Game.notify.emit("Вкусно! +%d здоровья" % Game.heal(hp), 2.0)
				if String(place.get("id", "")) != "":
					Progress.visit("ate", String(place["id"]))})
	world().hud.open_menu("%s — %s" % [title, Prices.level_text(place)] if not place.is_empty() else title, items)

func _guns_menu() -> void:
	var items := []
	for id in Weapons.ORDER:
		if id == "fists":
			continue
		var d: Dictionary = Weapons.DATA[id]
		var wid: String = id
		if not Game.weapons.has(id):
			items.append({"text": "Купить: " + String(d["name"]), "price": int(d["price"]), "act": func() -> void:
				if Game.spend(int(d["price"]), String(d["name"])):
					Game.give_weapon(wid, int(d.get("ammo_pack", 0)) * 2)
					Game.current_weapon = wid
					world().player._update_weapon_mesh()
					Game.notify.emit("Куплено: " + String(d["name"]), 2.0)
					_guns_menu()})
		elif d.has("ammo_price"):
			items.append({"text": ("Ещё: %s (+%d)" if Weapons.is_item(id) else "Патроны: %s (+%d)") % [d["name"], int(d["ammo_pack"])], "price": int(d["ammo_price"]), "act": func() -> void:
				if Game.spend(int(d["ammo_price"]), "Патроны"):
					Game.ammo[wid] = int(Game.ammo.get(wid, 0)) + int(d["ammo_pack"])})
	items.append({"text": "Бронежилет (100 брони)", "price": 500, "act": func() -> void:
		if Game.spend(500, "Бронежилет"):
			Game.set_health(Game.health, 100.0)})
	world().hud.open_menu("Оружейный магазин", items)

func _tier(poi: Dictionary) -> float:
	var id := String(poi.get("id", ""))
	if id.contains("downtown"):
		return 3.0
	if id.contains("rust"):
		return 0.5
	if id == "home":
		return 0.0
	return 1.0

func _clothes_menu(poi: Dictionary) -> void:
	var tier := _tier(poi)
	var st := {"orig": Game.outfit.duplicate()}  # shared state (lambdas capture locals by value)
	var items := []
	var parts := [["shirt_color", "Верх", 80], ["pants_color", "Низ", 60], ["shoes_color", "Обувь", 50], ["hat_color", "Головной убор", 30]]
	for part in parts:
		var key: String = part[0]
		var label: String = part[1]
		var base: int = part[2]
		items.append({"text": "— %s —" % label, "act": func() -> void: pass})
		for c in COLORS:
			var hex: String = c[1]
			var price := int(base * tier)
			items.append({"text": "%s: %s" % [label, c[0]], "price": price, "color": Color(hex),
				"hover": func() -> void:
					Game.outfit[key] = hex
					if key == "hat_color":
						Game.outfit["hat"] = true
					world().player.apply_look(),
				"act": func() -> void:
					Game.outfit[key] = hex
					if key == "hat_color":
						Game.outfit["hat"] = true
					if price == 0 or Game.spend(price, "Одежда"):
						st["orig"] = Game.outfit.duplicate()
						world().player.apply_look()
						Game.notify.emit("Отлично смотрится!", 1.5)})
	var styles := [["Майка", "sleeves", 0], ["Футболка", "sleeves", 1], ["Рубашка с длинным рукавом", "sleeves", 2], ["Шорты", "legs", 0], ["Брюки", "legs", 1],
		["Без головного убора", "hat", false], ["Кепка", "hat", true]]
	items.append({"text": "— Фасон —", "act": func() -> void: pass})
	for s in styles:
		var k2: String = s[1]
		var val = s[2]
		var price2 := int(40 * tier)
		items.append({"text": String(s[0]), "price": price2,
			"hover": func() -> void:
				Game.outfit[k2] = val
				world().player.apply_look(),
			"act": func() -> void:
				Game.outfit[k2] = val
				if price2 == 0 or Game.spend(price2, "Одежда"):
					st["orig"] = Game.outfit.duplicate()
					world().player.apply_look()})
	world().hud.open_menu("Одежда", items, func() -> void:
		Game.outfit = st["orig"]
		world().player.apply_look())

func _hair_menu() -> void:
	var st := {"orig": Game.appearance.duplicate()}
	var items := []
	var names := {"short": "Короткая", "long": "Длинные волосы", "bald": "Налысо", "bun": "Пучок", "buzz": "Ёжик", "curly": "Кудри"}
	for h in Humanoid.HAIRS:
		var hh: String = h
		items.append({"text": "Стрижка: " + String(names.get(h, h)), "price": 60,
			"hover": func() -> void:
				Game.appearance["hair"] = hh
				world().player.apply_look(),
			"act": func() -> void:
				Game.appearance["hair"] = hh
				if Game.spend(60, "Парикмахер"):
					st["orig"] = Game.appearance.duplicate()
					world().player.apply_look()})
	for i in Humanoid.HAIR_COLORS.size():
		var hc: Color = Humanoid.HAIR_COLORS[i]
		items.append({"text": "Цвет волос #%d" % (i + 1), "price": 40, "color": hc,
			"hover": func() -> void:
				Game.appearance["hair_color"] = hc.to_html(false)
				world().player.apply_look(),
			"act": func() -> void:
				Game.appearance["hair_color"] = hc.to_html(false)
				if Game.spend(40, "Окрашивание"):
					st["orig"] = Game.appearance.duplicate()
					world().player.apply_look()})
	world().hud.open_menu("Парикмахерская", items, func() -> void:
		Game.appearance = st["orig"]
		world().player.apply_look())

## cars for sale at a dealership: premium & sports brands at «Премиум Моторс», everyday brands (+ bikes) at «У Сэла»
func _dealer_stock(poi_id: String) -> Array:
	if poi_id in ["marina", "hangar"]:
		return DEALER_STOCK[poi_id]
	var premium := poi_id == "dealer_midtown"
	var out := []
	for id in VehicleCatalog.ids():
		var sp := VehicleCatalog.spec(id)
		if sp.has("own") or int(sp.get("price", 0)) <= 0 or String(sp["kind"]) not in ["car", "bike"] or sp.has("livery") or sp.has("siren"):
			continue
		if String(sp.get("cls", "")) in ["truck", "bus"] or id in ["courier", "taxi", "tow", "garbage"]:
			continue
		var is_premium := RealCars.brand_of(sp) in RealCars.PREMIUM_BRANDS
		if String(sp["kind"]) == "bike":
			is_premium = RealCars.brand_of(sp) in RealCars.BIKE_PREMIUM
		if is_premium == premium:
			out.append(id)
	return out

func _dealer_menu(poi: Dictionary, stock: Array) -> void:
	var cars := stock.filter(func(m: String) -> bool: return String(VehicleCatalog.spec(m)["kind"]) in ["car", "bike"])
	if cars.is_empty():
		var flat := []
		for m in stock:
			flat.append(_dealer_item(poi, m))
		world().hud.open_menu(String(poi.get("name", "Салон")), flat)
		return
	var brands := {}
	for m in cars:
		var sp := VehicleCatalog.spec(m)
		var br := RealCars.brand_of(sp)
		if String(sp["kind"]) == "bike":
			br = "%s — %s" % [br, "велосипеды" if String(sp.get("cls", "")) == "bicycle" else "мотоциклы"]
		if not brands.has(br):
			brands[br] = []
		(brands[br] as Array).append(m)
	var names := brands.keys()
	names.sort()
	var items := []
	for br in names:
		var list: Array = brands[br]
		list.sort_custom(func(x: String, y: String) -> bool: return int(VehicleCatalog.spec(x)["price"]) < int(VehicleCatalog.spec(y)["price"]))
		var brand: String = br
		items.append({"text": "%s — %d %s, от $%s" % [br, list.size(), "модель" if list.size() == 1 else ("модели" if list.size() < 5 else "моделей"), _fmt(int(VehicleCatalog.spec(list[0])["price"]))],
			"act": func() -> void:
				var models := [{"text": "← Назад к маркам", "act": func() -> void: _dealer_menu(poi, stock)}]
				for m2 in list:
					models.append(_dealer_item(poi, m2))
				world().hud.open_menu("%s — %s" % [poi.get("name", "Салон"), brand], models)})
	world().hud.open_menu("%s — выберите марку" % poi.get("name", "Салон"), items)

func _dealer_item(poi: Dictionary, m: String) -> Dictionary:
	var s := VehicleCatalog.spec(m)
	var model: String = m
	var info := "%d км/ч" % int(s["top"])
	if s.has("z100"):
		info += " • 0–100 за %.1f с • %d л.с. • %s%s" % [float(s["z100"]), int(s["hp"]), {"awd": "полный", "rwd": "задний", "fwd": "передний"}.get(String(s.get("drive", "")), ""),
			" • электро" if s.get("ev", false) else ""]
	return {"text": "%s — %s" % [s.get("model", s["name"]) if s.has("model") else s["name"], info], "price": int(s["price"]), "act": func() -> void: _deal_menu(poi, model)}

## a buyer who owns a car may give it in part payment
func _deal_menu(poi: Dictionary, model: String) -> void:
	var s := VehicleCatalog.spec(model)
	var price := int(s["price"])
	var mine := Game.owned_vehicles.filter(func(r: Dictionary) -> bool: return String(VehicleCatalog.spec(String(r["model"]))["kind"]) in ["car", "bike"])
	if mine.is_empty() or not String(s["kind"]) in ["car", "bike"]:
		_buy_vehicle(poi, model)
		return
	world().spawner.save_owned_state()
	mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return CarMarket.tradein_offer(a) > CarMarket.tradein_offer(b))
	var items := [{"text": "Купить за полную цену", "price": price, "act": func() -> void: _buy_vehicle(poi, model)}]
	for q in mine.slice(0, 12):
		var rec: Dictionary = q
		var worth := CarMarket.tradein_offer(rec)
		var left := price - worth
		items.append({"text": "Обмен: %s ($%s) %s" % [CarMarket.title(rec), _fmt(worth), "+ доплата $" + _fmt(left) if left >= 0 else "— вернём вам $" + _fmt(-left)],
			"disabled": left > Game.funds(), "act": func() -> void: _trade(poi, model, int(rec["id"]))})
	items.append({"text": "◂ Назад", "act": func() -> void: _dealer_menu(poi, _dealer_stock(String(poi["id"])))})
	world().hud.open_menu(String(s["name"]), items)

func _trade(poi: Dictionary, model: String, id: int) -> void:
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		return
	var worth := CarMarket.tradein_offer(rec)
	var price := int(VehicleCatalog.spec(model)["price"])
	if Game.funds() + worth < price:
		Game.notify.emit("Не хватает денег на доплату.", 2.5)
		return
	var err := CarMarket.sell(id, worth, "Обмен")
	if err != "":
		Game.notify.emit(err, 4.0)
		return
	if Game.funds() < price:      # (a car loan was paid off from the money for the old car)
		Game.notify.emit("Старая машина сдана, остаток кредита закрыт — на новую денег не хватило.", 5.0)
		return
	Progress.count("trades")
	_buy_vehicle(poi, model)

func _buy_vehicle(poi: Dictionary, model: String) -> void:
	var s := VehicleCatalog.spec(model)
	if not Game.spend(int(s["price"]), "Покупка: " + String(s["name"])):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var c: Color = VehicleCatalog.pick_color(model, rng)
	var rec := Game.add_owned_vehicle(model, c, Color(0.9, 0.9, 0.9))
	world().hud.close_menu()
	leave_interior()
	await get_tree().create_timer(1.0).timeout
	var at := car_place(poi, model)
	var v := world().spawner.spawn_owned(int(rec["id"]), at[0], at[1])
	if v:
		v.refuel_full()
	Progress.add_xp(30, "cars")
	Game.notify.emit("Поздравляем с покупкой! %s ждёт вас снаружи." % s["name"], 5.0)
	world().store_player_pos()   # (the autosave kept the place of the last save, wherever that was)
	Game.save_game(0)

## where a vehicle can stand in front of a place's door -> [pos, yaw]
func car_place(poi: Dictionary, model: String) -> Array:
	var s := VehicleCatalog.spec(model)
	var f: Vector2 = poi.get("face", Vector2(0, 1))
	var pos: Vector3 = (poi["pos"] as Vector3) + Vector3(f.x, 0.6, f.y) * 9.0
	var yaw := 0.0
	if not s["kind"] in ["boat", "heli", "plane"]:
		# in front of the door, or next to what already stands there (a second car used to be put into the first)
		var sp := world().spawner
		var found := false
		for k in 9:
			var off := ((k + 1) / 2) * 3.4 * (1.0 if k % 2 == 1 else -1.0)
			var q := pos + Vector3(-f.y, 0, f.x) * off
			q.y = world().ground_at(q + Vector3(0, 2, 0))
			if is_nan(q.y) or absf(q.y - (poi["pos"] as Vector3).y) > 1.5:
				continue
			for yw: float in ([0.0] if k == 0 else [atan2(-f.x, -f.y)]):
				if sp.fits(model, q, yw):
					pos = q + Vector3(0, 0.4, 0)
					yaw = yw
					found = true
			if found:
				break
		if not found:
			var rs := sp.road_spot(pos)
			pos = rs[0]
			yaw = rs[1]
	else:
		# a free berth / stand / helipad (it was always the first one, with a moored boat already on it)
		var lm: Landmarks = world().builder.landmarks
		var spots: Array = lm.boat_spawns if s["kind"] == "boat" else (lm.plane_spawns if s["kind"] == "plane" else lm.heli_spawns)
		var spot := world().spawner.free_spot(spots, poi["pos"])
		if not spot.is_empty():
			pos = spot[0]
			yaw = float(spot[1])
	return [pos, yaw]

## what each tuning level does, shown in the menu
const TUNE_INFO := {
	"engine": ["Двигатель", [2500, 6000, 11000], ["+12% мощности", "+24% мощности", "+36% мощности"]],
	"turbo": ["Турбина", [6000, 12000, 20000], ["+25% мощности, огонь из выхлопа", "+45% мощности, свист турбины", "+70% мощности, макс. скорость +22%"]],
	"brakes": ["Тормоза", [1200, 3000, 6000], ["тормозят в 1,6 раза сильнее", "в 2,3 раза сильнее", "в 3,2 раза сильнее, спорт-шины"]],
	"suspension": ["Подвеска", [1500, 3500, 7000], ["ниже на 3 см, меньше кренится", "ниже на 6 см, жёстче", "ниже на 9 см, гоночная"]],
	"armor": ["Броня", [3000, 7000, 12000], ["+30% прочности", "+60% прочности", "+90% прочности"]],
}

func _tuning_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var items := []
	var dmg := v.max_health - v.health
	var off := (1.0 - 0.04 * Progress.skill_level("craft")) * float(poi.get("off", 1.0))      # a mechanic himself pays for the parts only; the own workshop is cheap
	var fix := int((dmg * 1.5 + 50) * off)
	items.append({"text": "Ремонт", "price": fix, "act": func() -> void:
		if Game.spend(fix, "Ремонт"):
			v.repair()
			Game.notify.emit("Машина как новая!", 2.0)})
	for key: String in ["engine", "turbo", "brakes", "suspension", "armor"]:
		var info: Array = TUNE_INFO[key]
		var prices: Array = info[1]
		var lvl := clampi(int(v.upgrades.get(key, 0)), 0, prices.size())
		if lvl < prices.size():
			var pr := int(int(prices[lvl]) * off)
			var k2 := key
			var what := String((info[2] as Array)[lvl])
			if key == "suspension" and v.kind == "bike":
				what = ["+7% сцепления", "+14% сцепления", "+21% сцепления"][lvl]   # (bikes are not lowered)
			items.append({"text": "%s: уровень %d — %s" % [info[0], lvl + 1, what], "price": pr,
				"hover": (func() -> void: v.bounce()) if key == "suspension" else (func() -> void: pass),
				"act": func() -> void:
				if Game.spend(pr, String(info[0])):
					var up := v.upgrades.duplicate()
					up[k2] = int(up.get(k2, 0)) + 1
					v.apply_upgrades(up)
					_persist(v)
					Audio.play("cash", -4.0)
					Game.notify.emit("Установлено: %s, уровень %d" % [info[0], int(up[k2])], 2.5)
					if k2 == "suspension":
						v.bounce(0.07)
					_tuning_menu(poi)})
		else:
			items.append({"text": "%s: максимум (уровень %d)" % [info[0], prices.size()], "disabled": true, "act": func() -> void: pass,
				"hover": (func() -> void: v.bounce()) if key == "suspension" else (func() -> void: pass)})
	var nc := String(v.upgrades.get("neon", ""))
	items.append({"text": "Неоновая подсветка: " + (_neon_name(nc) if nc != "" else "нет") + "  ▸", "act": func() -> void: _neon_menu(poi)})
	items.append({"text": "Шины: %s  ▸" % Season.TYRES[String(v.upgrades.get("tyres", "road"))], "act": func() -> void: _tyres_menu(poi)})
	if v.owned_id >= 0 and RaceSetup.can_tune(v.spec):
		items.append({"text": "Гоночные настройки и наборы  ▸", "act": func() -> void: SetupPanel.open(world(), Game.get_owned_vehicle(v.owned_id), v)})
	items.append({"text": "Диски  ▸", "act": func() -> void: _rims_menu(poi)})
	if v.kind == "car":
		items.append({"text": "Тонировка: %s  ▸" % TINTS[clampi(int(v.upgrades.get("tint", 0)), 0, 3)][0], "act": func() -> void: _tint_menu(poi)})
	items.append({"text": "Покраска  ▸", "act": func() -> void: _paint_menu(poi)})
	items.append({"text": "Перекраска (сбросит розыск, если вас не видят)", "price": 250, "act": func() -> void:
		if Game.spend(250, "Перекраска"):
			v.set_colors(Color(COLORS[randi() % COLORS.size()][1]), v.color2)
			if Game.wanted > 0 and not world().police.seen:
				world().police.clear_wanted()
				Game.notify.emit("Перекрашено. Полиция вас потеряла!", 3.0)
			else:
				Game.notify.emit("Перекрашено.", 2.0)})
	world().hud.open_menu(String(poi["name"]), items)

func _neon_name(hex: String) -> String:
	for c in Vehicle.NEON_COLORS:
		if String(c[1]) == hex:
			return String(c[0])
	return "своя"

## underglow colours: hovering a colour lights it up on the car, closing the menu without buying puts it back
const TINTS := [["нет", 0], ["лёгкая", 300], ["глухая", 700], ["зеркальная", 1500]]
const RIMS := [["Серебристые", "d1d1d6"], ["Чёрные", "101014"], ["Золотые", "d9a62a"], ["Бронзовые", "8a5a2b"], ["Белые", "f4f4f4"], ["Красные", "c0201c"], ["Синие", "1d4fc4"], ["Зелёные", "2fae3f"]]

## puts one part on the car and remembers it in the car's papers
func _fit(v: Vehicle, key: String, value: Variant, price: int, what: String) -> bool:
	if not Game.spend(price, what):
		return false
	var up := v.upgrades.duplicate()
	up[key] = value
	v.apply_upgrades(up)
	_persist(v)
	Audio.play("cash", -4.0)
	Game.notify.emit("Установлено: " + what.to_lower(), 2.5)
	return true

func _tyres_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var items := []
	var cur := String(v.upgrades.get("tyres", "road"))
	for t: String in Tyres.ORDER:
		if v.kind != "car" and not t in ["road", "sport", "winter"]:
			continue
		var x: Dictionary = Tyres.DATA[t]
		var have := t in (v.upgrades.get("tyre_sets", []) as Array)
		var price := 0 if have else int(x["price"])
		var hold := int(world().sky.grip_for(t) * 100.0)
		items.append({"text": "%s — %s. Сейчас держат на %d%%" % [String(x["name"]).capitalize(), "ваш комплект" if have else String(x["mix"]), hold], "price": 0 if t == cur else price, "disabled": t == cur,
			"act": func() -> void:
				var sets: Array = (v.upgrades.get("tyre_sets", []) as Array).duplicate()
				for q in [cur, t]:
					if not q in sets:
						sets.append(q)
				if _fit(v, "tyres", t, price, "Шины " + String(x["name"])):
					v.upgrades["tyre_sets"] = sets
					v.upgrades["tyre_wear"] = 0.0 if not have else v.upgrades.get("tyre_wear", 0.0)
					_persist(v)
					_tuning_menu(poi)})
	items.append({"text": "◂ Назад", "act": func() -> void: _tuning_menu(poi)})
	world().hud.open_menu("Шины", items)

func _rims_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var items := []
	for q in RIMS:
		var hex := String(q[1])
		items.append({"text": "%s диски" % q[0], "price": 450, "color": Color(hex), "disabled": hex == String(v.upgrades.get("rims", "")), "act": func() -> void:
			if _fit(v, "rims", hex, 450, "%s диски" % q[0]):
				_rims_menu(poi)})
	items.append({"text": "◂ Назад", "act": func() -> void: _tuning_menu(poi)})
	world().hud.open_menu("Диски", items)

func _tint_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var items := []
	var cur := clampi(int(v.upgrades.get("tint", 0)), 0, 3)
	for i in TINTS.size():
		var lvl := i
		var price := int(TINTS[i][1])
		items.append({"text": "Тонировка: %s" % TINTS[i][0], "price": price, "disabled": i == cur, "act": func() -> void:
			if _fit(v, "tint", lvl, price, "Тонировка"):
				_tint_menu(poi)})
	items.append({"text": "◂ Назад", "act": func() -> void: _tuning_menu(poi)})
	world().hud.open_menu("Тонировка", items)

func _neon_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var had := String(v.upgrades.get("neon", ""))
	var items := []
	for c in Vehicle.NEON_COLORS:
		var hex := String(c[1])
		var price := 1500 if had == "" else 400
		var cur := hex == had
		items.append({"text": "%s подсветка%s" % [c[0], "  (сейчас)" if cur else ""], "price": 0 if cur else price, "color": Color(hex),
			"disabled": cur,
			"hover": func() -> void: v.preview_neon(hex),
			"act": func() -> void:
				if Game.spend(price, "Неоновая подсветка"):
					var up := v.upgrades.duplicate()
					up["neon"] = hex
					v.apply_upgrades(up)
					_persist(v)
					Audio.play("cash", -4.0)
					Game.notify.emit("Подсветка: " + String(c[0]).to_lower(), 2.5)
					_tuning_menu(poi)})
	if had != "":
		items.append({"text": "Снять подсветку", "hover": func() -> void: v.preview_neon(""), "act": func() -> void:
			var up := v.upgrades.duplicate()
			up.erase("neon")
			v.apply_upgrades(up)
			_persist(v)
			_tuning_menu(poi)})
	items.append({"text": "◂ Назад", "hover": func() -> void: v.preview_neon(had), "act": func() -> void: _tuning_menu(poi)})
	world().hud.open_menu("Неоновая подсветка", items, func() -> void:
		if is_instance_valid(v):
			v.preview_neon(String(v.upgrades.get("neon", ""))))

func _paint_menu(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null:
		return
	var items := []
	for c in COLORS:
		var hex: String = c[1]
		items.append({"text": "Основной цвет: " + String(c[0]), "price": 150, "color": Color(hex), "act": func() -> void:
			if Game.spend(150, "Покраска"):
				v.set_colors(Color(hex), v.color2)
				_persist(v)})
	for c2 in COLORS.slice(0, 6):
		var hex2: String = c2[1]
		items.append({"text": "Второй цвет: " + String(c2[0]), "price": 100, "color": Color(hex2), "act": func() -> void:
			if Game.spend(100, "Покраска"):
				v.set_colors(v.color1, Color(hex2))
				_persist(v)})
	items.append({"text": "◂ Назад", "act": func() -> void: _tuning_menu(poi)})
	world().hud.open_menu("Покраска", items)

func _persist(v: Vehicle) -> void:
	if v.owned_id >= 0:
		var d := Game.get_owned_vehicle(v.owned_id)
		d["color"] = v.color1.to_html(false)
		d["color2"] = v.color2.to_html(false)
		d["upgrades"] = v.upgrades.duplicate()

func _refuel() -> void:
	var need := 1.0 - Game.fuel
	var cost := maxi(1, int(need * 60.0))
	if need < 0.02:
		Game.notify.emit("Бак полон.", 2.0)
		return
	if Game.spend(cost, "Топливо"):
		Game.fuel = 1.0
		Game.notify.emit("Заправлено на $%d" % cost, 2.0)

func _buy_property(poi: Dictionary) -> void:
	var price := int(poi.get("price", 0))
	var pid := String(poi["id"])
	var hud := world().hud
	var terms: Array = Bank.MORTGAGE
	var what := "Купить: %s" % Estate.kind_text(poi)
	if int(poi.get("garage", 0)) > 0:
		what += ", мест для машин: %d" % int(poi["garage"])
	if Estate.OFFICE_SLOTS.has(pid):
		what += ", +%d предприятий" % int(Estate.OFFICE_SLOTS[pid])
	var items := [
		{"text": what, "price": price, "act": func() -> void: _bought(poi, Estate.buy(pid), "НЕДВИЖИМОСТЬ КУПЛЕНА")},
		{"text": "В ипотеку: первый взнос", "price": Bank.down_payment(price, terms), "act": func() -> void: _bought(poi, Estate.buy(pid, true), "НЕДВИЖИМОСТЬ КУПЛЕНА")}]
	if Estate.is_home(pid):
		items.append({"text": "Снять за $%d в день (сейчас: день и залог)" % Estate.lease_cost(pid), "price": Estate.lease_cost(pid) * 2, "act": func() -> void: _bought(poi, Estate.lease(pid), "ДОГОВОР ПОДПИСАН")})
	items.append({"text": "Отказаться", "act": func() -> void: hud.close_menu()})
	hud.open_menu(String(poi["name"]), items)

func _bought(_poi: Dictionary, err: String, title: String) -> void:
	if err != "":
		Game.notify.emit(err, 4.0)
		return
	world().hud.close_menu()
	world().hud.big_message(title, Color(0.3, 0.9, 0.4), 3.0)

func _buy_business(poi: Dictionary) -> void:
	var price := int(poi.get("price", 0))
	var pid := String(poi["id"])
	world().hud.open_menu(String(poi["name"]), [
		{"text": "Купить бизнес: %s, прибыль ≈$%d в день" % [Business.kind(pid)["name"], int(poi.get("income", 0))], "price": price, "act": func() -> void: _bought(poi, Estate.buy(pid), "БИЗНЕС КУПЛЕН")},
		{"text": "В кредит: первый взнос", "price": Bank.down_payment(price, Bank.MORTGAGE), "act": func() -> void: _bought(poi, Estate.buy(pid, true), "БИЗНЕС КУПЛЕН")},
		{"text": "Отказаться", "act": func() -> void: world().hud.close_menu()}])

func _store_in_garage(poi: Dictionary) -> void:
	var v := world().player.vehicle
	if v == null or not Game.has_property(String(poi["id"])):
		return
	if v.has_meta("mission") or v.has_meta("job"):
		Game.notify.emit("Эта машина нужна для дела — в гараж её не поставить.", 3.0)
		return
	if v.owned_id < 0:
		if v.kind != "car" and v.kind != "bike":
			return
		var rec := Game.add_owned_vehicle(v.model_id, v.color1, v.color2)
		rec["upgrades"] = v.upgrades.duplicate()
		v.owned_id = int(rec["id"])
		world().spawner.owned_spawned[v.owned_id] = v
		Game.notify.emit("Машина теперь ваша!", 4.0)
	world().spawner.save_owned_state()
	var pid := String(poi["id"])
	var r := Game.get_owned_vehicle(v.owned_id)
	var got := CarMarket.park(r, pid)
	world().player.exit_vehicle(true)
	world().spawner.owned_spawned.erase(v.owned_id)
	v.queue_free()
	if got == pid:
		Game.notify.emit("Машина на месте. Выехать можно отсюда же, вызвать — через телефон (Механик).", 4.0)
	else:
		Game.notify.emit("Мест больше нет: машину забрал механик. Вызвать её можно по телефону.", 4.5)

func _jobcenter_menu() -> void:
	var jobs := world().jobs
	var items := []
	for id in Jobs.ORDER:
		var d: Dictionary = Jobs.DEFS[id]
		var st := Jobs.stats(id)
		var jid: String = id
		items.append({"text": "%s — %s. %s (заданий: %d, заработано $%d)" % [d["name"], Jobs.LEVELS[Jobs.level(id)], d["desc"], int(st["tasks"]), int(st["earned"])],
			"act": func() -> void:
				world().hud.close_menu()
				var p := jobs.start_poi(jid)
				if not p.is_empty():
					world().hud.set_waypoint(p["pos"], "Работа: " + String(Jobs.DEFS[jid]["name"]))})
	world().hud.open_menu("Биржа труда — выберите работу (GPS проложит маршрут)", items)

## from the desk out of the door and into the shift (the player used to be left where the rooms had been: in
## the void beyond the map)
func _paramedic_shift() -> void:
	await leave_interior()
	world().jobs.start("paramedic")

func _hospital_menu() -> void:
	var hud := world().hud
	hud.open_menu("Регистратура больницы Святой Марии", [
		{"text": "Полное лечение" + (" (страховка платит 80 %)" if Law.insured() else ""), "price": Law.med_price(150), "act": func() -> void:
			if Game.health >= Game.max_health:
				Game.notify.emit("Вы здоровы.", 2.0)
			elif Game.spend(Law.med_price(150), "Лечение"):
				Game.set_health(Game.max_health, Game.armor)
				Game.notify.emit("Вы полностью вылечены.", 2.5)},
		{"text": "Аптечка (выпить сейчас: +100 здоровья)", "price": 120, "act": func() -> void:
			if Game.spend(120, "Аптечка"):
				Game.set_health(minf(Game.max_health, Game.health + 100.0), Game.armor)},
		{"text": "Медицинская страховка на %d дней%s" % [Law.INSURANCE_DAYS, " (действует до дня %d)" % int(Game.life["med"]["insured_until"]) if Law.insured() else ""], "price": Law.INSURANCE_PRICE, "act": func() -> void:
			var e := Law.buy_insurance()
			Game.notify.emit(e if e != "" else "Полис оформлен: лечение и скорая на 80 % дешевле.", 3.0)
			if e == "":
				_hospital_menu()},
		{"text": "Работа парамедиком: начать смену (скорая у приёмного отделения)", "act": func() -> void:
			hud.close_menu()
			_paramedic_shift()},
		{"text": "Справка: после тяжёлых травм вас привозят сюда (счёт $200+)", "act": func() -> void: pass},
	])
