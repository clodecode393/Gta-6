class_name RacePanel
extends Control
## The window of motorsport: races of the day, championships, training on any track, the test ground with its book of
## results, the player's own team and the records. Everything chosen here is really driven outside (RaceWorld).

const TABS := [["races", "Гонки дня"], ["champ", "Чемпионаты"], ["free", "Тренировка"], ["test", "Полигон"], ["team", "Команда"], ["records", "Рекорды"]]
const WETS := [["", "Как на улице"], ["clear", "Сухо"], ["rain", "Дождь"], ["heavy_rain", "Ливень"], ["fog", "Туман"], ["snow", "Снег"], ["blizzard", "Метель"]]
const DIM := Color(0.7, 0.73, 0.82)

static var keep := {}           # choices that stay for the next time

var world: GameWorld
var hud: HUD
var rw: RaceWorld
var tab := "races"
var sel := {}                   # the chosen race
var key: Variant = ""           # the chosen car
var quali := false
var free := {"kind": "race", "cls": "road", "track": "gp", "laps": 3, "weather": "", "rivals": 7, "dist": 402.3}
var progs := {"strip": true}
var weather := "clear"
var by_driver := true
var sets := {}                  # names of the set-ups to compare
var shown: Array = []           # results side by side (indices)
var _side: VBoxContainer
var _mid: VBoxContainer
var _right: VBoxContainer
var _msg: Label
var _name: LineEdit
var res := {}

static func open(w: GameWorld, t := "races") -> RacePanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := RacePanel.new()
	s.world = w
	s.hud = w.hud
	s.rw = w.race
	if t == "strip":
		s.tab = "free"
		s.free["kind"] = "drag"
	else:
		s.tab = t
	for k in keep:
		if k == "free" and t == "strip":
			continue
		s.set(k, keep[k])
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

## the sheet after the finish
static func results(w: GameWorld, r: Dictionary) -> RacePanel:
	var o := w.hud._open_overlay(true)
	var s := RacePanel.new()
	s.world = w
	s.hud = w.hud
	s.rw = w.race
	s.tab = "result"
	s.res = r
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.045, 0.065, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var all := VBoxContainer.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.offset_left = 18; all.offset_right = -18; all.offset_top = 12; all.offset_bottom = -12
	add_child(all)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	all.add_child(row)
	_side = _column(row, 196)
	_mid = _column(row, 0)
	_right = _column(row, 404)
	_msg = UIStyle.label("", 16, DIM)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_msg)
	refresh()

