class_name Life
extends Node3D
## The heart of LIFE & CITY in the world: cash machines, phone calls and answers, service cars, friends, job
## orders, notifications - and the owner of the other nodes (traffic law, city life, entertainment, garages).

var world: GameWorld
var law: TrafficLaw
var city: Node = null           # CityLife
var fun: Fun = null
var furnisher: Furnisher
var prison: Prison
var points: Array = []          # places in the open with an action: {id, pos, r, text (String/Callable), act, on}
var ringing := {}               # incoming call: {who, text, opts, t}
var meet := {}                  # an appointment with a friend: {who, pos, until, ped}
var order := {}                 # accepted job order: {job, bonus, left, until}
var units: Array = []
var _t := 1.0
var _slow := 5.0
var _story_t := 60.0
var _day_seen := 0
var _ring_t := 0.0

static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func setup(w: GameWorld) -> void:
	world = w
	_day_seen = Game.day
	_build_atms()
	law = TrafficLaw.new()
	law.name = "TrafficLaw"
	add_child(law)
	law.setup(w)
	furnisher = Furnisher.new()
	furnisher.name = "Furnisher"
	add_child(furnisher)
	furnisher.setup(w)
	prison = Prison.new()
	prison.name = "Prison"
	add_child(prison)
	prison.setup(w)
	var cl := CityLife.new()
	cl.name = "City"
	add_child(cl)
	cl.setup(w)
	city = cl
	fun = Fun.new()
	fun.name = "Fun"
	add_child(fun)
	fun.setup(w)
	Game.phone_event.connect(_on_phone_event)
	Game.achievement.connect(_on_achievement)
	Game.day_passed.connect(_on_new_day)
	if PhoneData.thread("ray").is_empty():
		PhoneData.message("ray", "Привет! Это Рэй. Телефон у тебя теперь настоящий: банк, карта, работа, жильё — всё в нём. Tab — открыть.")
		PhoneData.message("bank", "Счёт %s открыт. Дебетовая карта привязана к телефону: ей можно платить везде." % String(Bank.st()["acc"]))

func _exit_tree() -> void:
	if Game.phone_event.is_connected(_on_phone_event):
		Game.phone_event.disconnect(_on_phone_event)
		Game.achievement.disconnect(_on_achievement)
		Game.day_passed.disconnect(_on_new_day)

# ================================================================== cash machines
func _build_atms() -> void:
	var list := world.gen.pois.filter(func(p: Dictionary) -> bool: return String(p["type"]) == "atm")
	if list.is_empty():
		return
	var mb := MeshBuilder.new()
	mb.col = Color(0.16, 0.36, 0.3)
	mb.add_box(Vector3(-0.42, 0, 0.02), Vector3(0.42, 1.95, 0.5), false)
	mb.col = Color(0.75, 0.78, 0.8)
	mb.add_box(Vector3(-0.34, 0.95, 0.5), Vector3(0.34, 1.02, 0.66), false)
	mb.col = Color(0.1, 0.1, 0.12)
	mb.add_box(Vector3(-0.2, 0.78, 0.5), Vector3(0.2, 0.84, 0.54), false)
	var screen := MeshBuilder.new()
	screen.col = Color(0.35, 0.75, 1.0)
	screen.add_box(Vector3(-0.27, 1.1, 0.5), Vector3(0.27, 1.5, 0.52))
	screen.col = Color(0.25, 1.0, 0.55)
	screen.add_box(Vector3(-0.42, 1.72, 0.5), Vector3(0.42, 1.9, 0.53))
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in [mb.commit(null, Mats.get_mat("vcolor")), screen.commit(null, gm)]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(list[i]["yaw"])), list[i]["wall"]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## the menu of a cash machine (also at the counter of the bank, there without limit and fee)
func bank_menu(counter := false) -> void:
	var hud := world.hud
	var items := [
		{"text": "Счёт %s: $%s" % [Bank.st()["acc"], fmt(Bank.balance())], "disabled": true, "act": func() -> void: pass},
		{"text": "Наличные: $%s" % fmt(Game.money), "disabled": true, "act": func() -> void: pass}]
	if not counter:
		items.append({"text": "Лимит на сегодня: $%s • комиссия с $1000: $%d" % [fmt(Bank.atm_left()), Bank.atm_fee(1000)], "disabled": true, "act": func() -> void: pass})
	for a in [100, 500, 1000, 5000, 20000]:
		var sum: int = a
		if sum <= Bank.balance():
			items.append({"text": "Снять $%s" % fmt(sum), "act": func() -> void: _bank_do(Bank.withdraw(sum, counter), "Выдано наличными: $%s" % fmt(sum), counter)})
	if Bank.balance() > 0 and (counter or Bank.balance() <= Bank.atm_left()):
		var all := Bank.balance() - (0 if counter else Bank.atm_fee(Bank.balance()))
		items.append({"text": "Снять всё", "act": func() -> void: _bank_do(Bank.withdraw(all, counter), "Выдано наличными: $%s" % fmt(all), counter)})
	for b in [500, 5000]:
		var sum2: int = b
		if Game.money >= sum2:
			items.append({"text": "Внести $%s" % fmt(sum2), "act": func() -> void: _bank_do(Bank.deposit_cash(sum2), "Внесено: $%s" % fmt(sum2), counter)})
	if Game.money > 0:
		var cash := Game.money
		items.append({"text": "Внести всю наличность ($%s)" % fmt(cash), "act": func() -> void: _bank_do(Bank.deposit_cash(cash), "Внесено: $%s" % fmt(cash), counter)})
	if counter:
		items.append({"text": "Карты, вклады, кредиты и переводы  ▸", "act": func() -> void:
			hud.close_menu()
			hud.open_phone("bank")})
		items.append({"text": "Всего заработано: $%s • доход в день: ≈$%s" % [fmt(int(Game.stats["money_earned"])), fmt(Game.daily_income_estimate())], "disabled": true, "act": func() -> void: pass})
	hud.open_menu("Банк «Сан-Мирадо Траст»" if counter else "Банкомат", items)

