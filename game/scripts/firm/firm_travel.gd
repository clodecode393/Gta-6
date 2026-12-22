class_name FirmTravel
extends RefCounted
## Journeys from the player's own helipads, airstrips and ferries: to the mainland, to the public islands, to his other
## places. The way takes its time by the clock; one is there at once.

const SPEED := {"heli": 190.0, "plane": 320.0, "boat": 55.0}
const VERB := {"heli": "Вертолёт", "plane": "Самолёт", "boat": "Паром"}

## [[name, place], …] that can be reached this way
static func goals(how: String, from: String) -> Array:
	var gen := GameWorld.instance.gen
	var out := []
	for i: String in Firm.owned():
		if i == from:
			continue
		var kd := String(Firm.rec(i)["kind"])
		if how == "heli" and kd == "pad" or how == "plane" and kd == "strip" or how == "boat" and kd == "marina":
			out.append(["%s «%s»" % [Firm.KINDS[kd]["name"], Firm.rec(i)["name"]], spot_of(i)])
	match how:
		"heli":
			for q: Array in [["Аэропорт Сан-Мирадо", Vector2(-2435, 1955)], ["Центр города", _near(gen, "hospital")]]:
				if q[1] is Vector2:
					out.append([q[0], _ground(gen, q[1])])
		"plane", "boat":
			for s: Dictionary in Isles.LIST:
				if String(s["kind"]) == "private" or String(s["id"]) == "wild":
					continue
				var pr := IsleBuild.pier(gen, String(s["id"]))
				out.append([String(s["name"]), _ground(gen, (pr["p"] as Vector2) - (pr["d"] as Vector2) * 16.0)])
			out.append(["Сан-Мирадо", _ground(gen, Vector2(-2435, 1955)) if how == "plane" else _ground(gen, _near(gen, "marina"))])
	return out

static func _near(gen: WorldGen, type: String) -> Vector2:
	for q: Dictionary in gen.pois:
		if String(q["type"]) == type:
			var v: Vector3 = q["pos"]
			return Vector2(v.x, v.z)
	return Vector2(-2435, 1955)

static func _ground(gen: WorldGen, q: Vector2) -> Vector3:
	return Vector3(q.x, gen.height_at(q.x, q.y) + 0.4, q.y)

static func spot_of(id: String) -> Vector3:
	var p := Land.place(id)
	var kd := String(Firm.rec(id).get("kind", ""))
	if kd == "marina":
		return Land.frame(id) * Vector3(0, 2.4, 9.0)
	return Land.frame(id) * Vector3(0, 0.4, float(p["d"]) * 0.5 + 1.0)

static func menu(how: String, from: String) -> void:
	var w := GameWorld.instance
	var items := []
	for g: Array in goals(how, from):
		var to: Vector3 = g[1]
		var km := w.player.global_position.distance_to(to) / 1000.0
		var h := km / float(SPEED[how]) * 6.0 + 0.1
		var nm := String(g[0])
		items.append({"text": "%s • %.1f км • в пути %d мин" % [nm, km, int(h * 60.0)], "act": func() -> void:
			w.hud.close_menu()
			go(to, h, "%s: %s" % [VERB[how], nm])})
	w.hud.open_menu("Куда отправимся?", items)

static func go(to: Vector3, h: float, text: String) -> void:
	var w := GameWorld.instance
	Game.skip_hours(h)
	w.isle.ensure(to)
	w.teleport(to, w.player.yaw)
	w.hud.notify(text, 4.0)