func _column(row: Control, w: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(w, 0)
	if w == 0.0:
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	return v

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if tab != "result":
		keep = {"key": key, "quali": quali, "free": free, "progs": progs, "weather": weather, "by_driver": by_driver}
	hud._close_overlay()

func say(t: String, ok := true) -> void:
	_msg.text = t
	_msg.add_theme_color_override("font_color", Color(0.5, 0.95, 0.55) if ok else Color(1.0, 0.5, 0.45))
	Audio.play("cash" if ok else "ui_error", -8.0)

## does something that answers with an error text ("" is good), then draws the page anew
func _try(e: String, good: String) -> void:
	refresh()
	say(e if e != "" else good, e == "")

func refresh() -> void:
	for c in [_side, _mid, _right]:
		for x in c.get_children():
			c.remove_child(x)
			x.queue_free()
	_side.add_child(UIStyle.label("АВТОСПОРТ", 24, UIStyle.ACCENT, true))
	if tab == "result":
		_result()
		return
	for t in TABS:
		var id: String = t[0]
		_side.add_child(UIStyle.button(("● " if id == tab else "") + String(t[1]), func() -> void:
			tab = id
			sel = {}
			_msg.text = ""
			refresh(), 18))
	_side.add_child(_gap(10))
	var s := Motorsport.st()
	_info(_side, "Счёт: $%s" % Life.fmt(Game.funds()), UIStyle.MONEY)
	_info(_side, "Старты: %d • победы: %d" % [int(s["starts"]), int(s["wins"])])
	_info(_side, "Подиумы: %d • болельщики: %s" % [int(s["podiums"]), Life.fmt(int(s["fans"]))])
	_side.add_child(_gap(10))
	if Autodrome.BOUNDS.grow(200.0).has_point(Vector2(world.map_pos().x, world.map_pos().z)):
		_info(_side, "Вы на автодроме")
	else:
		_side.add_child(UIStyle.button("Маршрут к автодрому", func() -> void:
			close()
			world.hud.set_waypoint(Vector3(-3720, 4, 1330), "Автодром"), 16))
	_side.add_child(UIStyle.button("Закрыть", close, 18))
	call("_page_" + tab)

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _info(to: Control, t: String, c := DIM, size_ := 16) -> Label:
	var l := UIStyle.label(t, size_, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.add_child(l)
	return l

func _head(to: Control, t: String) -> void:
	to.add_child(UIStyle.label(t, 20, UIStyle.ACCENT2, true))

func _pick(to: Control, t: String, on: bool, cb: Callable, size_ := 16) -> Button:
	var b := UIStyle.button(("● " if on else "") + t, cb, size_)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.add_child(b)
	return b

## a row of choices
func _choice(to: Control, list: Array, now: Variant, cb: Callable, cols := 3) -> void:
	var g := GridContainer.new()
	g.columns = cols
	to.add_child(g)
	for x in list:
		var v: Variant = x[0]
		_pick(g, String(x[1]), v == now, func() -> void:
			cb.call(v)
			refresh())

func _table(to: Control, rows: Array, widths: Array, hot := -1) -> void:
	var g := GridContainer.new()
	g.columns = widths.size()
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 1)
	g.clip_contents = true
	to.add_child(g)
	for r in rows.size():
		for k in widths.size():
			var l := UIStyle.label(String(rows[r][k]) if k < (rows[r] as Array).size() else "", 16, UIStyle.ACCENT2 if r == 0 else (Color(1, 0.88, 0.4) if r == hot else Color(0.9, 0.91, 0.95)))
			l.custom_minimum_size = Vector2(widths[k], 0)
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.clip_text = float(widths[k]) > 0.0
			g.add_child(l)

# ------------------------------------------------------------------ races of the day
func _weather_name(w: String) -> String:
	for q in WETS:
		if String(q[0]) == w:
			return String(q[1])
	return w

func _page_races() -> void:
	_head(_mid, "Гонки дня: %s" % Lang.t("день %d") % Game.day)
	for c in Motorsport.today():
		var cc: Dictionary = c
		var st := Motorsport.done_today(String(c["id"]))
		var t := "%s\n%s • %s • %s • приз $%s" % [Motorsport.title(c), Motorsport.class_name_of(String(c["cls"])), _laps_text(c), _weather_name(String(c["weather"])).to_lower() if String(c["weather"]) != "" else "погода как на улице", Life.fmt(int(c["prize"]))]
		if st == 1:
			t += "  ✓ выиграна"
		elif st == 2:
			t += "  (едет команда)"
		_pick(_mid, t, String(sel.get("id", "?")) == String(c["id"]), func() -> void:
			sel = cc
			refresh())
	if sel.is_empty():
		_head(_right, "Выберите гонку")
		_info(_right, "Класс машины считается по времени круга на большой трассе: Kia Rio — 600, Porsche 911 — 702, Bugatti Chiron — 892. Прокатную машину дадут в любом классе.")
		return
	_race_sheet(sel)

func _laps_text(c: Dictionary) -> String:
	match String(c["kind"]):
		"elim": return "на выбывание"
		"drag": return "3 дуэли"
		"trial": return "3 круга на время"
		"practice": return "без ограничений"
	return "%s кр., %s км" % [str(int(c["laps"])), ("%.1f" % (Motorsport.track(String(c["track"])).length * int(c["laps"]) / 1000.0)).replace(".", ",")]

## what the race is, which car, and off
func _race_sheet(c: Dictionary, champ := false) -> void:
	var cls := String(c["cls"])
	var kind := String(c["kind"])
	_head(_right, String(Motorsport.TRACKS[c["track"]][0]))
	var lt := _laps_text(c)
	_info(_right, String(Motorsport.KINDS[kind][1]) + ". " + lt.left(1).to_upper() + lt.substr(1).trim_suffix(".") + ".")
	if kind != "drag":
		_info(_right, "Рекорд класса «%s»: %s" % [Motorsport.class_name_of(cls), Motorsport.time_text(Motorsport.best(String(c["track"]), cls))])
	if kind == "trial":
		var md := Motorsport.medals(String(c["track"]), cls)
		_info(_right, "По сухому: золото %s, серебро %s, бронза %s" % [Motorsport.time_text(md[0]), Motorsport.time_text(md[1]), Motorsport.time_text(md[2])])
	if int(c.get("fee", 0)) > 0:
		_info(_right, "Взнос $%s, приз победителю $%s" % [Life.fmt(int(c["fee"])), Life.fmt(int(c["prize"]))], UIStyle.MONEY)
	_cars_list(cls)
	if kind in ["race", "elim"]:
		_pick(_right, "Квалификация: круг за место на старте", quali, func() -> void:
			quali = not quali
			refresh())
		_info(_right, "Без неё вы стартуете последним.", DIM, 14)
	_head(_right, "Соперники")
	var lv: Array = []
	for k in Motorsport.LEVELS.size():
		lv.append([k, Motorsport.LEVELS[k][0]])
	if kind in ["race", "elim", "drag"]:
		_choice(_right, lv, int(Motorsport.st()["level"]), func(v: Variant) -> void: Motorsport.st()["level"] = v, 2)
	_right.add_child(_gap(6))
	_tyres_hint(c)
	_engineer(c)
	var car := _car_row(cls)
	var cost := int(c.get("fee", 0)) + int(car.get("price", 0))
	var go := UIStyle.button("НА СТАРТ" + (" — $%s" % Life.fmt(cost) if cost > 0 else ""), func() -> void: start(c), 22)
	go.disabled = car.is_empty() or not bool(car["ok"])
	_right.add_child(go)
	if not champ and Motorsport.has_team() and kind != "practice" and String(c.get("id", "")) != "" and Motorsport.done_today(String(c["id"])) == 0:
		_head(_right, "Отправить команду")
		_info(_right, "Пилот поедет сам, результат придёт через 3 часа игры.", DIM, 14)
		for d in Motorsport.drivers():
			for id in Motorsport.team_cars():
				var nm := String(d["name"])
				var cid: int = id
				var rec := Game.get_owned_vehicle(id)
				if Motorsport.fits(cls, Motorsport.index(String(rec["model"]), rec.get("upgrades", {}))):
					_pick(_right, "%s • %s" % [nm, CarMarket.title(rec)], false, func() -> void: _try(Motorsport.send(c, nm, cid), "Команда выехала на гонку"))

func _cars_list(cls: String) -> void:
	_head(_right, "Машина (класс «%s», до %s)" % [Motorsport.class_name_of(cls), str(int(Motorsport.CLASSES[cls][2])) if int(Motorsport.CLASSES[cls][2]) < 9999 else "∞"])
	var l := rw.cars_for(cls)
	var known := false
	for q in l:
		if str(q["key"]) == str(key) and bool(q["ok"]):
			known = true
	if not known:
		for q in l:
			if bool(q["ok"]):
				key = q["key"]
				break
	var n := 0
	for q in l:
		if not bool(q["ok"]) and n > 9:
			continue
		n += 1
		var kk: Variant = q["key"]
		var b := _pick(_right, "%s  [%d]%s" % [("Сейчас: " if str(kk) == "now" else "") + String(q["name"]), int(q["ix"]), " $%s" % Life.fmt(int(q["price"])) if q.has("price") else ""], str(kk) == str(key), func() -> void:
			key = kk
			refresh())
		b.disabled = not bool(q["ok"])

func _car_row(cls: String) -> Dictionary:
	for q in rw.cars_for(cls):
		if str(q["key"]) == str(key):
			return q
	return {}

## water and snow of a race: [wet, snow]
func _road_of(c: Dictionary) -> Array:
	var w := String(c.get("weather", ""))
	if w == "":
		return [world.sky.wetness, world.sky.snow_cover]
	return [0.8 if w in ["rain", "heavy_rain"] else 0.0, 0.75 if w in ["snow", "blizzard"] else 0.0]

## the tyres are wrong for this weather: say so, and offer the right ones on the spot
func _tyres_hint(c: Dictionary) -> void:
	var q := _car_row(String(c["cls"]))
	if q.is_empty() or str(key) == "hire":
		return
	var road := _road_of(c)
	if float(road[0]) < 0.3 and float(road[1]) < 0.2:
		return
	var up: Dictionary = q["up"]
	var has := String(up["setup"]["tyre"]) if up.get("setup") is Dictionary else String(up.get("tyres", "road"))
	var need := "rain" if float(road[1]) < 0.2 else "wsport"
	if Tyres.grip(has, road[0], road[1]) > Tyres.grip(need, road[0], road[1]) - 0.06:
		return
	_info(_right, "На машине шины «%s»: в такую погоду соперники на подходящих шинах будут намного быстрее." % Tyres.name_of(has), Color(1, 0.75, 0.45))
	var pr := SetupPanel.tyre_price(up, need)
	_right.add_child(UIStyle.button("Поставить «%s»%s" % [Tyres.name_of(need), " — $%s" % Life.fmt(pr) if pr > 0 else ""], func() -> void: _try(fit_tyres(need), "Шины стоят"), 16))

## other tyres on the chosen car; "" when done
func fit_tyres(t: String) -> String:
	var up := _parts()
	if up.is_empty() and str(key) != "now" and Game.get_owned_vehicle(int(key)).is_empty():
		return "Нет такой машины."
	var pr := SetupPanel.tyre_price(up, t)
	if pr > 0 and not Game.can_afford(pr):
		return "Комплект «%s» стоит $%s." % [Tyres.name_of(t), Life.fmt(pr)]
	if pr > 0:
		Game.charge(pr, "Шины: " + Tyres.name_of(t))
	SetupPanel.own_tyre(up, t)
	if up.get("setup") is Dictionary:
		up["setup"]["tyre"] = t
		up["setup"]["press"] = float(Tyres.DATA[t]["press"])
		up["setup"]["width"] = float(Tyres.DATA[t]["width"])
	up["tyres"] = t
	_mount(up)
	return ""

## the parts of the chosen car (the very dictionary that is saved)
func _parts() -> Dictionary:
	if str(key) == "now":
		return world.player.vehicle.upgrades
	var rec := Game.get_owned_vehicle(int(key))
	if rec.is_empty():
		return {}
	if not rec.has("upgrades"):
		rec["upgrades"] = {}
	return rec["upgrades"]

func _mount(up: Dictionary) -> void:
	if str(key) == "now":
		world.player.vehicle.apply_upgrades(up)
		world.spawner.save_owned_state()
		return
	var out: Variant = world.spawner.owned_spawned.get(int(key))
	if is_instance_valid(out):
		(out as Vehicle).apply_upgrades(up)

## the team's engineer finds the fastest set-up for this track and this weather
func _engineer(c: Dictionary) -> void:
	var lv := int(Motorsport.team().get("eng", 0)) if Motorsport.has_team() else 0
	if String(c["kind"]) == "drag" or str(key) == "hire" or str(key) == "":
		return
	if lv == 0:
		_info(_right, "Инженер команды подобрал бы настройки под эту трассу (раздел «Команда»).", DIM, 14)
		return
	_right.add_child(UIStyle.button("Инженер: настроить под трассу и погоду", func() -> void:
		var e := engineer(c, lv)
		_try("" if e.begins_with("+") else e, e.trim_prefix("+")), 16))

## returns "+text" when it worked, else what is wrong
func engineer(c: Dictionary, lv: int) -> String:
	if str(key) == "now" and world.player.vehicle.owned_id < 0:
		return "Инженер работает только с вашими машинами."
	var row := _car_row(String(c["cls"]))
	if row.is_empty():
		return "Нет такой машины."
	var up := _parts()
	var model := String(row["model"])
	var spec := VehicleCatalog.spec(model)
	if not RaceSetup.can_tune(spec):
		return "Эту машину настраивать нельзя."
	var road := _road_of(c)
	var wet: float = road[0]
	var snow: float = road[1]
	var t := Motorsport.track(String(c["track"]))
	var before := t.lap_time(RaceLine.sheet(spec, up, wet, snow))
	var r := Motorsport.tune(spec, up, String(c["track"]), wet, snow, lv)
	var need := SetupPanel.tyre_price(up, String(r["setup"]["tyre"]))
	if need > 0:
		if not Game.can_afford(need):
			return "Нужны шины «%s» за $%s." % [Tyres.name_of(String(r["setup"]["tyre"])), Life.fmt(need)]
		Game.charge(need, "Шины: " + Tyres.name_of(String(r["setup"]["tyre"])))
		SetupPanel.own_tyre(up, String(r["setup"]["tyre"]))
	RaceSetup.put(up, r["setup"])
	_mount(up)
	return "+Настройки «%s» стоят на машине: круг быстрее на %.2f с." % [String(r["setup"]["name"]), maxf(before - float(r["time"]), 0.0)]

func start(c: Dictionary) -> void:
	var e := rw.can_go()
	if e != "":
		say(e, false)
		return
	var k: Variant = key
	var q := quali and String(c["kind"]) in ["race", "elim"]
	close()
	rw.go(c, k, q)

# ------------------------------------------------------------------ championships
func _page_champ() -> void:
	if Motorsport.in_season():
		var c := Motorsport.season()
		var q: Array = Motorsport.SERIES[c["id"]]
		var r := Motorsport.round_cfg()
		_head(_mid, "%s: этап %d из %d" % [Lang.t(String(q[0])), int(r["round"]), int(r["of"])])
		var rows: Array = [["", "Пилот", "Команда", "Победы", "Очки"]]
		var tab_ := Motorsport.table()
		var me := -1
		for i in tab_.size():
			rows.append([str(i + 1), tab_[i]["name"], tab_[i]["team"], str(tab_[i]["w"]), str(tab_[i]["p"])])
			if bool(tab_[i]["me"]):
				me = i + 1
		_table(_mid, rows, [26, 170, 190, 70, 50], me)
		_mid.add_child(_gap(8))
		_head(_mid, "Командный зачёт")
		rows = [["", "Команда", "Очки"]]
		me = -1
		var tt := Motorsport.team_table()
		for i in tt.size():
			rows.append([str(i + 1), tt[i]["name"], str(tt[i]["p"])])
			if bool(tt[i]["me"]):
				me = i + 1
		_table(_mid, rows, [26, 240, 60], me)
		_mid.add_child(_gap(8))
		_head(_mid, "Этапы")
		for i in (q[2] as Array).size():
			var x: Array = q[2][i]
			_info(_mid, "%d. %s, %d кр.%s%s" % [i + 1, Lang.t(String(Motorsport.TRACKS[x[0]][0])), x[1], ", " + Lang.t(_weather_name(String(x[2]))).to_lower() if String(x[2]) != "" else "", " — %d-е место" % int(c["res"][i]) if i < (c["res"] as Array).size() else ""], Color.WHITE if i == int(c["round"]) else DIM)
		_mid.add_child(_gap(8))
		_mid.add_child(UIStyle.button("Бросить чемпионат", func() -> void:
			Motorsport.quit_season()
			_try("", "Вы снялись с чемпионата"), 16))
		_race_sheet(r, true)
		return
	_head(_mid, "Чемпионаты")
	for id: String in Motorsport.SERIES_ORDER:
		var q2: Array = Motorsport.SERIES[id]
		var cup := int((Motorsport.st()["cups"] as Dictionary).get(id, 0))
		var iid := id
		_pick(_mid, "%s%s\n%s • этапов: %d • взнос $%s • приз $%s" % ["🏆 " if cup == 1 else "", q2[0], Motorsport.class_name_of(String(q2[1])), (q2[2] as Array).size(), Life.fmt(int(q2[3])), Life.fmt(int(q2[4][0]))], String(sel.get("series", "")) == id, func() -> void:
			sel = {"series": iid}
			refresh())
	if not sel.has("series"):
		_info(_right, "Очки за места: 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 и одно за быстрый круг. Соперники — одни и те же пилоты весь сезон. Прогресс сохраняется.")
		return
	var sid := String(sel["series"])
	var q3: Array = Motorsport.SERIES[sid]
	_head(_right, String(q3[0]))
	for x in q3[2]:
		_info(_right, "• %s, %d кр.%s" % [Lang.t(String(Motorsport.TRACKS[x[0]][0])), x[1], ", " + Lang.t(_weather_name(String(x[2]))).to_lower() if String(x[2]) != "" else ""])
	_info(_right, "Призы за сезон: $%s, $%s, $%s. Победа команды — ещё половина." % [Life.fmt(int(q3[4][0])), Life.fmt(int(q3[4][1])), Life.fmt(int(q3[4][2]))], UIStyle.MONEY)
	var why := Motorsport.can_enter(sid)
	if why != "":
		_info(_right, why, Color(1, 0.6, 0.5))
	var b := UIStyle.button("Записаться — $%s" % Life.fmt(int(q3[3])), func() -> void: _try(Motorsport.enter(sid), "Вы в списке участников"), 20)
	b.disabled = why != ""
	_right.add_child(b)

# ------------------------------------------------------------------ training
func _page_free() -> void:
	_head(_mid, "Что едем")
	var kinds: Array = []
	for k: String in ["race", "elim", "trial", "practice", "drag"]:
		kinds.append([k, Motorsport.KINDS[k][0]])
	_choice(_mid, kinds, free["kind"], func(v: Variant) -> void:
		free["kind"] = v
		if v == "drag":
			free["track"] = "strip"
		elif free["track"] == "strip":
			free["track"] = "gp", 3)
	_head(_mid, "Класс")
	var cl: Array = []
	for c: String in Motorsport.CLASS_ORDER:
		cl.append([c, Motorsport.class_name_of(c)])
	_choice(_mid, cl, free["cls"], func(v: Variant) -> void: free["cls"] = v, 5)
	if free["kind"] == "drag":
		_head(_mid, "Дистанция")
		_choice(_mid, [[402.3, "402 м"], [1000.0, "1000 м"]], free["dist"], func(v: Variant) -> void: free["dist"] = v, 2)
	else:
		_head(_mid, "Трасса")
		var tr: Array = []
		for t: String in Motorsport.TRACK_ORDER:
			tr.append([t, "%s, %s км" % [Lang.t(String(Motorsport.TRACKS[t][0])), ("%.1f" % (Motorsport.track(t).length / 1000.0)).replace(".", ",")]])
		_choice(_mid, tr, free["track"], func(v: Variant) -> void: free["track"] = v, 2)
	if free["kind"] == "race":
		_head(_mid, "Кругов")
		_choice(_mid, [[1, "1"], [2, "2"], [3, "3"], [5, "5"], [8, "8"], [12, "12"], [20, "20"]], int(free["laps"]), func(v: Variant) -> void: free["laps"] = v, 7)
	if free["kind"] in ["race", "elim"]:
		_head(_mid, "Соперников")
		_choice(_mid, [[1, "1"], [3, "3"], [5, "5"], [7, "7"], [9, "9"], [11, "11"]], int(free["rivals"]), func(v: Variant) -> void: free["rivals"] = v, 6)
	_head(_mid, "Погода")
	_choice(_mid, WETS, free["weather"], func(v: Variant) -> void: free["weather"] = v, 4)
	_info(_mid, "Тренировка бесплатна и без призов; рекорды кругов засчитываются.")
	_race_sheet(free_cfg())

func free_cfg() -> Dictionary:
	var c := free.duplicate()
	c.merge({"id": "", "fee": 0, "prize": 0, "seed": Game.day * 7 + 3}, true)
	if String(c["kind"]) == "trial":
		c["laps"] = 3
	if String(c["kind"]) == "drag":
		c["track"] = "strip"
	if not String(c["track"]) in ["gp", "short"]:
		c["rivals"] = mini(int(c["rivals"]), 7)
	return c

# ------------------------------------------------------------------ the test ground
func _page_test() -> void:
	_head(_mid, "Книга испытаний")
	var book: Array = Motorsport.st()["tests"]
	if book.is_empty():
		_info(_mid, "Здесь появятся результаты. Выберите справа машину и программы и отправьте её на полигон: сами или с испытателем.")
	else:
		shown = shown.filter(func(i: int) -> bool: return i < book.size())
		var use: Array = shown if not shown.is_empty() else range(mini(book.size(), 3))
		var rows: Array = [[""]]
		for i in use:
			(rows[0] as Array).append("%s\n%s%s" % [book[i]["car"], book[i]["su"], "" if String(book[i].get("w", "clear")) == "clear" else " • " + Lang.t(_test_weather(String(book[i]["w"])))])
		for k: String in TestGround.FIG_ORDER:
			var vals: Array = []
			var best := INF
			for i in use:
				var v: Variant = (book[i]["v"] as Dictionary).get(k)
				vals.append(v)
				if v != null:
					best = minf(best, float(v) if bool(TestGround.FIGS[k][3]) else -float(v))
			if best == INF:
				continue
			var row: Array = [TestGround.FIGS[k][0]]
			for v in vals:
				if v == null:
					row.append("—")
				else:
					var x := float(v) if bool(TestGround.FIGS[k][3]) else -float(v)
					row.append(TestGround.show_fig(k, float(v)) + ("  ★" if use.size() > 1 and x == best else ""))
			rows.append(row)
		var ws: Array = [170]
		for i in use:
			ws.append(minf(150.0, 430.0 / use.size() - 12.0))
		_table(_mid, rows, ws)
		_mid.add_child(_gap(8))
		_info(_mid, "Сравнить (до четырёх):", DIM, 15)
		for i in mini(book.size(), 16):
			var k2 := i
			_pick(_mid, "%s • %s%s" % [book[i]["car"], book[i]["su"], "" if String(book[i].get("w", "clear")) == "clear" else " • " + Lang.t(_test_weather(String(book[i]["w"])))], shown.has(i), func() -> void:
				if shown.has(k2):
					shown.erase(k2)
				elif shown.size() < 4:
					shown.append(k2)
				refresh(), 15)
		_mid.add_child(UIStyle.button("Очистить книгу", func() -> void:
			book.clear()
			shown.clear()
			refresh(), 15))
	# what to do
	_head(_right, "Программы")
	for id: String in TestGround.ORDER:
		var pid := id
		var b := _pick(_right, "%s\n%s" % [Lang.t(String(TestGround.PROGS[id][0])), Lang.t(String(TestGround.PROGS[id][1]))], progs.has(id), func() -> void:
			if progs.has(pid):
				progs.erase(pid)
			else:
				progs[pid] = true
			refresh(), 15)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_head(_right, "Кто за рулём")
	_choice(_right, [[true, "Испытатель ($%d)" % TestGround.DRIVER_FEE], [false, "Я сам"]], by_driver, func(v: Variant) -> void: by_driver = v, 2)
	_head(_right, "Покрытие")
	_choice(_right, TestGround.WEATHER, weather, func(v: Variant) -> void: weather = v, 3)
	_head(_right, "Машина")
	var l := rw.cars_for("x").filter(func(q: Dictionary) -> bool: return str(q["key"]) != "hire")
	if l.is_empty():
		_info(_right, "Нужна своя машина или та, в которой вы приехали.", Color(1, 0.6, 0.5))
		return
	if not l.any(func(q: Dictionary) -> bool: return str(q["key"]) == str(key)):
		key = l[0]["key"]
	var up := {}
	for q in l.slice(0, 12):
		var kk: Variant = q["key"]
		if str(kk) == str(key):
			up = q["up"]
		_pick(_right, "%s  [%d]" % [("Сейчас: " if str(kk) == "now" else "") + String(q["name"]), int(q["ix"])], str(kk) == str(key), func() -> void:
			key = kk
			sets.clear()
			refresh())
	var own: Dictionary = up.get("setups", {})
	if RaceSetup.can_tune(VehicleCatalog.spec(String(_car_row("x").get("model", "bee")))):
		_head(_right, "Сравнить настройки")
		_info(_right, "Ничего не выбрано — машина едет как есть. Ставятся только шины, которые у машины есть.", DIM, 14)
		for n in RaceSetup.NAMES:
			var nid := String(n[0])
			if nid != "street":
				_pick(_right, String(n[1]), sets.has(nid), func() -> void: _toggle(nid), 15)
		for n2: String in own:
			var nn := n2
			_pick(_right, n2, sets.has(n2), func() -> void: _toggle(nn), 15)
	var cnt := progs.size() * maxi(sets.size(), 1)
	var go := UIStyle.button("НАЧАТЬ: %d заездов%s" % [cnt, " — $%d" % (cnt * TestGround.DRIVER_FEE) if by_driver else ""], begin_test, 20)
	go.disabled = cnt == 0
	_right.add_child(go)

func _toggle(n: String) -> void:
	if sets.has(n):
		sets.erase(n)
	elif sets.size() < 4:
		sets[n] = true
	refresh()

func _test_weather(w: String) -> String:
	for q in TestGround.WEATHER:
		if String(q[0]) == w:
			return String(q[1])
	return w

## the chosen set-ups as [{name, setup}], on tyres the car owns
func chosen_sets() -> Array:
	var c := _car_row("x")
	var up: Dictionary = c.get("up", {})
	var spec := VehicleCatalog.spec(String(c["model"]))
	var out: Array = []
	for n: String in sets:
		var s: Dictionary
		if (up.get("setups", {}) as Dictionary).has(n):
			s = RaceSetup.fix((up["setups"][n] as Dictionary).duplicate())
		else:
			s = RaceSetup.preset(n, spec.get("design", {}))
		if SetupPanel.tyre_price(up, String(s["tyre"])) > 0:
			var ty := String(RaceSetup.of(spec, up)["tyre"])
			s["tyre"] = ty
			s["press"] = float(Tyres.DATA[ty]["press"])
			s["width"] = float(Tyres.DATA[ty]["width"])
		out.append({"name": n, "setup": s})
	return out

func begin_test() -> void:
	var e := rw.can_go()
	if e != "":
		say(e, false)
		return
	var list: Array = TestGround.ORDER.filter(func(p: String) -> bool: return progs.has(p))
	var s := chosen_sets()
	var k: Variant = key
	var d := by_driver
	var w := weather
	close()
	rw.test.go(list, d, k, w, s)

# ------------------------------------------------------------------ the team
func _page_team() -> void:
	if not Motorsport.has_team():
		_head(_mid, "Своя гоночная команда")
		_info(_mid, "Название и цвет появятся на боксах автодрома. Можно нанимать пилотов и механиков, взять инженера, подписать спонсоров, держать в боксах четыре машины, ездить чемпионаты вдвоём с напарником и отправлять команду на гонки без вас.")
		_name = LineEdit.new()
		_name.placeholder_text = "Название команды"
		_name.max_length = 22
		_mid.add_child(_name)
		_head(_mid, "Цвет")
		_colors(func(c: String) -> void: keep["tcol"] = c, String(keep.get("tcol", "ffb020")))
		_mid.add_child(UIStyle.button("Основать команду — $%s" % Life.fmt(Motorsport.TEAM_FEE), func() -> void:
			var n := _name.text
			_try(Motorsport.found_team(n, String(keep.get("tcol", "ffb020"))), "Команда «%s» зарегистрирована!" % n), 20))
		return
	var t := Motorsport.team()
	_head(_mid, "Команда «%s»" % t["name"])
	_info(_mid, "Расходы в день: $%s" % Life.fmt(Motorsport.wages()))
	var h := HBoxContainer.new()
	_mid.add_child(h)
	_name = LineEdit.new()
	_name.text = String(t["name"])
	_name.max_length = 22
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_name)
	h.add_child(UIStyle.button("Переименовать", func() -> void: _try(Motorsport.found_team(_name.text, String(t["color"])), "Готово"), 15))
	_colors(func(c: String) -> void: t["color"] = c, String(t["color"]))
	_head(_mid, "Пилоты")
	for d in Motorsport.drivers():
		var nm := String(d["name"])
		var hb := HBoxContainer.new()
		_mid.add_child(hb)
		_info(hb, "%s • мастерство %d • $%s в день" % [nm, int(float(d["skill"]) * 100.0), Life.fmt(int(d["wage"]))], Color.WHITE)
		hb.add_child(UIStyle.button("Расторгнуть", func() -> void:
			Motorsport.fire(nm)
			refresh(), 15))
	if Motorsport.drivers().size() < 2:
		for k in Motorsport.AGENTS.size():
			var a: Array = Motorsport.AGENTS[k]
			if Motorsport.drivers().any(func(d: Dictionary) -> bool: return String(d["name"]) == String(a[0])):
				continue
			var kk := k
			_pick(_mid, "Нанять: %s • мастерство %d • $%s сразу, $%s в день" % [a[0], int(float(a[1]) * 100.0), Life.fmt(int(a[3])), Life.fmt(int(a[2]))], false, func() -> void: _try(Motorsport.hire(kk), "Контракт подписан"), 15)
	_info(_mid, "Первый пилот едет чемпионаты вместе с вами на машине из боксов.", DIM, 14)
	_head(_mid, "Мастерская")
	for r in [["mech", "Механики", "чинят машину после гонки: на 40, 70, 100 %"], ["eng", "Инженер", "подбирает настройки под трассу и погоду"]]:
		var role := String(r[0])
		var pr := Motorsport.staff_price(role)
		_pick(_mid, "%s: уровень %d из 3 — %s%s" % [Lang.t(String(r[1])), int(t[role]), Lang.t(String(r[2])), " • +$%s" % Life.fmt(pr) if pr > 0 else ""], false, func() -> void: _try(Motorsport.staff_up(role), "Команда стала сильнее"), 15).disabled = pr == 0
	# right: boxes, sponsors, away
	_head(_right, "Боксы (%d из 4)" % Motorsport.team_cars().size())
	for rec in Game.owned_vehicles:
		if not Motorsport.can_race(String(rec["model"])):
			continue
		var id := int(rec["id"])
		var on := id in Motorsport.team_cars()
		_pick(_right, "%s  [%d]" % [CarMarket.title(rec), Motorsport.index(String(rec["model"]), rec.get("upgrades", {}))], on, func() -> void: _try(Motorsport.set_car(id, not on), "Боксы обновлены"), 15)
	_head(_right, "Спонсоры")
	for sid: String in Motorsport.SPONSOR_ORDER:
		var q: Array = Motorsport.SPONSORS[sid]
		var st := Motorsport.sponsor_state(sid)
		var ssid := sid
		var b := _pick(_right, "%s\n$%s за старт, +$%s за подиум%s" % [q[0], Life.fmt(int(q[2])), Life.fmt(int(q[3])), " • контракт" if st == "on" else (" • нужно подиумов: %d" % int(q[1]) if st == "locked" else "")], st == "on", func() -> void: _try(Motorsport.sign_sponsor(ssid), "Контракт на 10 гонок подписан"), 15)
		b.disabled = st != "open"
	if not (t["away"] as Array).is_empty():
		_head(_right, "На выезде")
		for a in t["away"]:
			_info(_right, "%s: %s" % [a["drv"], Motorsport.title(a["cfg"])])

