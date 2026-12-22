class_name Tyres
extends RefCounted
## Every kind of tyre a car can have. The figures are what the physics uses: how much of the car's grip is there on
## a dry, a wet and a snowy road, how fast the rubber wears, at what temperature it works and how pressure and width
## change it. "road" is 1.0 on a dry road; the three kinds older saves know behave as they always did (Season.grip).

## dry, wet, snow: grip; wear: share of the tread lost in 100 km of fast driving; t: best temperature, win: width of the window
const DATA := {
	"road": {"name": "Дорожные", "dry": 1.0, "wet": 0.83, "snow": 0.58, "wear": 0.02, "t": 45.0, "win": 200.0, "price": 500, "mark": "", "mix": "твёрдый состав", "width": 205, "press": 2.3},
	"sport": {"name": "Спортивные", "dry": 1.12, "wet": 0.70, "snow": 0.45, "wear": 0.05, "t": 60.0, "win": 90.0, "price": 1600, "mark": "", "mix": "средний состав", "width": 245, "press": 2.3},
	"allsport": {"name": "Универсальные спортивные", "dry": 1.07, "wet": 0.90, "snow": 0.66, "wear": 0.04, "t": 50.0, "win": 110.0, "price": 1900, "mark": "8fd0ff", "mix": "средний состав с кремнием", "width": 235, "press": 2.3},
	"semi": {"name": "Полуслики", "dry": 1.28, "wet": 0.68, "snow": 0.40, "wear": 0.14, "t": 78.0, "win": 45.0, "price": 3400, "mark": "ffd21f", "mix": "мягкий состав", "width": 275, "press": 2.0},
	"slick": {"name": "Гоночные слики", "dry": 1.46, "wet": 0.50, "snow": 0.35, "wear": 0.30, "t": 95.0, "win": 32.0, "price": 6200, "mark": "ff2a2a", "mix": "сверхмягкий состав, без рисунка", "width": 305, "press": 1.8},
	"inter": {"name": "Для мокрой трассы", "dry": 1.12, "wet": 1.02, "snow": 0.55, "wear": 0.20, "t": 62.0, "win": 45.0, "price": 4200, "mark": "39d353", "mix": "мягкий состав, канавки", "width": 275, "press": 1.9},
	"rain": {"name": "Дождевые гоночные", "dry": 0.98, "wet": 1.16, "snow": 0.62, "wear": 0.24, "t": 48.0, "win": 40.0, "price": 4600, "mark": "2f7bff", "mix": "мягкий состав, глубокие канавки", "width": 265, "press": 2.0},
	"winter": {"name": "Зимние", "dry": 0.95, "wet": 0.78, "snow": 0.84, "wear": 0.04, "t": 20.0, "win": 200.0, "price": 800, "mark": "", "mix": "морозостойкий состав", "width": 205, "press": 2.2},
	"wsport": {"name": "Зимние спортивные", "dry": 1.02, "wet": 0.88, "snow": 0.97, "wear": 0.07, "t": 25.0, "win": 90.0, "price": 2600, "mark": "d8f0ff", "mix": "мягкий морозостойкий состав", "width": 225, "press": 2.1},
	"snow": {"name": "Снежные с шипами", "dry": 0.84, "wet": 0.80, "snow": 1.18, "wear": 0.12, "t": 5.0, "win": 80.0, "price": 2900, "mark": "ffffff", "mix": "очень мягкий состав, шипы", "width": 205, "press": 1.9},
	"offroad": {"name": "Внедорожные", "dry": 0.93, "wet": 0.84, "snow": 0.76, "wear": 0.03, "t": 40.0, "win": 200.0, "price": 900, "mark": "", "mix": "твёрдый состав, крупный рисунок", "width": 265, "press": 1.9},
}
const ORDER := ["road", "sport", "allsport", "semi", "slick", "inter", "rain", "winter", "wsport", "snow", "offroad"]

static func has(id: String) -> bool:
	return DATA.has(id)

static func name_of(id: String) -> String:
	return String((DATA.get(id, DATA["road"]) as Dictionary)["name"])

## grip on this road; the condition is only looked at for cars that keep track of it ({} for the others)
## cond: temp (°C), wear 0…1, press (bar), width (mm)
static func grip(id: String, wetness: float, snow: float, cond := {}) -> float:
	var d: Dictionary = DATA.get(id, DATA["road"])
	var g := 1.0
	if id in ["road", "sport", "winter"]:
		g = Season.old_grip(wetness, snow, id)
	else:
		g = lerpf(lerpf(float(d["dry"]), float(d["wet"]), wetness), float(d["snow"]), snow)
	if cond.is_empty():
		return maxf(g, 0.33)
	var wear := clampf(float(cond.get("wear", 0.0)), 0.0, 1.0)
	g *= 1.0 - wear * wear * lerpf(0.18, 0.38, maxf(wetness, snow)) - (0.12 if wear > 0.9 else 0.0)
	if cond.has("temp"):
		g *= temp_factor(d, float(cond["temp"]))
	if cond.has("press"):
		var dp := float(cond["press"]) - (float(d["press"]) - 0.4 * snow)
		g *= 1.0 - clampf(dp * dp * 0.16, 0.0, 0.25)
	if cond.has("width"):
		var w := (float(cond["width"]) - 235.0) / 100.0
		g *= 1.0 + w * lerpf(lerpf(0.075, -0.03, wetness), -0.07, snow)      # wide tyres float on water and snow
	return maxf(g, 0.3)

static func temp_factor(d: Dictionary, temp: float) -> float:
	var off := maxf(absf(temp - float(d["t"])) - float(d["win"]) * 0.5, 0.0) / float(d["win"])
	return 1.0 - clampf(off * (0.2 if temp < float(d["t"]) else 0.3), 0.0, 0.26)

## how the rubber warms up and cools down in dt seconds
static func warm(temp: float, id: String, speed: float, slip: float, wetness: float, snow: float, dt: float) -> float:
	var air := 22.0 - 24.0 * snow
	var d: Dictionary = DATA.get(id, DATA["road"])
	var goal := air + minf(speed, 95.0) * 0.72 * (1.0 - 0.45 * wetness) * (1.0 - 0.6 * snow) + clampf(slip, 0.0, 1.5) * 55.0
	if float(d["win"]) < 60.0:
		goal += minf(speed, 60.0) * 0.45      # soft rubber works itself warm
	return move_toward(temp, goal, dt * (6.0 if goal > temp else 2.5) * (1.0 + absf(goal - temp) / 60.0))

static func condition_text(wear: float) -> String:
	return "новые" if wear < 0.1 else ("хорошие" if wear < 0.4 else ("изношенные" if wear < 0.8 else "лысые"))