func _bank_do(err: String, ok: String, counter: bool) -> void:
	if err != "":
		Game.notify.emit(err, 3.0)
		Audio.play("ui_error")
	else:
		Game.notify.emit(ok, 2.5)
		Audio.play("cash", -4.0)
	bank_menu(counter)

# ================================================================== places in the open
func add_point(id: String, pos: Vector3, r: float, text: Variant, act: Callable, on := Callable()) -> void:
	remove_point(id)
	points.append({"id": id, "pos": pos, "r": r, "text": text, "act": act, "on": on})

func remove_point(id: String) -> void:
	points = points.filter(func(p: Dictionary) -> bool: return String(p["id"]) != id)

## what can be done here (asked by Interactions when there is no door): {} or {text, action, cb}
func prompt(p: Vector3, on_foot: bool) -> Dictionary:
	var best := {}
	var bd := 1e9
	if on_foot and city != null and (city as CityLife).events != null:
		var hurt := (city as CityLife).events.patient(p)
		if hurt != null:
			return {"text": "Оказать первую помощь", "action": "life", "cb": func() -> void: (city as CityLife).events.first_aid(hurt)}
	for q in points:
		var d := (q["pos"] as Vector3).distance_to(p)
		if d < float(q["r"]) and d < bd and (on_foot or bool(q.get("car", false))):
			if (q["on"] as Callable).is_valid() and not bool((q["on"] as Callable).call()):
				continue
			var txt: String = (q["text"] as Callable).call() if q["text"] is Callable else String(q["text"])
			if txt == "":
				continue
			bd = d
			best = {"text": txt, "action": "life", "cb": q["act"]}
	return best

# ================================================================== time
func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if not ringing.is_empty():
		_tick_ring(delta)
	if not meet.is_empty():
		_tick_meet()
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		_tick_parking()
		units = units.filter(func(u: Variant) -> bool: return is_instance_valid(u) and not (u as Node).is_queued_for_deletion())
		if not order.is_empty() and Game.day * 24.0 + Game.time_hours > float(order["until"]):
			PhoneData.message("jobs", "Время заказа «%s» вышло." % Jobs.DEFS[order["job"]]["name"])
			order = {}
	_slow -= delta
	if _slow <= 0.0:
		_slow = 6.0
		Progress.check()
	_story_t -= delta
	if _story_t <= 0.0:
		_story_t = randf_range(150.0, 260.0)
		_something_by_phone()

func _on_new_day(_d: int) -> void:
	Progress.check()
	if world == null or not world.ready_done:
		return
	if Game.day % 2 == 0:
		_new_order()

## life goes on: friends write, offers come in, businesses have trouble
func _something_by_phone() -> void:
	if world.missions.active != null or world.player.dead or world.respawning or Law.jailed():
		return
	var r := randf()
	if r < 0.3:
		_new_order()
	elif r < 0.5 and Business.incident():
		pass
	elif r < 0.75:
		_friend_writes()
	elif r < 0.85 and not CarMarket.ads().is_empty():
		var a: Dictionary = CarMarket.ads()[randi() % CarMarket.ads().size()]
		PhoneData.message("sal", "Глянь в «Авто» → «Объявления»: %s за $%s, %s." % [CarMarket.title(a), fmt(int(a["price"])), CarMarket.condition_text(CarMarket.condition(a))])
	elif Game.time_hours > 9.0 and Game.time_hours < 21.0 and not PhoneData.st()["dnd"]:
		var who := String(PhoneData.FRIENDS[randi() % PhoneData.FRIENDS.size()])
		if PhoneData.friendship(who) >= 30:
			incoming(who)

