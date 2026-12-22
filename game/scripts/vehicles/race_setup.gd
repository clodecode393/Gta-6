class_name RaceSetup
extends RefCounted
## The set-up of an own car: everything that can be adjusted without building another car - tyres and their pressure,
## boost and revs, gears, suspension, brakes, aerodynamics, where the power goes, electronic helpers. A car carries
## one set-up in use and any number of saved ones (upgrades "setup" and "setups"). coeff() turns design + set-up into
## the numbers Vehicle multiplies its forces with; the same numbers give the figures shown in the constructor.

## [key, group, name, from, to, standard, left end, right end]
const KEYS := [
	["press", "Шины", "Давление", 1.4, 3.0, 2.2, "1,4 бар", "3,0 бар"],
	["width", "Шины", "Ширина", 175.0, 375.0, 225.0, "175 мм", "375 мм"],
	["boost", "Двигатель", "Наддув", 0.0, 1.0, 0.5, "мягче", "сильнее"],
	["torque", "Двигатель", "Крутящий момент", -1.0, 1.0, 0.0, "внизу", "вверху"],
	["revs", "Двигатель", "Предельные обороты", 0.0, 1.0, 0.5, "ниже", "выше"],
	["cool", "Двигатель", "Охлаждение", 0.0, 1.0, 0.4, "легче", "лучше"],
	["resp", "Двигатель", "Отклик педали газа", 0.0, 1.0, 0.6, "плавно", "мгновенно"],
	["final", "Коробка", "Главная передача", -1.0, 1.0, 0.0, "короткая: разгон", "длинная: скорость"],
	["spread", "Коробка", "Шаг передач", -1.0, 1.0, 0.0, "сближенный", "растянутый"],
	["stiff", "Подвеска", "Жёсткость пружин", 0.0, 1.0, 0.5, "мягко", "жёстко"],
	["damp", "Подвеска", "Амортизаторы", 0.0, 1.0, 0.5, "мягко", "жёстко"],
	["height", "Подвеска", "Клиренс", -1.0, 1.0, 0.0, "ниже", "выше"],
	["camber", "Подвеска", "Развал колёс", 0.0, 1.0, 0.3, "0°", "−4°"],
	["arbf", "Подвеска", "Передний стабилизатор", 0.0, 1.0, 0.5, "мягкий", "жёсткий"],
	["arbr", "Подвеска", "Задний стабилизатор", 0.0, 1.0, 0.5, "мягкий", "жёсткий"],
	["bpow", "Тормоза", "Усилие", 0.4, 1.3, 1.0, "слабее", "сильнее"],
	["bbal", "Тормоза", "Баланс вперёд", 0.4, 0.8, 0.6, "назад", "вперёд"],
	["wing", "Аэродинамика", "Угол антикрыла", 0.0, 1.0, 0.5, "меньше", "больше"],
	["split", "Аэродинамика", "Передний сплиттер", 0.0, 1.0, 0.5, "меньше", "больше"],
	["pfront", "Управление", "Мощность на передние колёса", 0.1, 0.9, 0.4, "назад", "вперёд"],
	["diff", "Управление", "Блокировка дифференциала", 0.0, 1.0, 0.4, "свободный", "блокировка"],
	["tc", "Управление", "Контроль тяги", 0.0, 10.0, 6.0, "выключен", "10"],
	["esc", "Управление", "Стабилизация", 0.0, 10.0, 6.0, "выключена", "10"],
	["steer", "Управление", "Острота руля", 0.0, 1.0, 0.5, "спокойно", "остро"],
]
const NAMES := [["dry", "Dry Racing", "сухая трасса"], ["wet", "Wet Racing", "дождь"], ["snow", "Snow Racing", "снег"], ["drag", "Drag Racing", "прямая"], ["extreme", "Extreme Racing", "предел"], ["street", "Street", "на каждый день"]]

## how a set-up is called in lists: ready ones by their name, the player's own as he called them
static func title_of(id: String) -> String:
	for n in NAMES:
		if String(n[0]) == id:
			return String(n[1])
	return id if id != "" else "Street"

static func standard(tyre := "road") -> Dictionary:
	var s := {"tyre": tyre, "abs": true, "name": "street"}
	for k in KEYS:
		s[k[0]] = float(k[5])
	s["press"] = float(Tyres.DATA[tyre]["press"])
	s["width"] = float(Tyres.DATA[tyre]["width"])
	return s