func _colors(cb: Callable, now: String) -> void:
	var g := HBoxContainer.new()
	_mid.add_child(g)
	for c in ["ffb020", "e02020", "1d4ed8", "0f8a5f", "7c3aed", "0891b2", "ea580c", "be185d", "f5f5f4", "15171c"]:
		var cc: String = c
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(cc)
		sb.set_corner_radius_all(4)
		if cc == now:
			sb.set_border_width_all(3)
			sb.border_color = Color.WHITE
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, sb)
		b.pressed.connect(func() -> void:
			var typed := _name.text if is_instance_valid(_name) else ""
			cb.call(cc)
			refresh()
			if is_instance_valid(_name) and typed != "":
				_name.text = typed)
		g.add_child(b)

# ------------------------------------------------------------------ records
func _page_records() -> void:
	_head(_mid, "Рекорды кругов")
	var rows: Array = [["Трасса"]]
	for c: String in Motorsport.CLASS_ORDER:
		(rows[0] as Array).append(Motorsport.class_name_of(c))
	for t: String in Motorsport.TRACK_ORDER:
		var row: Array = [Motorsport.TRACKS[t][0]]
		for c: String in Motorsport.CLASS_ORDER:
			row.append(Motorsport.time_text(Motorsport.best(t, c)))
		rows.append(row)
	_table(_mid, rows, [210, 84, 84, 84, 84, 84])
	_mid.add_child(_gap(8))
	_head(_mid, "Последние гонки")
	for l in (Motorsport.st()["log"] as Array).slice(0, 14):
		_info(_mid, "%s%s" % [l["t"], "   +$%s" % Life.fmt(int(l["m"])) if int(l["m"]) > 0 else ""], Color(0.85, 0.87, 0.92), 15)
	_head(_right, "Кубки")
	for id: String in Motorsport.SERIES_ORDER:
		var p := int((Motorsport.st()["cups"] as Dictionary).get(id, 0))
		_info(_right, "%s %s" % [["—", "🥇", "🥈", "🥉"][p], Lang.t(String(Motorsport.SERIES[id][0]))], Color(1, 0.88, 0.4) if p > 0 else DIM)
	_head(_right, "Медали")
	var md: Dictionary = Motorsport.st()["medals"]
	if md.is_empty():
		_info(_right, "Медали дают в гонках на время.")
	for k: String in md:
		var a := k.split(":")
		_info(_right, "%s %s • %s" % [["", "🥉", "🥈", "🥇"][int(md[k])], Lang.t(String(Motorsport.TRACKS[a[0]][0])), Lang.t(Motorsport.class_name_of(a[1]))])

