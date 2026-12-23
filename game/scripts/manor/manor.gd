class_name Manor
extends RefCounted
## The smart mansion: the estate at the northern road with a gate that knows its owner, pool, terrace, underground garage,
## cinema, cameras, guards, scenes of light, an interior to choose, guests. Saved in Game.life["manor"].

const PRICE := 9000000
## part: name, text, price, a day, comfort
const PARTS := {
	"pool": ["Бассейн", "Подогрев и подсветка", 650000, 260, 12],
	"terrace": ["Большая терраса", "На крыше: лежаки, бар и вид на горы", 420000, 90, 10],
	"cinema": ["Домашний кинотеатр", "Большой экран и мягкие кресла", 480000, 60, 12],
	"garage": ["Подземный гараж", "Восемь машин из вашей коллекции и лифт", 950000, 180, 12],
	"cams": ["Видеонаблюдение", "Смотрите камеры с телефона", 240000, 70, 8],
	"guard": ["Охрана", "Двое у ворот днём и ночью", 180000, 1300, 10],
	"garden": ["Сад с фонтаном", "Садовник, цветы и дорожки", 280000, 240, 10],
	"cook": ["Повар", "Завтрак всегда готов", 120000, 520, 8],
}
const ORDER := ["pool", "terrace", "cinema", "garage", "cams", "guard", "garden", "cook"]
## name, wall, floor, furniture, accent
const STYLES := {
	"modern": ["Современный", "eceff3", "8d8f94", "2b2f38", "19a7ce"], "classic": ["Классический", "efe4cf", "7a4a2a", "6b2f2a", "c9a24b"],
	"loft": ["Лофт", "9b5b45", "5c5a57", "3b3530", "e07a2f"], "sea": ["Морской", "e3f0f5", "c9b38c", "f4f6f8", "1f6fb2"]}
