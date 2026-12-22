class_name PhoneRace
extends RefCounted
## The app «Автоспорт»: races of the day, the season and its tables, the player's team (drivers can be sent to a race
## from here), records and the book of the test ground. Driving starts at the autodrome.

var ui: PhoneUI
var world: GameWorld

static var _me: PhoneRace

static func open(u: PhoneUI, w: GameWorld) -> void:
	_me = PhoneRace.new()
	_me.ui = u
	_me.world = w
	u.push("Автоспорт", _me._home)

const DIM := Color(0.7, 0.74, 0.82)

func _home() -> void:
	var s := Motorsport.st()
	ui.info("Старты: %d • победы: %d • подиумы: %d" % [int(s["starts"]), int(s["wins"]), int(s["podiums"])], 16)
	ui.button("Маршрут до автодрома", func() -> void: ui.go_to(Vector3(-3720, 4, 1324), "Автодром"))
	var away: Array = Motorsport.team()["away"] if Motorsport.has_team() else []
	ui.row("Гонки дня", "Что сегодня и какие призы", func() -> void: ui.push("Гонки дня", _today))
	if Motorsport.in_season():
		var r := Motorsport.round_cfg()
		ui.row(String(Motorsport.SERIES[Motorsport.season()["id"]][0]), "Этап %d из %d: %s" % [int(r["round"]), int(r["of"]), Lang.t(String(Motorsport.TRACKS[r["track"]][0]))], func() -> void: ui.push("Чемпионат", _season))
	else:
		ui.row("Чемпионаты", "Шесть кубков: от обычных машин до прототипов", func() -> void: ui.push("Чемпионаты", _series))
	ui.row("Моя команда", ("«%s»" % Motorsport.team_name()) + (" • на выезде: %d" % away.size() if not away.is_empty() else "") if Motorsport.has_team() else "Основать можно на автодроме за %s" % PhoneApps.m(Motorsport.TEAM_FEE), func() -> void: ui.push("Моя команда", _team))
	ui.row("Рекорды", "Лучшие круги, кубки и медали", func() -> void: ui.push("Рекорды", _records))
	ui.row("Журнал полигона", "Замеры ваших машин: %d" % (s["tests"] as Array).size(), func() -> void: ui.push("Журнал полигона", _tests))
	ui.section("Последние гонки")
	if (s["log"] as Array).is_empty():
		ui.info("Вы ещё не участвовали в гонках.", 15, DIM)
	for l in (s["log"] as Array).slice(0, 8):
		ui.info("%s%s" % [l["t"], "   +$%s" % Life.fmt(int(l["m"])) if int(l["m"]) > 0 else ""], 15)

func _today() -> void:
	for c in Motorsport.today():
		var cc: Dictionary = c
		var st := Motorsport.done_today(String(c["id"]))
		ui.row(Motorsport.title(c), "%s • приз %s" % [Motorsport.class_name_of(String(c["cls"])), PhoneApps.m(int(c["prize"]))], func() -> void: ui.push("Гонка", _race.bind(cc)), ["", "✓", "едет команда"][st])
	ui.info("Список меняется каждый день.", 14, DIM)

func _race(c: Dictionary) -> void:
	var cls := String(c["cls"])
	ui.info(Motorsport.title(c), 22, Color.WHITE)
	ui.info(String(Motorsport.KINDS[c["kind"]][1]), 16)
	ui.info("Приз победителю %s, взнос %s" % [PhoneApps.m(int(c["prize"])), PhoneApps.m(int(c.get("fee", 0)))], 16, UIStyle.MONEY)
	ui.button("Маршрут до автодрома", func() -> void: ui.go_to(Vector3(-3720, 4, 1324), "Автодром"))
	var st := Motorsport.done_today(String(c["id"]))
	if st == 1:
		ui.info("Эту гонку вы сегодня уже выиграли.", 15, DIM)
		return
	if st == 2:
		ui.info("Команда уже едет эту гонку.", 15, DIM)
		return
	ui.section("Отправить команду")
	if not Motorsport.has_team():
		ui.info("Своей команды пока нет.", 15, DIM)
		return
	var n := 0
	for d in Motorsport.drivers():
		var nm := String(d["name"])
		if (Motorsport.team()["away"] as Array).any(func(a: Dictionary) -> bool: return String(a["drv"]) == nm):
			continue
		for id in Motorsport.team_cars():
			var cid: int = id
			var rec := Game.get_owned_vehicle(cid)
			if rec.is_empty() or not Motorsport.fits(cls, Motorsport.index(String(rec["model"]), rec.get("upgrades", {}))):
				continue
			n += 1
			ui.row(nm, CarMarket.title(rec), func() -> void: ui.act(Motorsport.send(c, nm, cid), "Команда выехала на гонку"))
	if n == 0:
		ui.info("Нужен свободный пилот и машина класса «%s» в боксах." % Motorsport.class_name_of(cls), 15, DIM)
	else:
		ui.info("Результат придёт уведомлением через 3 часа игры.", 14, DIM)