## ready-made set-ups for a kind of race
static func preset(id: String, d := {}) -> Dictionary:
	var tyre: String = {"dry": "slick", "wet": "rain", "snow": "snow", "drag": "slick", "extreme": "slick"}.get(id, String(d.get("tyres", "road")))
	var s := standard(tyre)
	var o := {}
	match id:
		"dry": o = {"width": 305, "boost": 0.7, "stiff": 0.7, "damp": 0.65, "height": -0.6, "camber": 0.55, "wing": 0.7, "split": 0.7, "tc": 3, "esc": 3, "resp": 0.8, "steer": 0.65, "bpow": 1.15}
		"wet": o = {"width": 255, "boost": 0.4, "stiff": 0.35, "damp": 0.4, "height": -0.1, "camber": 0.3, "wing": 0.9, "split": 0.8, "tc": 8, "esc": 8, "resp": 0.4, "steer": 0.4, "bbal": 0.55, "bpow": 0.9}
		"snow": o = {"width": 195, "boost": 0.3, "stiff": 0.2, "damp": 0.3, "height": 0.6, "camber": 0.1, "wing": 0.6, "tc": 9, "esc": 9, "resp": 0.3, "steer": 0.4, "bpow": 0.8, "pfront": 0.5, "diff": 0.7}
		"drag": o = {"width": 345, "boost": 1.0, "torque": -0.4, "revs": 0.8, "cool": 0.3, "final": -0.35, "spread": -0.4, "stiff": 0.4, "height": -0.4, "camber": 0.0, "wing": 0.1, "split": 0.1, "tc": 7, "esc": 7, "resp": 1.0, "diff": 1.0, "pfront": 0.35}
		"extreme": o = {"width": 345, "boost": 1.0, "revs": 1.0, "cool": 1.0, "final": 0.2, "stiff": 0.85, "damp": 0.8, "height": -0.9, "camber": 0.6, "wing": 1.0, "split": 1.0, "tc": 1, "esc": 1, "resp": 1.0, "steer": 0.8, "bpow": 1.3}
	for k in o.keys():
		s[k] = float(o[k])
	s["name"] = id
	return s

## fills what is missing and keeps every value in its range
static func fix(s: Dictionary, tyre := "road") -> Dictionary:
	if not Tyres.has(String(s.get("tyre", ""))):
		s["tyre"] = tyre
	for k in KEYS:
		s[k[0]] = clampf(float(s.get(k[0], k[5])), float(k[3]), float(k[4]))
	s["abs"] = bool(s.get("abs", true))
	s["name"] = String(s.get("name", "street"))
	return s

## cars of real makes get an engine sheet and a factory set-up as well, so that any car can be prepared for a race
static func eng_of(spec: Dictionary) -> Dictionary:
	if spec.has("eng"):
		return spec["eng"]
	var top := float(spec.get("top", 180.0))
	return {"turbo": 0.45 if top > 240.0 else 0.25, "gears": 7 if top > 280.0 else (6 if top > 190.0 else 5), "gap": 0.12 if top > 260.0 else 0.22, "rpm": 7000, "x": false}

static func factory(spec: Dictionary) -> Dictionary:
	return (spec["setup"] as Dictionary).duplicate() if spec.has("setup") else standard("road")

static func can_tune(spec: Dictionary) -> bool:
	return String(spec.get("kind", "")) == "car" and not String(spec.get("cls", "")) in ["truck", "bus"]

## the set-up a car drives with
static func of(spec: Dictionary, upgrades: Dictionary) -> Dictionary:
	var s: Dictionary = upgrades.get("setup", {}) if upgrades.get("setup") is Dictionary else {}
	if s.is_empty():
		s = factory(spec)
	if Tyres.has(String(upgrades.get("tyres", ""))):
		s["tyre"] = upgrades["tyres"]      # (the shop fits tyres without touching the rest)
	return fix(s, String(factory(spec)["tyre"]))

## puts a set-up on a car (its upgrades)
static func put(upgrades: Dictionary, s: Dictionary) -> void:
	upgrades["setup"] = fix(s.duplicate())
	if String(upgrades.get("tyres", "")) != String(s["tyre"]):
		upgrades["tyre_wear"] = 0.0
	upgrades["tyres"] = s["tyre"]

