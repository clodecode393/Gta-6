class_name Special
extends RefCounted
## Special vehicles built to order: rescue, municipal and building machines, buses, lorries. Colours, a kit of equipment;
## each has a function of its own. The collection counts what the player has ever built.

## model -> [price, group, what it does]
const LIST := {
	"fire": [310000, "resc", "Лафетный ствол: 5000 литров воды. Рукав можно взять в руки"],
	"ladder": [480000, "resc", "Лестница на 25 метров: снимает людей с крыш, по ней можно подняться"],
	"rescuer": [260000, "resc", "Инструмент режет металл втрое быстрее, лебёдка ставит машины на колёса"],
	"ambulance": [145000, "resc", "Перевязка на месте и работа парамедиком"],
	"tow": [92000, "city", "Цепляет машины: работа эвакуатором"],
	"garbage": [124000, "city", "Вывоз мусора по маршруту"],
	"sweeper": [118000, "city", "Щётки и вода: уборка улиц за деньги"],
	"dump": [176000, "build", "Возит песок и поднимает кузов"],
	"mixer": [192000, "build", "Везёт бетон, пока он не застыл"],
	"crane": [390000, "build", "Стрела на 20 метров: ставит контейнеры на грузовики"],
	"loader": [158000, "build", "Ковш: собирает кучи грунта"],
	"digger": [224000, "build", "Стрела с ковшом: копает траншеи"],
	"bus": [90000, "city", "Работа на городском маршруте"],
	"ebus": [290000, "city", "Тихий электробус для маршрута"],
	"hauler": [70000, "build", "Перевозка грузов"],
}
const GROUPS := {"resc": "Спасательные", "city": "Городские", "build": "Строительные и грузовые"}
const KITS := ["Обычная комплектация", "Усиленная", "Профессиональная", "Лучшая"]
const JOBS := {"ladder": "fire", "rescuer": "fire", "ambulance": "paramedic", "tow": "tow", "garbage": "garbage", "bus": "bus", "ebus": "bus", "ebus_l": "bus", "hauler": "trucker", "fire": "fire"}
const PRIZE := 750000

static func st() -> Dictionary:
	if not Game.life.has("special"):
		Game.life["special"] = {"had": [], "done": {}, "prize": false}
	return Game.life["special"]

static func price(m: String, kit := 0) -> int:
	return int(float(LIST[m][0]) * (1.0 + 0.22 * kit))

static func had() -> Array:
	return Game.life["special"]["had"] if Game.life.has("special") else []

static func mine(m: String) -> int:
	return Game.owned_vehicles.filter(func(v: Dictionary) -> bool: return String(v["model"]) == m).size()

## "" when it stands in the street, else why not
static func order(w: GameWorld, m: String, c1: Color, c2: Color, kit: int) -> String:
	if w.interactions.inside != null:
		return "Выйдите на улицу: машину пригонят прямо к вам."
	var p := price(m, kit)
	if not Game.spend(p, "Спецтехника: " + String(VehicleCatalog.spec(m)["name"])):
		return "Нужно $%s." % Life.fmt(p)
	var r := Game.add_owned_vehicle(m, c1, c2)
	r["upgrades"]["kit"] = kit
	r["upgrades"]["engine"] = kit
	r["upgrades"]["brakes"] = mini(kit, 2)
	var v := w.spawner.deliver_owned(int(r["id"]), w.map_pos())
	if v != null:
		v.refuel_full()
		w.hud.set_waypoint(v.global_position, String(v.spec["name"]))
	if not m in had():
		(st()["had"] as Array).append(m)
		Progress.add_xp(80, "cars")
		if had().size() >= LIST.size() and not bool(st()["prize"]):
			st()["prize"] = true
			Bank.credit(PRIZE, "Коллекция спецтехники собрана")
			w.hud.big_message("Коллекция собрана!", Color(1.0, 0.85, 0.4), 3.0)
	return ""

## how many orders were done with this machine
static func done(m: String) -> int:
	return int((st()["done"] as Dictionary).get(m, 0))