func _series() -> void:
	for id: String in Motorsport.SERIES_ORDER:
		var q: Array = Motorsport.SERIES[id]
		var cup := int((Motorsport.st()["cups"] as Dictionary).get(id, 0))
		ui.row(String(q[0]), "%s • этапов: %d • приз %s" % [Motorsport.class_name_of(String(q[1])), (q[2] as Array).size(), PhoneApps.m(int(q[4][0]))], func() -> void: ui.push(String(q[0]), _cup.bind(id)), "%d-е место" % cup if cup > 0 else "")

func _cup(id: String) -> void:
	var q: Array = Motorsport.SERIES[id]
	for x in q[2]:
		ui.info("• %s, кругов: %d" % [Lang.t(String(Motorsport.TRACKS[x[0]][0])), int(x[1])], 16)
	ui.info("Призы за сезон: $%s, $%s, $%s. Победа команды — ещё половина." % [Life.fmt(int(q[4][0])), Life.fmt(int(q[4][1])), Life.fmt(int(q[4][2]))], 16, UIStyle.MONEY)
	if Motorsport.in_season():
		return
	var why := Motorsport.can_enter(id)
	if why != "":
		ui.info(why, 15, Color(1, 0.6, 0.5))
	ui.button("Записаться — $%s" % Life.fmt(int(q[3])), func() -> void:
		var e := Motorsport.enter(id)
		if e == "":
			ui.home()
			open(ui, world)
			ui.toast("Вы в списке участников")
		else:
			ui.act(e, ""), PhoneApps.GREEN, why == "")

func _season() -> void:
	if not Motorsport.in_season():
		ui.info("Сезон закончен.", 16)
		return
	var c := Motorsport.season()
	var q: Array = Motorsport.SERIES[c["id"]]
	ui.section("Этапы")
	for i in (q[2] as Array).size():
		var x: Array = q[2][i]
		var done := i < (c["res"] as Array).size()
		ui.info("%d. %s%s" % [i + 1, Lang.t(String(Motorsport.TRACKS[x[0]][0])), " — %d-е место" % int(c["res"][i]) if done else ""], 16, Color.WHITE if i == int(c["round"]) else DIM)
	ui.button("Маршрут до автодрома", func() -> void: ui.go_to(Vector3(-3720, 4, 1324), "Автодром"))
	ui.section("Пилоты")
	var k := 0
	for r in Motorsport.table():
		k += 1
		_line("%d. %s" % [k, Lang.t(String(r["name"]))], str(int(r["p"])), bool(r["me"]))
	ui.section("Команды")
	k = 0
	for r in Motorsport.team_table():
		k += 1
		_line("%d. %s" % [k, Lang.t(String(r["name"]))], str(int(r["p"])), bool(r["me"]))

func _line(a: String, b: String, hot := false) -> void:
	var h := HBoxContainer.new()
	ui.body.add_child(h)
	var col := UIStyle.ACCENT if hot else Color(0.85, 0.87, 0.92)
	var l := UIStyle.label(a, 16, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	h.add_child(UIStyle.label(b, 16, col))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 0)
	h.add_child(gap)