## design + set-up -> multipliers for the forces
static func coeff(spec: Dictionary, s: Dictionary) -> Dictionary:
	var e := eng_of(spec)
	var turbo := float(e["turbo"])
	var ev := bool(spec.get("ev", false))
	var df := float(spec.get("downforce", 0.0 if spec.has("eng") else clampf((float(spec.get("top", 180.0)) - 200.0) / 400.0, 0.0, 0.4)))
	var wing_f := 0.35 + 1.3 * float(s["wing"])
	var split_f := 0.5 + float(s["split"])
	var aero := df * (0.65 * wing_f + 0.35 * split_f) + 0.15 * (0.0 - float(s["height"]))
	var pull := 1.0 + turbo * (float(s["boost"]) - 0.5) * 0.44 + (0.0 if ev else 0.05 * (float(s["revs"]) - 0.5))
	pull *= 1.0 - 0.16 * float(s["final"])
	var top := 1.0 + turbo * (float(s["boost"]) - 0.5) * 0.12 + 0.13 * float(s["final"]) + (0.0 if ev else 0.06 * (float(s["revs"]) - 0.5))
	top -= 0.035 * df * (float(s["wing"]) - 0.5) + 0.02 * df * (float(s["split"]) - 0.5)
	top *= 1.0 - (float(s["width"]) - 235.0) / 100.0 * 0.012 - 0.012 * float(s["height"]) - 0.02 * maxf(float(s["cool"]) - 0.5, 0.0) + 0.01 * (float(s["press"]) - 2.2)
	return {"pull": pull, "top": top, "aero": maxf(aero, 0.0), "gears": 1 if ev else int(e["gears"]), "gap": 0.0 if ev else float(e["gap"]),
		"torque": 0.0 if ev else float(s["torque"]), "spread": float(s["spread"]), "resp": lerpf(2.2, 30.0, pow(float(s["resp"]), 1.6)),
		"heat": (0.6 + 0.9 * float(s["boost"]) * turbo + 0.35 * float(s["revs"])) * (0.35 if ev else 1.0) * lerpf(1.35, 0.55, float(s["cool"])),
		"stiff": lerpf(0.7, 2.1, float(s["stiff"])), "damp": lerpf(0.6, 1.9, float(s["damp"])), "drop": -0.05 * float(s["height"]),
		"corner": 1.0 + 0.07 * minf(float(s["camber"]), 0.7) - 0.02 * maxf(float(s["camber"]) - 0.7, 0.0) + 0.025 * (0.0 - float(s["height"])),
		"brake_c": 1.0 - 0.09 * float(s["camber"]),
		"front": 1.0 - 0.09 * (float(s["arbf"]) - 0.5) + 0.03 * (float(s["split"]) - 0.5), "rear": 1.0 - 0.09 * (float(s["arbr"]) - 0.5) + 0.03 * (float(s["wing"]) - 0.5),
		"bpow": float(s["bpow"]), "bbal": float(s["bbal"]), "abs": bool(s["abs"]), "pfront": float(s["pfront"]), "diff": float(s["diff"]),
		"tc": float(s["tc"]) / 10.0, "esc": float(s["esc"]) / 6.0, "steer": lerpf(0.8, 1.25, float(s["steer"])), "x": bool(e.get("x", false)),
		"tyre": String(s["tyre"]), "press": float(s["press"]), "width": float(s["width"])}

## how hard the engine pushes at this speed: 1.0 on average; every gear has its own rise and fall
static func gear_curve(c: Dictionary, v: float, top_ms: float) -> Array:
	var n := int(c["gears"])
	if n <= 1:
		return [1, clampf(v / top_ms, 0.0, 1.0), 1.0]
	# gears get longer upwards; "spread" stretches the first ones
	var x := clampf(v / top_ms, 0.0, 0.9999)
	var p := 1.25 - 0.25 * float(c["spread"])
	var g := clampi(int(pow(x, 1.0 / p) * n) + 1, 1, n)
	var lo := pow(float(g - 1) / n, p)
	var hi := pow(float(g) / n, p)
	var r := clampf((x - lo) / maxf(hi - lo, 0.001), 0.0, 1.0)
	var peak := 0.55 + 0.3 * float(c["torque"])
	var f := 1.06 - 0.3 * (r - peak) * (r - peak) * (1.0 + absf(float(c["torque"])))
	if float(c["torque"]) < 0.0 and g <= 2:
		f += 0.06 * -float(c["torque"])
	return [g, r, f]
