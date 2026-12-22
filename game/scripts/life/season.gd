class_name Season
extends RefCounted
## The time of the year: by itself (four game days a season, starting with summer) or fixed in the phone's
## settings. Decides which weather comes, how long the days are, whether snow lies and what colour the leaves are,
## and how much grip the tyres have.

const ORDER := ["summer", "autumn", "winter", "spring"]
const NAMES := {"summer": "Лето", "autumn": "Осень", "winter": "Зима", "spring": "Весна"}
const DAYS := 4
## chances of the weathers, in the order of WEATHERS below
const WEATHERS := ["clear", "cloudy", "rain", "heavy_rain", "storm", "fog", "snow", "blizzard"]
const CHANCE := {
	"summer": [0.52, 0.2, 0.1, 0.06, 0.08, 0.04, 0.0, 0.0],
	"autumn": [0.24, 0.28, 0.2, 0.1, 0.05, 0.13, 0.0, 0.0],
	"winter": [0.26, 0.24, 0.04, 0.0, 0.0, 0.08, 0.28, 0.1],
	"spring": [0.42, 0.26, 0.17, 0.05, 0.04, 0.06, 0.0, 0.0],
}
const TYRES := {"road": "дорожные", "sport": "спортивные", "winter": "зимние", "allsport": "универсальные спортивные", "semi": "полуслики", "slick": "гоночные слики",
	"inter": "для мокрой трассы", "rain": "дождевые гоночные", "wsport": "зимние спортивные", "snow": "снежные с шипами", "offroad": "внедорожные"}

static func st() -> Dictionary:
	return Game.life["season"]

static func now() -> String:
	return of_day(Game.day)

static func of_day(d: int) -> String:
	var m := String(st()["mode"])
	if m in ORDER:
		return m
	return ORDER[posmod(int((d - 1) / float(DAYS)), 4)]

static func name_now() -> String:
	return String(NAMES[now()])

## 0..1: how far this season has gone
static func progress() -> float:
	if String(st()["mode"]) in ORDER:
		return 0.5
	return (fposmod(float(Game.day - 1), DAYS) + Game.time_hours / 24.0) / DAYS

static func set_mode(m: String) -> void:
	st()["mode"] = m

## how much colder months take from the sun's height and the length of the day
static func sun_factor() -> float:
	return {"summer": 1.0, "autumn": 0.82, "winter": 0.66, "spring": 0.9}[now()]

static func roll(r: float) -> String:
	var c: Array = CHANCE[now()]
	for i in c.size():
		r -= float(c[i])
		if r <= 0.0:
			return WEATHERS[i]
	return "clear"

## tyre grip on the road: rain, standing water and snow take it away; the right tyres give most of it back
static func grip(wetness: float, snow: float, tyre: String) -> float:
	return Tyres.grip(tyre, wetness, snow)

static func old_grip(wetness: float, snow: float, tyre: String) -> float:
	var g := 1.0
	g -= wetness * (0.3 if tyre == "sport" else 0.17)
	match tyre:
		"winter": g -= snow * 0.16
		"sport": g -= snow * 0.55
		_: g -= snow * 0.42
	if tyre == "sport":
		g += 0.12 * (1.0 - wetness) * (1.0 - snow)
	elif tyre == "winter":
		g -= 0.05 * (1.0 - snow)
	return maxf(g, 0.35)