func _team() -> void:
	if not Motorsport.has_team():
		ui.info("Название и цвет появятся на боксах автодрома. Можно нанимать пилотов и механиков, взять инженера, подписать спонсоров, держать в боксах четыре машины, ездить чемпионаты вдвоём с напарником и отправлять команду на гонки без вас.", 16)
		ui.button("Маршрут до автодрома", func() -> void: ui.go_to(Vector3(-3720, 4, 1324), "Автодром"))
		return
	var t := Motorsport.team()
	ui.info("«%s»" % t["name"], 26, Color(String(t["color"])).lerp(Color.WHITE, 0.35))
	ui.info("Расходы в день: $%s" % Life.fmt(Motorsport.wages()), 16)
	if int(t["unpaid"]) > 0:
		ui.info("Дней без зарплаты: %d. После трёх люди уйдут." % int(t["unpaid"]), 15, Color(1, 0.6, 0.5))
	ui.section("Пилоты")
	for d in Motorsport.drivers():
		_line(String(d["name"]), "%d%%" % int(float(d["skill"]) * 100.0))
	if Motorsport.drivers().size() < 2:
		for k in Motorsport.AGENTS.size():
			var a: Array = Motorsport.AGENTS[k]
			if Motorsport.drivers().any(func(d: Dictionary) -> bool: return String(d["name"]) == String(a[0])):
				continue
			var kk := k
			ui.row("Нанять: %s" % a[0], "Мастерство %d%% • %s сразу, %s в день" % [int(float(a[1]) * 100.0), PhoneApps.m(int(a[3])), PhoneApps.m(int(a[2]))], func() -> void: ui.act(Motorsport.hire(kk), "Контракт подписан"))
	ui.section("Боксы")
	for id in Motorsport.team_cars():
		var rec := Game.get_owned_vehicle(id)
		if not rec.is_empty():
			_line(CarMarket.title(rec), str(Motorsport.index(String(rec["model"]), rec.get("upgrades", {}))))
	if Motorsport.team_cars().is_empty():
		ui.info("Пусто. Машины ставят в боксы на автодроме.", 15, DIM)
	if not (t["away"] as Array).is_empty():
		ui.section("На выезде")
		for a in t["away"]:
			ui.info("%s: %s" % [a["drv"], Motorsport.title(a["cfg"])], 15)
	ui.section("Спонсоры")
	for sid: String in Motorsport.SPONSOR_ORDER:
		var q: Array = Motorsport.SPONSORS[sid]
		var st := Motorsport.sponsor_state(sid)
		ui.row(String(q[0]), "%s за старт, +%s за подиум" % [PhoneApps.m(int(q[2])), PhoneApps.m(int(q[3]))], func() -> void: ui.act(Motorsport.sign_sponsor(sid), "Контракт на 10 гонок подписан"), "контракт" if st == "on" else ("нужно подиумов: %d" % int(q[1]) if st == "locked" else ""), Color(0.12, 0.13, 0.18), st == "open")

func _records() -> void:
	for t: String in Motorsport.TRACK_ORDER:
		var n := 0
		for c: String in Motorsport.CLASS_ORDER:
			if Motorsport.best(t, c) > 0.0:
				n += 1
				if n == 1:
					ui.section(String(Motorsport.TRACKS[t][0]))
				_line(Motorsport.class_name_of(c), Motorsport.time_text(Motorsport.best(t, c)))
	if (Motorsport.st()["best"] as Dictionary).is_empty():
		ui.info("Проедьте круг на любой трассе — время появится здесь.", 16, DIM)
	ui.section("Кубки")
	for id: String in Motorsport.SERIES_ORDER:
		var p := int((Motorsport.st()["cups"] as Dictionary).get(id, 0))
		_line(String(Motorsport.SERIES[id][0]), "—" if p == 0 else "%d-е место" % p, p == 1)
	ui.section("Медали")
	var md: Dictionary = Motorsport.st()["medals"]
	if md.is_empty():
		ui.info("Медали дают в гонках на время.", 15, DIM)
	for k: String in md:
		var a := k.split(":")
		_line("%s • %s" % [Lang.t(String(Motorsport.TRACKS[a[0]][0])), Lang.t(Motorsport.class_name_of(a[1]))], ["", "бронза", "серебро", "золото"][int(md[k])], int(md[k]) == 3)

func _tests() -> void:
	var l: Array = Motorsport.st()["tests"]
	if l.is_empty():
		ui.info("На полигоне автодрома измеряют разгон, максимальную скорость, торможение, управляемость и сцепление — на сухой, мокрой и снежной дороге. Результаты появятся здесь.", 16)
		ui.button("Маршрут до автодрома", func() -> void: ui.go_to(Vector3(-3720, 4, 1324), "Автодром"))
	for q in l:
		var rec: Dictionary = q
		ui.row(String(q["car"]), "%s • день %d" % [Lang.t(String(q["su"])), int(q["day"])], func() -> void: ui.push(String(rec["car"]), _sheet.bind(rec)))

func _sheet(rec: Dictionary) -> void:
	ui.info("Настройки: %s" % Lang.t(String(rec["su"])), 16, DIM)
	for w in TestGround.WEATHER:
		if String(w[0]) == String(rec["w"]):
			ui.info("Погода: %s" % Lang.t(String(w[1])), 16, DIM)
	for k: String in TestGround.FIG_ORDER:
		if (rec["v"] as Dictionary).has(k):
			_line(String(TestGround.FIGS[k][0]), TestGround.show_fig(k, float(rec["v"][k])))