# ================================================================== answers to messages
## the player chose an answer: does what it promises, returns the text shown as his reply
func reply(who: String, m: Dictionary, id: String, label: String) -> void:
	var data: Dictionary = m.get("data", {})
	PhoneData.close_options(m)
	PhoneData.answer(who, label)
	var say := func(t: String) -> void: PhoneData.message(who, t)
	match id:
		"fine_pay":
			var e := Law.pay(int(data.get("id", 0)))
			if e != "":
				say.call(e)
				if not Law.find(int(data.get("id", 0))).is_empty():
					m["opts"] = [[label, "fine_pay"]]
					m["data"] = data
			else:
				say.call("Штраф оплачен. Спасибо!")
		"sell_yes":
			var e2 := CarMarket.sell(int(data["id"]), int(data["bid"]), "Продажа по объявлению")
			say.call(e2 if e2 != "" else "%s: «Деньги перевёл, машину забрал. Спасибо!»" % data["who"])
		"sell_no": say.call("%s: «Жаль. Если передумаете — пишите»." % data["who"])
		"biz_fix":
			if Game.spend(int(data["cost"]), "Ремонт: " + Business.title(String(data["id"]))):
				say.call("Починили, работаем дальше.")
			else:
				Business.st(String(data["id"]))["shut"] = 1
				say.call("Денег не хватило — сегодня закрыты.")
		"biz_shut":
			Business.st(String(data["id"]))["shut"] = 1
			say.call("Хорошо, сегодня не открываемся.")
		"biz_raise":
			var s := Business.st(String(data["id"]))
			s["wage"] = minf(1.5, float(s["wage"]) + 0.1)
			say.call("Люди довольны!")
		"biz_noraise":
			var s2 := Business.st(String(data["id"]))
			if randf() < 0.4:
				for k in (s2["staff"] as Dictionary).keys():
					if int(s2["staff"][k]) > 0:
						s2["staff"][k] = int(s2["staff"][k]) - 1
						break
				say.call("Один человек уволился. Наймите замену.")
			else:
				say.call("Поворчали, но работают.")
		"biz_fine":
			say.call("Оплачено." if Game.spend(int(data["cost"]), "Штраф проверки") else "Не хватило денег: вычтут из прибыли.")
		"biz_argue":
			if randf() < 0.45:
				say.call("Штраф отменили!")
			else:
				Game.charge(int(int(data["cost"]) * 1.5), "Штраф проверки")
				say.call("Не вышло: штраф вырос до $%d." % int(int(data["cost"]) * 1.5))
		"biz_order":
			var s3 := Business.st(String(data["id"]))
			if float(s3["stock"]) >= 40.0:
				s3["stock"] = float(s3["stock"]) - 40.0
				Bank.credit(int(data["cost"]), "Крупный заказ: " + Business.title(String(data["id"])))
				say.call("Заказ выполнен, деньги на счёте: $%s." % fmt(int(data["cost"])))
			else:
				say.call("Товара на складе не хватает — заказ ушёл к другим.")
		"biz_no": say.call("Хорошо, передам заказчику отказ.")
		"rent_fix": say.call("Спасибо, всё починили!" if Game.spend(int(data["cost"]), "Ремонт для жильцов") else "Ладно, починим сами…")
		"rent_nofix":
			if randf() < 0.35:
				Estate.evict_tenant(String(data["id"]))
				say.call("Мы съезжаем. Ищите других жильцов.")
			else:
				say.call("Эх. Починим сами.")
		"order_yes": accept_order(data)
		"meet_yes": _start_meet(who)
		"invite_no":
			PhoneData.befriend(who, -1)
			say.call("Ничего, в другой раз!")
		"lend_yes":
			if Game.spend(int(data["sum"]), "Помощь: " + PhoneData.name_of(who)):
				PhoneData.befriend(who, 8)
				Progress.add_rep(1)
				say.call("Спасибо огромное! Верну с процентами.")
				Bank.st()["owed_" + who] = {"day": Game.day + 2, "sum": int(int(data["sum"]) * 1.1)}
			else:
				say.call("Понимаю, бывает.")
		"thanks": PhoneData.befriend(who, 1)
		_: push_warning("no answer handler: " + id)

# ================================================================== friends
const CHAT := {
	"mia": ["В кофейне сегодня аншлаг! Приходи, налью за счёт заведения.", "Нашла новый рецепт — лавандовый раф. Ты просто обязан попробовать.", "Опять дождь обещают. Самая погода для кофе.", "Видела твою машину у набережной. Красивая!"],
	"artem": ["Ты когда последний раз был в зале? Мышцы сами не вырастут!", "Бег по пляжу в шесть утра. Кто со мной?", "Запомни: сон, вода, протеин.", "Штанга скучает по тебе."],
	"leo": ["На рассвете у пирса клюёт как никогда.", "Поймал вчера вот такого тунца! Ну… почти поймал.", "Море сегодня спокойное.", "Если хочешь тишины — приходи на пристань."],
	"vera": ["Ночная смена. Три аварии и один кот на дереве. Береги себя!", "Страховку оформил? Скажу как врач: пригодится.", "Сегодня спасли человека. Ради таких дней и работаю.", "Не гоняй, пожалуйста. Мы и так заняты."],
}

func _friend_writes() -> void:
	# whoever borrowed money gives it back
	for f in PhoneData.FRIENDS:
		var k := "owed_" + String(f)
		if Bank.st().has(k) and Game.day >= int(Bank.st()[k]["day"]):
			Bank.credit(int(Bank.st()[k]["sum"]), "%s вернул(а) долг" % PhoneData.name_of(f), false)
			PhoneData.message(f, "Возвращаю долг, как обещано: $%d. Спасибо, что выручил(а)!" % int(Bank.st()[k]["sum"]))
			Bank.st().erase(k)
			return
	var who := String(PhoneData.FRIENDS[randi() % PhoneData.FRIENDS.size()])
	var r := randf()
	if r < 0.35 and meet.is_empty():
		PhoneData.message(who, "Привет! Может, увидимся сегодня?", false, [["Давай, выезжаю!", "meet_yes"], ["Сегодня не могу", "invite_no"]])
	elif r < 0.45 and not Bank.st().has("owed_" + who):
		var sum := 50 * randi_range(2, 8)
		PhoneData.message(who, "Неловко просить… Одолжишь $%d на пару дней?" % sum, false, [["Перевести $%d" % sum, "lend_yes"], ["Извини, не могу", "invite_no"]], {"sum": sum})
	else:
		PhoneData.message(who, String(CHAT[who][randi() % (CHAT[who] as Array).size()]), false, [["Хорошего дня!", "thanks"]])

const MEET_AT := {"mia": ["cafe_mia", "food"], "artem": ["biz_gym", "food"], "leo": ["marina", "food"], "vera": ["cafe_beach", "food"]}

func _start_meet(who: String) -> void:
	_end_meet()
	var poi: Dictionary = world.gen.poi_by_id.get(String(MEET_AT[who][0]), {})
	if poi.is_empty():
		for p in world.gen.pois:
			if String(p["type"]) == "food":
				poi = p
				break
	if poi.is_empty():
		return
	var f: Vector2 = poi.get("face", Vector2(0, 1))
	var pos := (poi["pos"] as Vector3) + Vector3(f.x, 0, f.y) * 1.2 + Vector3(-f.y, 0, f.x) * 2.6
	meet = {"who": who, "pos": pos, "until": Game.day * 24.0 + Game.time_hours + 5.0, "ped": null}
	world.hud.set_waypoint(pos, "Встреча: " + PhoneData.name_of(who))
	PhoneData.message(who, "Отлично! Жду у «%s», я там ещё часов пять." % String(poi["name"]))
	add_point("meet", pos, 2.6, "Встретиться: " + PhoneData.name_of(who), _met)

