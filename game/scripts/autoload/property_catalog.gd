class_name PropertyCatalog
extends RefCounted
## Properties & businesses (data comes from world POIs).
static var gen: WorldGen

static func info(id: String) -> Dictionary:
	if gen == null:
		return {}
	return gen.poi_by_id.get(id, {})

static func daily_income(id: String) -> int:
	return Business.estimate(id) if Business.is_business(id) else 0

static func price(id: String) -> int:
	return int(info(id).get("price", 0))
