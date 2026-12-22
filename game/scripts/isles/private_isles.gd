class_name PrivateIsles
extends RefCounted
## The four small islands that can be bought: the level ground in their middle, the roads on it and the building sites.
## A site is a plot like those in the city (WorldGen.plots, Land), only that the whole island is bought at once.
## Saved in Game.life["isles"]["own"]: {island: {"paid", "day", "name"}}; what stands on a site is kept by Land.

## width along the road, depth
const SIZE := {"big": Vector2(100, 96), "mid": Vector2(60, 56), "pad": Vector2(30, 30), "run": Vector2(720, 44), "pier": Vector2(60, 20)}
const SIZE_NAMES := {"big": "большой", "mid": "средний", "pad": "вертолётная площадка", "run": "взлётная полоса", "pier": "причал"}
const FACE_S := Vector2(0, 1)
const FACE_N := Vector2(0, -1)
## level: the flat ground, from the middle of the island; roads: polylines there; sites: [size, place, side with the road]
const DATA := {
	"turtle": {"level": Rect2(-262, -168, 524, 300), "roads": [[Vector2(-240, -14), Vector2(236, -14)], [Vector2(0, -14), Vector2(0, 300)]], "sites": [
		["big", Vector2(-126, -82), FACE_S], ["big", Vector2(0, -82), FACE_S], ["mid", Vector2(100, -62), FACE_S], ["mid", Vector2(176, -62), FACE_S],
		["mid", Vector2(-146, 34), FACE_N], ["mid", Vector2(-62, 34), FACE_N], ["mid", Vector2(66, 34), FACE_N], ["pad", Vector2(136, 24), FACE_N], ["pier", Vector2.ZERO, FACE_S]]},
	"heron": {"level": Rect2(-480, -180, 960, 470), "roads": [[Vector2(-440, -14), Vector2(420, -14)], [Vector2(0, -14), Vector2(0, 196)], [Vector2(-70, 196), Vector2(440, 196), Vector2(440, 330), Vector2(0, 330), Vector2(0, 520)]], "sites": [
		["big", Vector2(-380, -82), FACE_S], ["big", Vector2(-254, -82), FACE_S], ["big", Vector2(-128, -82), FACE_S], ["big", Vector2(0, -82), FACE_S],
		["mid", Vector2(100, -62), FACE_S], ["mid", Vector2(176, -62), FACE_S], ["mid", Vector2(252, -62), FACE_S],
		["mid", Vector2(-230, 34), FACE_N], ["mid", Vector2(-146, 34), FACE_N], ["mid", Vector2(-62, 34), FACE_N], ["mid", Vector2(66, 34), FACE_N],
		["pad", Vector2(140, 24), FACE_N], ["pad", Vector2(190, 24), FACE_N], ["run", Vector2(-30, 252), FACE_N], ["pier", Vector2.ZERO, FACE_S]]},
	"pearl": {"level": Rect2(-270, -172, 540, 320), "roads": [[Vector2(-250, -14), Vector2(246, -14)], [Vector2(0, -14), Vector2(0, 340)]], "sites": [
		["big", Vector2(-126, -82), FACE_S], ["big", Vector2(0, -82), FACE_S], ["mid", Vector2(100, -62), FACE_S], ["mid", Vector2(176, -62), FACE_S],
		["mid", Vector2(-222, 34), FACE_N], ["mid", Vector2(-142, 34), FACE_N], ["mid", Vector2(-62, 34), FACE_N], ["mid", Vector2(66, 34), FACE_N], ["pad", Vector2(136, 24), FACE_N],
		["pier", Vector2.ZERO, FACE_S]]},
	"magellan": {"level": Rect2(-450, -180, 880, 470), "roads": [[Vector2(-400, -14), Vector2(380, -14)], [Vector2(0, -14), Vector2(0, 196)], [Vector2(-70, 196), Vector2(400, 196), Vector2(400, 330), Vector2(0, 330), Vector2(0, 540)]], "sites": [
		["big", Vector2(-254, -82), FACE_S], ["big", Vector2(-128, -82), FACE_S], ["big", Vector2(0, -82), FACE_S],
		["mid", Vector2(100, -62), FACE_S], ["mid", Vector2(176, -62), FACE_S], ["mid", Vector2(252, -62), FACE_S],
		["mid", Vector2(-230, 34), FACE_N], ["mid", Vector2(-146, 34), FACE_N], ["mid", Vector2(-62, 34), FACE_N], ["mid", Vector2(66, 34), FACE_N],
		["pad", Vector2(140, 24), FACE_N], ["run", Vector2(-30, 252), FACE_N], ["pier", Vector2.ZERO, FACE_S]]},
}
const ORDER := ["turtle", "pearl", "magellan", "heron"]
const ROAD_W := 7.0
const Y := WorldGen.CITY_Y + 0.6