func _tick_meet() -> void:
	if Game.day * 24.0 + Game.time_hours > float(meet["until"]):
		PhoneData.befriend(String(meet["who"]), -4)
		PhoneData.message(String(meet["who"]), "Тебя всё нет… Ладно, в другой раз.")
		_end_meet()
		return
	if world.interactions.inside != null:
		return
	var near := world.player.global_position.distance_to(meet["pos"]) < 90.0
	var ped: Variant = meet["ped"]
	if near and (ped == null or not is_instance_valid(ped) or not world.peds.peds.has(ped)):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(meet["who"]))
		var look := Humanoid.random_look(rng, 0.5)
		look["body"] = "f" if String(meet["who"]) in ["mia", "vera"] else "m"
		var p := world.peds.spawn_npc(meet["pos"], look, "friend")
		p.play("wave")
		meet["ped"] = p
	elif not near and ped != null:
		if is_instance_valid(ped) and world.peds.peds.has(ped):
			world.peds.recycle(ped)
		meet["ped"] = null

func _end_meet() -> void:
	remove_point("meet")
	var ped: Variant = meet.get("ped")
	if ped != null and is_instance_valid(ped) and world.peds.peds.has(ped):
		(ped as Ped).mission_tag = ""
		(ped as Ped).timer = 3.0
	meet = {}

func _met() -> void:
	if world.interactions.busy() or meet.is_empty():
		return
	var who := String(meet["who"])
	world.interactions.set_busy(true)
	world.player.play_emote("talk", 2.0)
	await world.hud.fade(1.0, 0.6)
	if not is_instance_valid(world) or world.respawning:
		return
	Game.skip_hours(1.0)
	PhoneData.befriend(who, 12)
	Progress.count("meetings")
	Progress.add_xp(35, "friends")
	Game.heal(30.0)
	match who:
		"artem": Progress.train("strength", 0.6)
		"leo": Progress.train("stamina", 0.4)
		"vera": Progress.train("med", 0.4)
		"mia": Progress.train("trade", 0.3)
	_end_meet()
	await world.hud.fade(0.0, 0.6)
	world.interactions.set_busy(false)
	world.hud.subtitle(PhoneData.name_of(who), ["Хорошо посидели! Надо чаще видеться.", "Спасибо за компанию!", "С тобой всегда интересно. До встречи!"][randi() % 3], PhoneData.color_of(who), 4.0)
	world.hud.notify("Дружба с %s: %d%%" % [PhoneData.name_of(who), PhoneData.friendship(who)], 3.0)

# ================================================================== job orders
func _new_order() -> void:
	var orders: Array = PhoneData.st()["orders"]
	var now := Game.day * 24.0 + Game.time_hours
	orders = orders.filter(func(o: Dictionary) -> bool: return float(o["until"]) > now)
	var id := String(Jobs.ORDER[randi() % Jobs.ORDER.size()])
	var n := randi_range(1, 3)
	var bonus := int((180 + 140 * n + 60 * Jobs.level(id)) * Progress.pay_factor() / 10.0) * 10
	var o := {"job": id, "n": n, "bonus": bonus, "until": now + 14.0}
	orders.append(o)
	while orders.size() > 6:
		orders.pop_front()
	PhoneData.st()["orders"] = orders
	PhoneData.message("jobs", "Заказ: %s, заданий — %d. Премия сверх оплаты: $%d. Предложение действует до %s." % [Jobs.DEFS[id]["name"], n, bonus, PhoneData.time_text(fmod(now + 14.0, 24.0))], false,
		[["Взять заказ", "order_yes"]], o)

func accept_order(o: Dictionary) -> void:
	if Game.day * 24.0 + Game.time_hours > float(o["until"]):
		PhoneData.message("jobs", "Этот заказ уже отдали другому.")
		return
	order = {"job": o["job"], "left": int(o["n"]), "bonus": int(o["bonus"]), "until": float(o["until"])}
	(PhoneData.st()["orders"] as Array).erase(o)
	var poi := world.jobs.start_poi(String(o["job"]))
	if world.jobs.job != String(o["job"]) and not poi.is_empty():
		world.hud.set_waypoint(poi["pos"], "Заказ: " + String(Jobs.DEFS[o["job"]]["name"]))
	PhoneData.note("jobs", "Заказ принят: %s, заданий: %d, премия $%d" % [Jobs.DEFS[o["job"]]["name"], int(o["n"]), int(o["bonus"])])

## a task of a job is done: experience, skills, and the order's bonus
func on_job_task(id: String, diff: int, pay: int) -> void:
	Progress.add_xp(25 + 15 * diff + mini(pay / 20, 60), "job")
	Progress.add_rep(1)
	match id:
		"mechanic", "tow": Progress.train("craft", 0.3)
		"paramedic", "doctor":
			Progress.train("med", 0.35)
			Progress.count("healed")
		"heli": Progress.train("pilot", 0.5)
		"builder": Progress.train("strength", 0.25)
		"police": Progress.train("shoot", 0.1)
	if id in ["taxi", "courier", "trucker", "bus", "food", "garbage"]:
		Progress.train("drive", 0.25)
	if not order.is_empty() and String(order["job"]) == id:
		order["left"] = int(order["left"]) - 1
		if int(order["left"]) <= 0:
			Bank.credit(int(order["bonus"]), "Премия за заказ: " + String(Jobs.DEFS[id]["name"]))
			PhoneData.message("jobs", "Заказ выполнен! Премия $%d уже на счёте." % int(order["bonus"]))
			Progress.count("orders")
			order = {}

