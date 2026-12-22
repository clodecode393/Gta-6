class_name EmpireCheat
extends RefCounted
## What the cheat window gives the player's companies: materials that never run out, stores without an end and lines
## that work several times faster. Kept in the save with everything else of the empire.

const PLENTY := 1000000                 # "without an end" as a number that can still be counted with
const SPEEDS := [1, 2, 3, 4, 5, 10]

static func st() -> Dictionary:
	var e := AutoBrand.st()
	if not e.has("cheat"):
		e["cheat"] = {}
	return e["cheat"]

static func mats() -> bool:
	return bool(st().get("mats", false))

static func room() -> bool:
	return bool(st().get("room", false))

static func speed() -> int:
	return clampi(int(st().get("speed", 1)), 1, 10)

## what was made until now counts at the old rules
static func put(key: String, v: Variant) -> void:
	for id: String in Factory.owned():
		Factory.run(id)
	st()[key] = v
	for id2: String in Factory.owned():
		Land.changed(id2)

static func num(n: float) -> String:
	return "∞" if n >= PLENTY * 0.5 else str(int(n))
