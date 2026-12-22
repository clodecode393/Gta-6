class_name LifeState
extends RefCounted
## The saved state of the LIFE & CITY systems (Game.life, one key of the save file). Old saves do not have it:
## fix() fills in whatever is missing, so every save of an earlier version loads.

static func defaults() -> Dictionary:
	return {
		"bank": {"balance": 0, "acc": "SM %04d %04d" % [randi() % 10000, randi() % 10000], "card": "debit", "frozen": false, "card_first": false,
			"loans": [], "deposits": [], "score": 600, "atm_day": 0, "atm_sum": 0, "cashback": 0.0, "next": 1},
		"phone": {"notes": [], "threads": {}, "unread": {}, "calls": [], "dnd": false, "friends": {}, "orders": [], "blocked": []},
		"market": {"lot": [], "lot_day": 0, "ads": [], "ads_day": 0, "selling": [], "sold": 0, "bought": 0, "next": 1, "last_car": 0},
		"biz": {},
		"estate": {"furniture": {}, "tenants": {}, "lease": {}, "parking": {}, "garages": {}, "office": {}},
		"law": {"fines": [], "points": 0, "license_until": 0, "jail_h": 0.0, "record": [], "next": 1, "cams": true},
		"med": {"insured_until": 0, "calls": 0, "ill": "", "treated": 0},
		"fun": {"records": {}, "fish": {}, "wins": {}},
		"prog": {"xp": 0, "skills": {}, "ach": {}, "path": "", "path_step": 0, "rep": 0, "brands": [], "counters": {}, "rewards": []},
		"season": {"mode": "auto", "offset": 0},
		"city": {"events": 0, "helped": 0},
		"empire": {"land": {}, "brand": {}, "models": [], "drafts": [], "next": 1, "salons": [], "factory": {}, "stock": [], "parkings": [], "log": [], "sold": 0, "income": 0, "spent": 0, "uid": 1},
		"race": {"best": {}, "done": {}, "champ": {}, "cups": {}, "team": {}, "tests": [], "medals": {}, "log": [], "starts": 0, "wins": 0, "podiums": 0, "fans": 0, "level": 1},
		"firm": {"rivals": {}, "market": {}, "log": []},
		"isles": {"found": [], "seen": [], "own": {}},
		"air": {"tix": [], "late": {}, "bags": [], "miles": 0, "n": 0, "types": {}, "ports": {}},
	}

## adds what an older save does not have; keys that are there stay as they are
static func fix(d: Variant) -> Dictionary:
	var out: Dictionary = (d as Dictionary) if d is Dictionary else {}
	_merge(out, defaults())
	return out

static func _merge(into: Dictionary, def: Dictionary) -> void:
	for k in def.keys():
		if not into.has(k) or typeof(into[k]) == TYPE_NIL:
			into[k] = def[k]
		elif def[k] is Dictionary:
			if into[k] is Dictionary:
				_merge(into[k], def[k])
			else:
				into[k] = def[k]
		elif def[k] is Array and not into[k] is Array:
			into[k] = def[k]