# ================================================================== calls
## somebody rings: Tab answers
func incoming(who: String, text := "", opts: Array = []) -> void:
	if not ringing.is_empty() or world.missions.active != null or world.hud.menu_open():
		return
	if text == "":
		text = String(CHAT[who][randi() % (CHAT[who] as Array).size()]) if CHAT.has(who) else "Перезвоните, когда сможете."
		opts = [["Рад слышать! Поболтаем", "chat"], ["Встретимся?", "meet"], ["Я занят, позже", "bye"]]
	ringing = {"who": who, "text": text, "opts": opts, "t": 14.0}
	_ring_t = 0.0

func _tick_ring(delta: float) -> void:
	ringing["t"] = float(ringing["t"]) - delta
	_ring_t -= delta
	if _ring_t <= 0.0:
		_ring_t = 2.4
		Audio.play("phone_beep", -4.0)
	if float(ringing["t"]) <= 0.0 or world.player.dead or world.respawning:
		var who := String(ringing["who"])
		ringing = {}
		PhoneData.log_call(who, "missed")
		PhoneData.note("calls", "Пропущенный звонок: " + PhoneData.name_of(who))

func answer_ring() -> Dictionary:
	var r := ringing
	ringing = {}
	PhoneData.log_call(String(r["who"]), "in")
	return r

## the player calls: what the other side says and what can be answered
func call_to(who: String) -> Dictionary:
	PhoneData.log_call(who, "out")
	match who:
		"ray":
			var nx := _next_mission()
			return {"text": "Рэй на связи. Что нужно?", "opts": ([["Есть дело для меня?", "ray_job"]] if not nx.is_empty() else []) + [["Как там мастерская?", "ray_shop"], ["Пока!", "bye"]]}
		"nina": return {"text": "Нина слушает! Опять хочешь проиграть мне?", "opts": [["Где сегодня гоняют?", "nina_race"], ["Как быстрее проходить повороты?", "nina_tip"], ["Пока!", "bye"]]}
		"mia", "artem", "leo", "vera":
			if Game.time_hours < 7.0 or Game.time_hours > 23.5:
				PhoneData.befriend(who, -1)
				return {"text": "М-м-м… Ты время видел? Я сплю!", "opts": [["Прости!", "bye"]]}
			var o := [["Поболтать", "chat"], ["Встретимся?", "meet"]]
			if PhoneData.friendship(who) >= 50:
				o.append([{"mia": "Пришлёшь кофе?", "artem": "Дай программу тренировок", "leo": "Где сейчас клюёт?", "vera": "Мне нехорошо, поможешь?"}[who], "perk"])
			return {"text": "Привет! Рада тебя слышать." if who in ["mia", "vera"] else "Здорово! Как жизнь?", "opts": o + [["Пока!", "bye"]]}
		"emergency": return {"text": "Скорая помощь, что случилось?", "opts": [["Приезжайте ко мне ($%d)" % Law.med_price(280), "amb_me"], ["Рядом пострадавший", "amb_near"], ["Ошибся номером", "bye"]]}
		"police":
			var po := [["Сообщить о преступлении", "pol_report"], ["Сколько у меня штрафов?", "pol_fines"]]
			if Game.wanted > 0:
				po.push_front(["Я хочу сдаться", "pol_surrender"])
			return {"text": "Полиция Сан-Мирадо, слушаем вас.", "opts": po + [["Ничего, извините", "bye"]]}
		"mechanic": return {"menu": "mechanic"}
		"taxi": return {"menu": "taxi"}
		"tow": return {"text": "Эвакуатор. Вытащим, перевернём, довезём.", "opts": [["Вытащить мою машину ($120)", "tow_car"], ["Не нужно", "bye"]]}
		"bank": return {"text": "На счёте $%s, долгов $%s. Кредитный рейтинг: %s." % [fmt(Bank.balance()), fmt(Bank.debt_total()), Bank.score_text()], "opts": [["Открыть приложение банка", "app_bank"], ["Спасибо", "bye"]]}
		"realtor": return {"text": "«Новый дом», добрый день! Покупаете, снимаете или сдаёте?", "opts": [["Посмотреть предложения", "app_estate"], ["Спасибо, позже", "bye"]]}
		"sal": return {"text": "Сэл слушает. Есть отличные тачки, почти не битые!", "opts": [["Что в продаже?", "app_cars"], ["Пока", "bye"]]}
		"jobs": return {"text": "Биржа труда. Подобрать заказ?", "opts": [["Да, что-нибудь срочное", "job_order"], ["Показать работы", "app_jobs"], ["Нет, спасибо", "bye"]]}
		"biz":
			if Business.owned().is_empty():
				return {"text": "У вас пока нет предприятий. Купите первое — и я возьмусь за дела.", "opts": [["Что продаётся?", "app_biz"], ["Понятно", "bye"]]}
			return {"text": "Предприятий: %d, людей: %d. Ожидаемая прибыль за день: $%s." % [Business.owned().size(), Business.staff_total(), fmt(Business.total_estimate())], "opts": [["Открыть управление", "app_biz"], ["Отлично", "bye"]]}
		"city": return {"text": "Мэрия Сан-Мирадо. Неоплаченных штрафов: %d на сумму $%d." % [Law.fines().size(), Law.total()], "opts": [["Открыть «Город»", "app_city"], ["Спасибо", "bye"]]}
	return {"text": "Абонент недоступен.", "opts": [["Понятно", "bye"]]}

