class_name Prices
extends RefCounted
## What things cost depends on where they are bought: the centre and the rich hills are dearer, the Rust Quarter
## and the desert town cheaper, every shop has its own level and it moves a little from day to day. The skill
## «Торговля» and a good name lower the prices.

const DISTRICT := {
	WorldGen.D.DOWNTOWN: 1.35, WorldGen.D.BUSINESS: 1.3, WorldGen.D.HILLS: 1.4, WorldGen.D.MIDTOWN: 1.1, WorldGen.D.SOUTHSIDE: 0.95,
	WorldGen.D.RUSTSIDE: 0.8, WorldGen.D.PORT: 0.85, WorldGen.D.SUBURBS: 1.0, WorldGen.D.TOWN: 0.85, WorldGen.D.ISLE_TOWN: 1.25,
	WorldGen.D.AURORA_CITY: 1.15, WorldGen.D.AURORA_CBD: 1.35, WorldGen.D.SAPPHIRE_TOWN: 1.5, WorldGen.D.PALMA_TOWN: 0.75, WorldGen.D.FUEGO_TOWN: 0.8,
}

static func factor(poi: Dictionary, day := -1) -> float:
	var f := 1.0
	var p: Vector3 = poi.get("pos", Vector3.ZERO)
	if poi.has("pos"):
		f = float(DISTRICT.get(WorldGen.district_at(p.x, p.z), 1.0))
	var id := String(poi.get("id", ""))
	if id != "":
		var h := hash(id)
		f *= 0.94 + 0.12 * float(absi(h) % 1000) / 1000.0
		var d := Game.day if day < 0 else day
		f *= 1.0 + 0.06 * sin(float(d) * 1.7 + float(absi(h) % 628) / 100.0)
	return f

static func discount() -> float:
	return 1.0 - 0.02 * Progress.skill_level("trade") - (0.03 if Progress.reputation() >= 60 else 0.0)

## price of one thing here and today (never less than a dollar)
static func at(base: int, poi: Dictionary) -> int:
	return maxi(1, roundi(base * factor(poi) * discount())) if base > 0 else 0

static func level_text(poi: Dictionary) -> String:
	var f := factor(poi)
	return "дорого" if f > 1.25 else ("выше среднего" if f > 1.08 else ("средние цены" if f > 0.92 else "дёшево"))