static func is_site(id: String) -> bool:
	return id.contains(".")

static func isle_of(id: String) -> String:
	return id.get_slice(".", 0)

static func sites(isle: String) -> Array:
	return range((DATA[isle]["sites"] as Array).size()).map(func(k: int) -> String: return "%s.%d" % [isle, k])

static func row(id: String) -> Array:
	var d: Dictionary = DATA.get(isle_of(id), {})
	var k := int(id.get_slice(".", 1))
	return d["sites"][k] if not d.is_empty() and k < (d["sites"] as Array).size() else []

static func site_name(id: String) -> String:
	var r := row(id)
	return "%s, участок %d (%s)" % [isle_name(isle_of(id)), int(id.get_slice(".", 1)) + 1, SIZE_NAMES[r[0]]] if not r.is_empty() else id

## the name the player has given the island, else the one on the map
static func isle_name(isle: String) -> String:
	var n := String((st().get(isle, {}) as Dictionary).get("name", ""))
	return n if n != "" else String(Isles.by_id(isle)["name"])

static func st() -> Dictionary:
	return Game.life["isles"]["own"]

static func owned(isle: String) -> bool:
	return st().has(isle)

static func price(isle: String) -> int:
	return int(Isles.by_id(isle)["price"])

static func buy(isle: String) -> String:
	if owned(isle):
		return "Этот остров уже ваш."
	if not Game.spend(price(isle), "Покупка: " + isle_name(isle)):
		return "Не хватает денег: нужно $%s." % Life.fmt(price(isle))
	hand_over(isle, price(isle))
	return ""

static func hand_over(isle: String, paid: int) -> void:
	st()[isle] = {"paid": paid, "day": Game.day, "name": ""}
	for id: String in sites(isle):
		Land.st()[id] = {"kind": "", "land_paid": 0, "since": Game.day}
		Land.changed(id)
	Progress.add_xp(600, "biz")
	Progress.count("land")
	PhoneData.message("biz", "Поздравляем: %s теперь ваш! Стройте отель, рестораны, причал, аэродром: приложение «Империя»." % isle_name(isle))

static func value(isle: String) -> int:
	var v := int(st().get(isle, {}).get("paid", 0))
	for id: String in sites(isle):
		v += Land.value(id) if Land.owned(id) else 0
	return v

static func sell(isle: String) -> String:
	for id: String in sites(isle):
		var e := Land.can_leave(id)
		if e != "":
			return e
	var v := int(value(isle) * 0.9)
	for id2: String in sites(isle):
		Land.st().erase(id2)
		Land.changed(id2)
	st().erase(isle)
	Bank.credit(v, "Продажа: " + String(Isles.by_id(isle)["name"]))
	return ""

# ------------------------------------------------------------------ the ground
static func level_rect(isle: String) -> Rect2:
	if not DATA.has(isle):
		return Rect2()
	var c: Vector2 = Isles.by_id(isle)["c"]
	var r: Rect2 = DATA[isle]["level"]
	return Rect2(r.position + c, r.size)

## metres from the middle of the nearest road of the island (outside its level ground too: the way to the pier)
static func road_dist(isle: String, x: float, z: float) -> float:
	var c: Vector2 = Isles.by_id(isle)["c"]
	var q := Vector2(x, z) - c
	var best := 1e9
	for pl: Array in DATA[isle]["roads"]:
		for k in pl.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(q, pl[k], pl[k + 1]).distance_to(q))
	return best

## the sites join the plots of the city
static func define(gen: WorldGen) -> void:
	for isle: String in ORDER:
		var c: Vector2 = Isles.by_id(isle)["c"]
		for id: String in sites(isle):
			var r := row(id)
			var sz: Vector2 = SIZE[r[0]]
			var f: Vector2 = r[2]
			var p: Vector2 = c + (r[1] as Vector2)
			var y := Y
			# (as far as the edge of the road)
			var apron := clampf(road_dist(isle, p.x, p.y) - sz.y * 0.5 - ROAD_W * 0.5 + 0.15, 4.0, 60.0)
			if String(r[0]) == "pier":
				var q := IsleBuild.pier(gen, isle)
				p = q["p"]
				f = q["d"]
				y = 0.0
				apron = 2.0
			var rect := Rect2(p - sz * 0.5, sz)
			gen.plots[id] = {"id": id, "pos": Vector3(p.x, y, p.y), "w": sz.x, "d": sz.y, "yaw": atan2(f.x, f.y), "face": f, "apron": apron, "rect": rect, "city": false,
				"isle": isle, "size": String(r[0])}

static func gate(id: String) -> Vector3:
	var p := Land.place(id)
	return Land.frame(id) * Vector3(0, 0, float(p["d"]) * 0.5 + 1.0)