func _next_mission() -> Dictionary:
	for m in world.missions.map_markers():
		return {"pos": m[0], "name": m[3] if m.size() > 3 else "Миссия"}
	return {}

## the player said something: {} hangs up, else the next line; "app" opens an app of the phone
func call_choice(who: String, id: String) -> Dictionary:
	var bye := [["Пока!", "bye"]]
	match id:
		"bye": return {}
		"ray_job":
			var m := _next_mission()
			if m.is_empty():
				return {"text": "Пока тихо. Отдыхай!", "opts": bye}
			world.hud.set_waypoint(m["pos"], String(m["name"]))
			return {"text": "Есть одно дело. Скинул точку на карту.", "opts": bye}
		"ray_shop": return {"text": ["Работы полно. Заезжай — подвеску гляну.", "Турбины новые привезли. Твоей машине пойдёт.", "Всё путём, компадре."][randi() % 3], "opts": bye}
		"nina_race":
			for r in Activities.RACES:
				if not String(r["id"]) in Game.races_won:
					world.hud.set_waypoint(world.activities._race_start(r)[0], "Гонка: " + String(r["name"]))
					return {"text": "«%s». Приз $%d. Точка у тебя." % [r["name"], int(r["prize"])], "opts": bye}
			world.hud.set_waypoint(world.activities._race_start(Activities.RACES[0])[0], "Гонка")
			return {"text": "Ты всё выиграл! Но покататься ещё раз никто не мешает.", "opts": bye}
		"nina_tip":
			Progress.train("drive", 0.05)
			return {"text": ["Тормози до поворота, а не в нём. Из поворота — газ в пол.", "В снег и дождь ставь подходящую резину. Серьёзно!", "Ручник — только на пробелах между мыслями."][randi() % 3], "opts": bye}
		"chat":
			var key := "chat_" + who
			var first := int(PhoneData.st().get(key, -1)) != Game.day
			PhoneData.st()[key] = Game.day
			if first:
				PhoneData.befriend(who, 3)
			return {"text": String(CHAT[who][randi() % (CHAT[who] as Array).size()]) if CHAT.has(who) else "Ну ладно, мне пора.", "opts": [["Встретимся?", "meet"]] + bye}
		"meet":
			if PhoneData.friendship(who) < 10:
				return {"text": "Давай сначала получше познакомимся.", "opts": bye}
			_start_meet(who)
			return {"text": "Договорились! Точку скинул(а) сообщением.", "opts": bye}
		"perk": return _friend_perk(who)
		"amb_me": return _ambulance_me()
		"amb_near": return _ambulance_near()
		"pol_report":
			if city != null and city.has_method("report_to_police"):
				return {"text": String(city.call("report_to_police")), "opts": [["Спасибо", "bye"]]}
			return {"text": "Патруль проверит район. Спасибо за сигнал.", "opts": [["Спасибо", "bye"]]}
		"pol_fines": return {"text": "Неоплаченных: %d, всего $%d. Права: %s." % [Law.fines().size(), Law.total(), "действуют" if Law.licensed() else "приостановлены до дня %d" % int(Law.st()["license_until"])], "opts": [["Оплатить всё", "pol_pay"], ["Понятно", "bye"]]}
		"pol_pay":
			var e := Law.pay_all()
			return {"text": e if e != "" else "Всё оплачено. Соблюдайте правила!", "opts": bye}
		"pol_surrender":
			_surrender.call_deferred()
			return {}
		"tow_car": return _tow_me()
		"job_order":
			_new_order()
			return {"text": "Отправили предложение сообщением.", "opts": [["Спасибо", "bye"]]}
	if id.begins_with("app_"):
		return {"app": id.trim_prefix("app_")}
	return {}

func _friend_perk(who: String) -> Dictionary:
	var key := "perk_" + who
	if int(PhoneData.st().get(key, -1)) == Game.day:
		return {"text": "Сегодня уже помогал(а) — давай завтра.", "opts": [["Хорошо", "bye"]]}
	PhoneData.st()[key] = Game.day
	match who:
		"mia":
			Game.heal(25.0)
			world.player.stamina = 1.0
			return {"text": "Курьер уже у тебя. Двойной эспрессо, как ты любишь!", "opts": [["Спасибо!", "bye"]]}
		"artem":
			Progress.train("strength", 0.25)
			Progress.train("stamina", 0.25)
			return {"text": "Приседания, отжимания, бег. Сила и выносливость скажут спасибо.", "opts": [["Спасибо, тренер!", "bye"]]}
		"leo": return {"text": "На рассвете и в дождь клюёт лучше всего. А крупная рыба — у дальнего конца пирса.", "opts": [["Понял!", "bye"]]}
		"vera":
			Game.set_health(Game.max_health, Game.armor)
			return {"text": "Так, дыши глубже… Выпей вот это и ложись. Всё, жить будешь!", "opts": [["Ты лучший врач!", "bye"]]}
	return {}

# ================================================================== services on wheels
func _send(kind: String, place: Callable, done: Callable, seconds := 4.0) -> Array:
	var u := ServiceUnit.new()
	add_child(u)
	var err := u.start(world, kind, place, done, seconds)
	if err != "":
		u.queue_free()
		return [err, null]
	units.append(u)
	return ["", u]

func _busy_unit(kind: String) -> bool:
	return units.any(func(u: Variant) -> bool: return is_instance_valid(u) and (u as ServiceUnit).kind == kind and (u as ServiceUnit).state != ServiceUnit.St.LEAVE)

