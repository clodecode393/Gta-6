class_name CityGrow
extends RefCounted
## The city changes by itself: other companies buy free plots, put up houses there (one sees them grow, week by week) and
## later on one may buy them; every few days a festival comes to one of the free places. Game.life["grow"].

const KINDS := ["tower", "hotel", "uni", "aqua", "garden", "museum", "fashion", "tech", "tower"]
const DAYS := 6                 # to build a house
const MOST := 9                 # plots at most
const KEEP := 12                # so many stay free for the player
const OWNERS := ["Кейн Холдинг", "Палма Групп", "Залив Девелопмент", "Норд Билдинг", "Атлас Строй", "Семья Веласко"]
## festival: name, what goes on, colour
const FESTS := {
	"music": ["Музыкальный фестиваль", "Большая сцена, танцы до ночи", "e0457b"],
	"food": ["Фестиваль еды", "Двенадцать кухонь и длинный стол", "f0912d"],
	"light": ["Фестиваль света", "Фонари, шары и салют вечером", "7a5cff"],
	"city": ["День города", "Парад, флаги и поздравления", "2f8fe0"],
	"kids": ["Детский праздник", "Клоуны, шарики и конкурсы", "3fbf6a"],
}
const FORDER := ["music", "food", "light", "city", "kids"]
const PLACES := ["mid", "mid4", "mid3", "down", "down2", "biz2", "south", "south2", "palm", "mid2", "lag", "seco", "isle1"]

static func st() -> Dictionary:
	if not Game.life.has("grow"):
		Game.life["grow"] = {}
	var s: Dictionary = Game.life["grow"]
	for k: Array in [["sites", {}], ["fest", {}], ["next", 0], ["party", 0], ["seen", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("grow")

# ------------------------------------------------------------------ building sites of others
static func site(id: String) -> Dictionary:
	return (st()["sites"] as Dictionary).get(id, {}) if has() and not Land.owned(id) else {}

## 0…1; 1 = the house stands
static func part(id: String) -> float:
	var s := site(id)
	return clampf(float(Game.day - int(s["day"])) / DAYS, 0.0, 1.0) if not s.is_empty() else 0.0

static func busy(id: String) -> bool:
	return not site(id).is_empty() and part(id) < 1.0

static func done(id: String) -> bool:
	return not site(id).is_empty() and part(id) >= 1.0

## the finished house, ready to be bought
static func house(id: String) -> Dictionary:
	if not done(id):
		return {}
	return site(id)["b"]

static func price(id: String) -> int:
	return int(Firm.cost(house(id)) * 1.2) if done(id) else 0

## how it differs from what the world shows
static func sig(id: String) -> String:
	if not has():
		return ""
	if String(fest().get("plot", "")) == id and not Land.owned(id):
		return "fest " + String(fest()["k"])
	return "" if site(id).is_empty() else "%d" % int(part(id) * DAYS)

static func vacant() -> Array:
	var out := []
	for id: String in Land.ids():
		var r := Land.row(id)
		if Land.owned(id) or not (r[5] as Array).is_empty() or r.size() > 6 or not (st()["sites"] as Dictionary).get(id, {}).is_empty() or Land.place(id).is_empty():
			continue
		out.append(id)
	return out

static func start(id: String, kind := "") -> bool:
	if not id in vacant():
		return false
	var k := kind if kind != "" else String(KINDS[randi() % KINDS.size()])
	var b := Firm.new_building(k)
	if k == "tower":
		b["parts"] = {"flat": 1 + randi() % 4, "office": 1 + randi() % 4, "shops": 1}
	elif k == "hotel":
		b["parts"] = {"std": 4 + randi() % 4, "lux": 2}
	b["look"]["wall"] = Firm.LOOKS["wall"][randi() % (Firm.LOOKS["wall"] as Array).size()]
	b["look"]["accent"] = Firm.LOOKS["accent"][randi() % (Firm.LOOKS["accent"] as Array).size()]
	b["staff"] = Firm.need(b)
	var who: String = OWNERS[randi() % OWNERS.size()]
	st()["sites"][id] = {"day": Game.day, "who": who, "b": b}
	Land.changed(id)
	return true

# ------------------------------------------------------------------ festivals
static func fest() -> Dictionary:
	if not has():
		return {}
	var f: Dictionary = st()["fest"]
	return f if not f.is_empty() and int(f["till"]) >= Game.day else {}

static func hold(k: String, id := "") -> bool:
	var l := PLACES.filter(func(p: String) -> bool: return p in vacant()) if id == "" else [id]
	if l.is_empty():
		return false
	var at: String = l[randi() % l.size()]
	st()["fest"] = {"k": k, "plot": at, "till": Game.day + 1, "joined": false}
	st()["party"] = Game.day
	st()["seen"] = int(st()["seen"]) + 1
	Land.changed(at)
	PhoneData.message("city", "%s! Место: %s. Два дня, вход свободный: телефон → «Город»." % [Lang.t(String(FESTS[k][0])), Lang.t(Land.plot_name(at))])
	return true

## more people are about where there is a festival
static func crowd(id: String) -> float:
	var f := fest()
	if f.is_empty() or PrivateIsles.is_site(id):
		return 1.0
	return 1.35 if String(f["plot"]) == id else 1.1

static func daily() -> void:
	var s := st()
	# the festival is over: its place is free again
	if not (s["fest"] as Dictionary).is_empty() and int(s["fest"]["till"]) < Game.day:
		var old := String(s["fest"]["plot"])
		s["fest"] = {}
		Land.changed(old)
	for id: String in (s["sites"] as Dictionary).keys():
		if Land.owned(id):
			(s["sites"] as Dictionary).erase(id)
			continue
		if part(id) >= 1.0 and not bool(s["sites"][id].get("told", false)):
			s["sites"][id]["told"] = true
			PhoneData.message("realtor", "Построено: %s «%s», %s. Хозяин готов продать за $%s." % [Lang.t(String(Firm.KINDS[s["sites"][id]["b"]["kind"]]["name"])).to_lower(), s["sites"][id]["b"]["name"], Lang.t(Land.plot_name(id)), Life.fmt(Land.price(id))])
		Land.changed(id)
	if Game.day < 3:
		return
	if (s["sites"] as Dictionary).size() < MOST and vacant().size() > KEEP and Game.day >= int(s["next"]):
		var l := vacant().filter(func(p: String) -> bool: return p != String(fest().get("plot", "")))
		if not l.is_empty() and randf() < 0.6:
			start(l[randi() % l.size()])
			s["next"] = Game.day + 2 + randi() % 3
	if fest().is_empty() and Game.day - int(s["party"]) >= 5 and randf() < 0.4:
		hold(String(FORDER[randi() % FORDER.size()]))

## for the app «Город»: [[plot, what, how far 0…1]…]
static func works() -> Array:
	var out := []
	for id: String in st()["sites"]:
		if not site(id).is_empty():
			out.append([id, site(id), part(id)])
	return out