const STYLE_PRICE := 90000
## name, colour, power
const LIGHTS := {"auto": ["Автоматически", "fff1dc", 1.0], "bright": ["Ярко", "f5faff", 1.5], "warm": ["Уютный вечер", "ffb765", 0.8], "party": ["Вечеринка", "ff4fa0", 1.1], "off": ["Выключить", "2a3044", 0.25]}
const PARTIES := [["Ужин с друзьями", 6000, 5, 3.0], ["Вечеринка у бассейна", 28000, 9, 5.0], ["Приём для важных гостей", 95000, 12, 6.0]]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("manor"):
		Game.life["manor"] = {}
	var s: Dictionary = Game.life["manor"]
	for k: Array in [["name", ""], ["parts", []], ["style", "modern"], ["light", "auto"], ["blinds", false], ["locked", false], ["music", false], ["party", {}], ["last_party", -9], ["paid", 0], ["log", []], ["ate", -1]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("manor") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Умный особняк"

static func part(p: String) -> bool:
	return has() and p in (st()["parts"] as Array)

static func found(nm: String) -> String:
	if has():
		return "Особняк уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Умный особняк «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	st()["name"] = t
	st()["paid"] = PRICE
	rev += 1
	Progress.add_xp(400, "home")
	PhoneData.message("bank", "Добро пожаловать домой! Поместье «%s» слушается телефона: свет, шторы, ворота, камеры и гости." % t)
	return ""

static func add(p: String) -> String:
	if not has():
		return "Сначала купите особняк."
	if part(p):
		return "Это у вас уже есть."
	if not Game.spend(int(PARTS[p][2]), String(PARTS[p][0])):
		return "Нужно $%s." % Life.fmt(int(PARTS[p][2]))
	(st()["parts"] as Array).append(p)
	st()["paid"] = int(st()["paid"]) + int(PARTS[p][2])
	rev += 1
	Progress.add_xp(60, "home")
	return ""

static func restyle(s: String) -> String:
	if String(st()["style"]) == s:
		return "Так уже и есть."
	if not Game.spend(STYLE_PRICE, "Новый интерьер"):
		return "Нужно $%s." % Life.fmt(STYLE_PRICE)
	st()["style"] = s
	rev += 1
	return ""

static func put(key: String, v: Variant) -> void:
	st()[key] = v
	rev += 1

static func comfort() -> int:
	var c := 18
	for p: String in st()["parts"]:
		c += int(PARTS[p][4])
	return mini(c, 100)

static func upkeep() -> int:
	if not has():
		return 0
	var s := 420
	for p: String in st()["parts"]:
		s += int(PARTS[p][3])
	return s

# ------------------------------------------------------------------ guests
static func party() -> Dictionary:
	return st()["party"] if has() else {}

static func invite(k: int) -> String:
	if not has():
		return "Сначала купите особняк."
	if not party().is_empty():
		return "Гости уже здесь."
	if Game.day - int(st()["last_party"]) < 1:
		return "Дайте дому отдохнуть до завтра."
	if k == 1 and not part("pool"):
		return "Для этого нужен бассейн."
	if k == 2 and comfort() < 60:
		return "Важные гости ждут уюта хотя бы 60 %."
	if not Game.spend(int(PARTIES[k][1]), String(PARTIES[k][0])):
		return "Нужно $%s." % Life.fmt(int(PARTIES[k][1]))
	st()["party"] = {"k": k, "left": float(PARTIES[k][3]), "talk": []}
	st()["last_party"] = Game.day
	rev += 1
	return ""

## the owner says a word to a guest: every guest once
static func greet(i: int) -> bool:
	var p := party()
	if p.is_empty() or i in (p["talk"] as Array):
		return false
	(p["talk"] as Array).append(i)
	Progress.add_xp(8, "fun")
	return true

static func _end_party() -> void:
	var p := party()
	var k := int(p["k"])
	var n := (p["talk"] as Array).size()
	var nice := comfort() / 100.0 * 0.6 + minf(n / float(PARTIES[k][2]), 1.0) * 0.4
	st()["party"] = {}
	rev += 1
	var gift := int(float(PARTIES[k][1]) * nice * [0.7, 0.9, 1.6][k])
	if AutoBrand.has_brand():
		AutoBrand.add_rep(nice * [0.5, 1.0, 3.0][k])
	Progress.count("manor_parties")
	Progress.add_xp(int(nice * [40, 80, 160][k]), "fun")
	if gift > 0:
		Bank.credit(gift, "Подарки гостей")
	PhoneData.message("bank", "Гости разошлись: %s. Подарки и выгодные знакомства: +$%s." % [Lang.t("в восторге" if nice > 0.75 else ("довольны" if nice > 0.45 else "было скучновато")), Life.fmt(gift)])

# ------------------------------------------------------------------ time
static func tick(h: float) -> void:
	if not has():
		return
	if not party().is_empty():
		party()["left"] = float(party()["left"]) - h
		if float(party()["left"]) <= 0.0:
			_end_party()

static func daily() -> void:
	if not has():
		return
	Game.charge(upkeep(), "Содержание особняка")
	# thieves: guards and cameras decide how it ends
	if randf() < 0.09:
		var safe := (0.55 if part("guard") else 0.0) + (0.3 if part("cams") else 0.0) + (0.12 if bool(st()["locked"]) else 0.0)
		var txt := ""
		if randf() < safe:
			txt = Lang.t("Ночью к дому подошёл вор, но охрана дома его прогнала.")
		else:
			var loss := mini(int(Game.funds() * 0.002), 60000) + 1500
			Game.charge(loss, "Кража в особняке")
			txt = Lang.t("Ночью в дом забрались воры и унесли вещей на $%s. Камеры и охрана помогли бы.") % Life.fmt(loss)
		(st()["log"] as Array).push_front({"day": Game.day, "t": txt})
		if (st()["log"] as Array).size() > 8:
			(st()["log"] as Array).resize(8)
		PhoneData.message("bank", txt)

static func breakfast() -> String:
	if not part("cook"):
		return "Наймите повара."
	if int(st()["ate"]) == Game.day:
		return "Сегодня вы уже завтракали."
	st()["ate"] = Game.day
	Game.heal(200.0)
	Progress.add_xp(10, "home")
	return ""

static func worth() -> int:
	return int(int(st()["paid"]) * 0.85) if has() else 0

## cars that stand in the garage: the first eight of the collection
static func cars() -> Array:
	return Game.owned_vehicles.filter(func(v: Dictionary) -> bool: return String(VehicleCatalog.spec(String(v["model"]))["kind"]) in ["car", "bike"] and not String(VehicleCatalog.spec(String(v["model"])).get("cls", "")) in ["bus", "truck"]).slice(0, 8)