func _ambulance_me() -> Dictionary:
	if world.interactions.inside != null:
		return {"text": "Выйдите на улицу, иначе бригада вас не найдёт.", "opts": [["Хорошо", "bye"]]}
	if Game.wanted > 0:
		return {"text": "В районе перестрелка. Пока вас ищет полиция, бригаду не пошлём.", "opts": [["Понял", "bye"]]}
	if _busy_unit("ambulance"):
		return {"text": "Бригада уже в пути!", "opts": [["Жду", "bye"]]}
	var price := Law.med_price(280)
	if Game.funds() < price:
		return {"text": "Вызов стоит $%d, а на счёте пусто. До больницы — за $60 в приёмном." % price, "opts": [["Понял", "bye"]]}
	var r := _send("ambulance", world.map_pos, func() -> void: _healed_by_crew(price))
	if String(r[0]) != "":
		return {"text": String(r[0]), "opts": [["Понял", "bye"]]}
	(r[1] as ServiceUnit).for_player = true
	Game.life["med"]["calls"] = int(Game.life["med"]["calls"]) + 1
	return {"text": "Бригада выехала, будет примерно через %d с. Оставайтесь на месте!" % (r[1] as ServiceUnit).eta(), "opts": [["Жду", "bye"]]}

func _healed_by_crew(price: int) -> void:
	if world.player.dead or world.respawning:
		return
	if not Game.spend(price, "Скорая помощь"):
		world.hud.notify("Врач: «Вызов стоит $%d, а платить вам нечем». Бригада уезжает." % price, 5.0, Color(1.0, 0.7, 0.5))
		return
	Game.set_health(Game.max_health, Game.armor)
	Game.life["med"]["treated"] = int(Game.life["med"]["treated"]) + 1
	Audio.play("notify")
	world.hud.notify("Врач: «Готово, вы здоровы. Берегите себя!»%s" % (" Страховка оплатила 80 %." if Law.insured() else ""), 5.0, Color(0.6, 1.0, 0.7))

## somebody hurt in the street near the player
func hurt_ped(p: Vector3, r: float) -> Ped:
	var best: Ped = null
	var bd := r * r
	for q in world.peds.peds:
		if (q.state == Ped.S.DEAD or q.state == Ped.S.KNOCKED or q.has_meta("hurt")) and not q.has_meta("amb"):
			var d := q.global_position.distance_squared_to(p)
			if d < bd:
				bd = d
				best = q
	return best

func send_ambulance_to(ped: Ped) -> String:
	if _busy_unit("ambulance"):
		return "Бригада уже в пути!"
	ped.set_meta("amb", true)
	ped.timer = maxf(ped.timer, 140.0)       # the hurt person stays until the doctors come
	var at := ped.global_position
	var r := _send("ambulance", func() -> Vector3: return at, func() -> void: _treat(ped), 5.0)
	if String(r[0]) != "":
		ped.remove_meta("amb")
	return String(r[0])

func _ambulance_near() -> Dictionary:
	var ped := hurt_ped(world.map_pos(), 45.0)
	if ped == null:
		return {"text": "Рядом с вами никого нет? Не занимайте линию.", "opts": [["Извините", "bye"]]}
	var e := send_ambulance_to(ped)
	if e != "":
		return {"text": e, "opts": [["Понял", "bye"]]}
	Progress.count("helped")
	Progress.add_rep(2)
	Progress.add_xp(20, "help")
	return {"text": "Спасибо, что не прошли мимо! Бригада выехала.", "opts": [["Жду", "bye"]]}

## the doctors did what they could: the hurt person gets up again
func _treat(ped: Variant) -> void:
	if not is_instance_valid(ped) or not world.peds.peds.has(ped):
		return
	var p := ped as Ped
	p.remove_meta("amb")
	if p.has_meta("hurt"):
		p.remove_meta("hurt")
	p.health = 60.0
	p.body.rotation.x = 0.0
	p.body.position.y = 0.0
	p.mission_tag = ""
	p.collision_layer = Layers.PED
	p.state = Ped.S.IDLE
	p.timer = 6.0
	p.play("idle")
	if not p.cell.is_empty() or world.peds.adopt_sidewalk(p, p.global_position):
		p.timer = 5.0
	world.peds.show_bubble(p, "Спасибо, доктор…")

func _tow_me() -> Dictionary:
	var v := world.player.vehicle
	if v == null:
		var bd := 40.0
		for n in get_tree().get_nodes_in_group("vehicles"):
			var c := n as Vehicle
			if c != null and c.owned_id >= 0 and c.kind in ["car", "bike"] and c.global_position.distance_to(world.map_pos()) < bd:
				bd = c.global_position.distance_to(world.map_pos())
				v = c
	if v == null or not v.kind in ["car", "bike"]:
		return {"text": "А где машина? Вставайте рядом со своей или садитесь в неё.", "opts": [["Понял", "bye"]]}
	if v.has_meta("mission") or world.missions.active != null:
		return {"text": "На это дело мы не выезжаем.", "opts": [["Понятно", "bye"]]}
	if not Game.spend(120, "Эвакуатор"):
		return {"text": "Сначала деньги, потом трос.", "opts": [["Понятно", "bye"]]}
	_tow_out.call_deferred(v)
	return {"text": "Уже цепляем!", "opts": [["Спасибо", "bye"]]}

func _tow_out(v: Vehicle) -> void:
	await world.hud.fade(1.0, 0.4)
	if is_instance_valid(v) and not world.respawning:
		var sp := world.spawner.road_spot(v.global_position)
		if not sp.is_empty():
			v.global_transform = Transform3D(Basis(Vector3.UP, float(sp[1])), sp[0])
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			v.flooded = false
			world.builder.force_load(v.global_position)
	await world.hud.fade(0.0, 0.4)