# ------------------------------------------------------------------ after the finish
func _result() -> void:
	var c: Dictionary = res["cfg"]
	_head(_mid, Motorsport.title(c))
	var kind := String(c["kind"])
	if kind == "trial":
		var md := int(res["medal"])
		_info(_mid, ["Без медали", "Бронза", "Серебро", "ЗОЛОТО"][md] + " • " + Motorsport.time_text(float(res["best"])), [DIM, Color(0.85, 0.55, 0.3), Color(0.85, 0.87, 0.92), Color(1, 0.85, 0.3)][md], 30)
	elif kind == "drag":
		_info(_mid, "%d-е место" % int(res["place"]) if int(res["place"]) > 1 else "ПОБЕДА В ТУРНИРЕ", Color(1, 0.88, 0.4), 30)
		var rows: Array = [["Соперник", "Вы", "Он", "Реакция", "Скорость"]]
		for r in res["rounds"]:
			rows.append([r["rival"], "фальстарт" if bool(r["foul"]) else "%.2f" % float(r["me"]), "%.2f" % float(r["he"]) if float(r["he"]) > 0.0 else "—", "%.2f" % maxf(float(r["react"]), 0.0), "%d" % int(r["speed"])])
		_table(_mid, rows, [190, 80, 80, 80, 80])
	else:
		_info(_mid, "%d-е место из %d" % [int(res["place"]), int(res["total"])] if int(res["place"]) > 1 else "ПОБЕДА!", Color(1, 0.88, 0.4), 30)
		var rows2: Array = [["", "Пилот", "Машина", "Лучший круг", "Время"]]
		var me := -1
		var k := 0
		for q in res["cars"]:
			k += 1
			if String(q["name"]) == "":
				me = k
			var d := float(q["done"])
			rows2.append([str(k), "Вы" if String(q["name"]) == "" else String(q["show"]), VehicleCatalog.spec(String(q["model"]))["name"] if String(q["model"]) != "" else "", Motorsport.time_text(float(q["best"])),
				"выбыл" if bool(q["out"]) else ("—" if d <= 0.0 else ("+1 круг" if d > 1000.0 else Motorsport.time_text(d)))])
		_table(_mid, rows2, [26, 160, 220, 100, 100], me)
	_head(_right, "Деньги")
	if (res["pay"] as Array).is_empty():
		_info(_right, "В этот раз без призовых.")
	for p in res["pay"]:
		_info(_right, "%s: +$%s" % [Lang.t(String(p[0])), Life.fmt(int(p[1]))], UIStyle.MONEY, 18)
	var ss: Dictionary = res.get("season", {})
	if not ss.is_empty():
		_head(_right, "%s: итог" % Lang.t(String(ss["name"])))
		_info(_right, "%d-е место в чемпионате" % int(ss["place"]) + (", +$%s" % Life.fmt(int(ss["pay"])) if int(ss["pay"]) > 0 else ""), Color(1, 0.88, 0.4), 20)
		if int(ss["team_pay"]) > 0:
			_info(_right, "Лучшая команда сезона: +$%s" % Life.fmt(int(ss["team_pay"])), UIStyle.MONEY)
	elif bool(c.get("champ", false)) and Motorsport.in_season():
		_head(_right, "Таблица чемпионата")
		var rows3: Array = [["", "Пилот", "Очки"]]
		var tab_ := Motorsport.table()
		var me2 := -1
		for i in mini(tab_.size(), 10):
			rows3.append([str(i + 1), tab_[i]["name"], str(tab_[i]["p"])])
			if bool(tab_[i]["me"]):
				me2 = i + 1
		_table(_right, rows3, [26, 200, 60], me2)
	_side.add_child(UIStyle.button("Дальше", close, 20))
	if String(c.get("id", "")) == "" and not bool(c.get("champ", false)):
		_side.add_child(UIStyle.button("Ещё раз", func() -> void:
			close()
			rw.go(c, keep.get("key", "now"), bool(keep.get("quali", false))), 18))
	_side.add_child(UIStyle.button("Автоспорт", func() -> void:
		tab = "champ" if bool(c.get("champ", false)) else "races"
		for x in keep:
			if x in ["key", "quali", "free", "progs", "weather", "by_driver"]:
				set(x, keep[x])
		refresh(), 18))