func _surrender() -> void:
	world.hud._close_overlay()
	if Game.wanted > 0 and not world.respawning and not world.player.dead:
		if world.player.vehicle != null and absf(world.player.vehicle.speed) > 3.0:
			world.hud.notify("Сначала остановитесь.", 3.0)
			return
		surrendered = true
		world.busted()

var surrendered := false          # gave himself up: a shorter term

# ================================================================== notifications on the screen
func _on_phone_event(kind: String, who: String, text: String, urgent: bool) -> void:
	if world == null or world.hud == null or kind == "read":
		return
	if bool(PhoneData.st()["dnd"]) and not urgent:
		return
	world.hud.phone_banner(kind, who, text, urgent)

func _on_achievement(title: String, text: String) -> void:
	if world != null and world.hud != null:
		world.hud.achievement_banner(title, text)

# ================================================================== at home, in the garage, at the office
func cook() -> void:
	if not Game.spend(3, "Продукты"):
		return
	world.player.play_emote("eat", 2.5)
	Game.notify.emit("Домашняя еда: +%d здоровья" % Game.heal(25.0), 2.5)

## the own workshop: small damage can be mended by hand, the better the skill the more
func home_repair(pid: String) -> void:
	var items := []
	var top := 0.7 + 0.03 * Progress.skill_level("craft")
	for v in CarMarket.cars_in(pid):
		var rec: Dictionary = v
		if CarMarket.condition(v) >= top or is_instance_valid(world.spawner.owned_spawned.get(int(v["id"]))):
			continue
		var cost := int((top - CarMarket.condition(v)) * 500.0) + 20
		items.append({"text": "%s: починить до %d%%" % [CarMarket.title(v), int(top * 100)], "price": cost, "act": func() -> void:
			if Game.spend(cost, "Запчасти"):
				rec["health"] = top * 1000.0
				Progress.train("craft", 0.5)
				Game.skip_hours(1.0)
				Game.notify.emit("Готово: %s снова в форме." % CarMarket.title(rec), 3.0)
				world.hud.close_menu()})
	if items.is_empty():
		Game.notify.emit("Чинить своими руками здесь нечего (сами вы доведёте машину до %d%%, остальное — в мастерской)." % int(top * 100), 4.0)
		return
	world.hud.open_menu("Верстак", items)

## out of the garage at the wheel
func drive_out(id: int, poi: Dictionary) -> void:
	var it := world.interactions
	if it.busy() or Game.get_owned_vehicle(id).is_empty():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.35)
	if world.respawning or world.player.dead:
		it.set_busy(false)
		await world.hud.fade(0.0, 0.2)
		return
	it.leave_interior(true)
	world.teleport(it._return_pos, it._return_yaw)
	var sp := it.car_place(poi, String(Game.get_owned_vehicle(id)["model"]))
	var v := world.spawner.spawn_owned(id, sp[0], sp[1])
	if v != null:
		world.player.enter_vehicle(v)
	Audio.play("door_open", -6.0)
	await world.hud.fade(0.0, 0.35)
	it.set_busy(false)

func office_work() -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.5)
	Game.skip_hours(4.0)
	var pay := int((160 + 30 * Progress.level()) * Progress.pay_factor())
	Bank.credit(pay, "Работа в офисе")
	Progress.train("trade", 0.35)
	Progress.add_xp(25, "job")
	await world.hud.fade(0.0, 0.5)
	it.set_busy(false)
	world.hud.notify("Договоры подписаны: +$%d на счёт." % pay, 3.5)

## cars on the player's own places of the public car parks really stand there
func _tick_parking() -> void:
	if world.interactions.inside != null:
		return
	for p in Game.owned_properties:
		var poi: Dictionary = world.gen.poi_by_id.get(String(p), {})
		if not bool(poi.get("open", false)) or (poi["pos"] as Vector3).distance_to(world.player.global_position) > 170.0:
			continue
		var stalls: Array = poi["stalls"]
		var cars := CarMarket.cars_in(String(p))
		for i in mini(cars.size(), stalls.size()):
			var id := int(cars[i]["id"])
			if not is_instance_valid(world.spawner.owned_spawned.get(id)):
				world.spawner.clear_spot(stalls[i][0], 2.5)
				var v := world.spawner.spawn_owned(id, (stalls[i][0] as Vector3) + Vector3(0, 0.4, 0), float(stalls[i][1]))
				if v != null:
					v.handbrake = true

## a food place's own menu
const MENUS := {
	"coffee": [["Эспрессо", 3, 8], ["Капучино", 5, 12], ["Лавандовый раф", 7, 15], ["Чизкейк", 8, 22], ["Круассан", 4, 14]],
	"fine": [["Стейк рибай", 48, 90], ["Паста с трюфелем", 32, 70], ["Салат «Нисуаз»", 18, 40], ["Тирамису", 12, 25], ["Лимонад с мятой", 9, 12]],
	"fish": [["Гриль-дорадо", 26, 70], ["Севиче", 19, 45], ["Уха «Лагуна»", 15, 40], ["Креветки в чесноке", 22, 50], ["Кокосовая вода", 6, 10]],
	"cafe": [["Домашний завтрак", 11, 40], ["Суп дня", 8, 30], ["Сэндвич «Луна»", 9, 35], ["Кофе", 4, 10], ["Пирог с вишней", 6, 18]],
	"fun": [["Начос с сыром", 7, 25], ["Хот-дог", 6, 25], ["Картофель фри", 5, 18], ["Молочный коктейль", 6, 15], ["Газировка", 3, 5]],
	"gym": [["Протеиновый коктейль", 9, 20], ["Банан", 2, 8], ["Энергетический батончик", 4, 12], ["Вода", 2, 4]],
}
