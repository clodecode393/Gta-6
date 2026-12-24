extends Node
## Persistent game state: money, ownership, progress, time/weather and save/load.

signal money_changed(amount: int, delta: int)
signal notify(text: String, duration: float)
signal wanted_changed(level: int)
signal health_changed(hp: float, armor: float)
signal time_changed(hours: float)
signal mission_state_changed
signal bank_changed(balance: int, delta: int)
signal phone_event(kind: String, who: String, text: String, urgent: bool)   # a message, a notification…
signal achievement(title: String, text: String)
signal day_passed(day: int)

const SAVE_VERSION := 4
const DAY_LENGTH_SEC := 2880.0  # 48 real minutes per game day

var money := 0
var health := 100.0
var armor := 0.0
var max_health := 100.0
var wanted := 0
var time_hours := 9.0
var day := 1
var weather := "clear"
var time_scale := 1.0
var paused_time := false

var appearance := {}          # body, skin, hair, hair_color, face
var outfit := {}              # shirt, shirt_color, pants, pants_color, shoes_color, hat, jacket
var owned_clothes: Array = [] # ids
var owned_vehicles: Array = []  # [{id, model, color, color2, rim, tint, upgrades{}, garage, health}]
var owned_properties: Array = []  # property ids
var weapons := {"fists": 1}   # weapon id -> owned
var ammo := {}                # weapon id -> rounds
var current_weapon := "fists"
var story_index := 0          # next story mission index
var missions_done: Array = []
var collectibles: Array = []  # found ids
var stunts_done: Array = []
var races_won: Array = []
var job_stats := {}           # job id -> {tasks, earned, failed}
var stats := {"distance_walked": 0.0, "distance_driven": 0.0, "cars_stolen": 0, "money_earned": 0, "wanted_max": 0,
	"missions": 0, "deaths": 0, "arrests": 0, "jobs": 0, "play_time": 0.0}
var transactions: Array = []  # [{t, amount, reason}]
var player_pos := Vector3(-1500.0, 4.5, 300.0)
var player_yaw := 0.0
var spawn_point := "safehouse_rustside"
var fuel := 1.0
var last_vehicle_id := -1
var playing := false
var is_new_game := true
var life: Dictionary = LifeState.defaults()   # LIFE & CITY: bank, phone, market, businesses, estate, law… (scripts/life)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if not playing or get_tree().paused:
		return
	stats["play_time"] = float(stats["play_time"]) + delta
	if paused_time:
		return
	skip_hours(delta * 24.0 / DAY_LENGTH_SEC * time_scale)

## `hours` pass (every frame, but also at once: sleep, hospital, taxi, waiting for a train). Midnight on the way
## is a new day with its income; sleeping past midnight used to lose both.
func skip_hours(hours: float) -> void:
	var left := hours
	while left > 0.0:
		# in steps: shops earn by the hour, also while the player sleeps
		var step := minf(left, 0.5)
		left -= step
		time_hours += step
		if time_hours >= 24.0:
			time_hours -= 24.0
			day += 1
			_new_day()
		_life_h += step
		if _life_h >= 0.5:
			Business.tick(_life_h)
			Factory.tick(_life_h)
			Dealers.tick(_life_h)
			Firm.tick(_life_h)
			Wings.tick(_life_h)
			Rotor.tick(_life_h)
			Fleet.tick(_life_h)
			Harbour.tick(_life_h)
			Rail.tick(_life_h)
			Transit.tick(_life_h)
			Haul.tick(_life_h)
			Rescue.tick(_life_h)
			OwnCity.tick(_life_h)
			Cosmos.tick(_life_h)
			UnderCity.tick(_life_h)
			Ski.tick(_life_h)
			Robo.tick(_life_h)
			Atelier.tick(_life_h)
			Expo.tick(_life_h)
			Manor.tick(_life_h)
			Resort.tick(_life_h)
			NatPark.tick(_life_h)
			Energo.tick(_life_h)
			Corp.tick(_life_h)
			CarMarket.tick_ads(_life_h)
			_life_h = 0.0
	time_changed.emit(time_hours)

var _life_h := 0.0

## midnight: businesses settle the day, rent comes in and goes out, the bank takes loan payments
func _new_day() -> void:
	Business.daily()
	Factory.daily()
	Dealers.daily()
	Firm.daily()
	Wings.daily()
	Rotor.daily()
	Fleet.daily()
	Harbour.daily()
	Rail.daily()
	Transit.daily()
	Haul.daily()
	Rescue.daily()
	OwnCity.daily()
	Cosmos.daily()
	UnderCity.daily()
	Ski.daily()
	Robo.daily()
	Atelier.daily()
	Expo.daily()
	Manor.daily()
	Resort.daily()
	NatPark.daily()
	Energo.daily()
	Corp.daily()
	CityGrow.daily()
	Regions.daily()
	Hq.daily()
	SkyWorld.daily()
	Parking.daily()
	Estate.daily()
	Law.daily()
	Bank.daily()
	day_passed.emit(day)

func reset_new_game(app: Dictionary, outf: Dictionary) -> void:
	money = 1500
	max_health = 100.0   # (200 and a stopped clock from the cheat window went on into the next new game)
	paused_time = false
	health = 100.0
	armor = 0.0
	wanted = 0
	time_hours = 10.0
	day = 1
	weather = "clear"
	appearance = app.duplicate(true)
	outfit = outf.duplicate(true)
	owned_clothes = []
	owned_vehicles = []
	owned_properties = ["safehouse_rustside"]
	weapons = {"fists": 1}
	ammo = {}
	current_weapon = "fists"
	story_index = 0
	missions_done = []
	collectibles = []
	stunts_done = []
	races_won = []
	job_stats = {}
	transactions = []
	life = LifeState.defaults()
	VehicleCatalog.drop_own()
	_life_h = 0.0
	_reset_stats()
	player_pos = Vector3.INF  # let the world choose the start point
	player_yaw = 0.0
	spawn_point = "safehouse_rustside"
	fuel = 1.0
	is_new_game = true

## all counters back to zero (keys that only one session added go away)
func _reset_stats() -> void:
	stats = {"distance_walked": 0.0, "distance_driven": 0.0, "cars_stolen": 0, "money_earned": 0, "wanted_max": 0,
		"missions": 0, "deaths": 0, "arrests": 0, "jobs": 0, "play_time": 0.0}

# ----------------------------------------------------------- money
## 10 quadrillion. A number in the save file (JSON) is exact only up to nine, so there the sums are written as text as well
const MAX_MONEY := 10_000_000_000_000_000

## the sum as it was: the text beside the number, unless somebody has changed the number
static func exact(n: Variant, text: Variant) -> int:
	var a := int(n)
	return int(text) if text is String and (text as String).is_valid_int() and absi(int(text) - a) <= 2 else a

## `money` is the cash in the pocket; the account is in Bank. Purchases go through spend(): cash, or the card when
## the cash is not enough (or the other way round, as chosen in the bank app).
func add_money(amount: int, reason := "") -> void:
	if amount == 0:
		return
	money = mini(money + amount, MAX_MONEY)
	if amount > 0:
		stats["money_earned"] = mini(int(stats["money_earned"]) + amount, MAX_MONEY)
	log_transaction(amount, reason, "c")
	money_changed.emit(money, amount)

func log_transaction(amount: int, reason: String, wallet: String) -> void:
	transactions.push_front({"d": day, "t": snappedf(time_hours, 0.01), "a": amount, "r": reason, "w": wallet})
	if transactions.size() > 80:
		transactions.resize(80)

## cash to or from the account: neither earned nor spent
func move_cash(amount: int, reason: String) -> void:
	money += amount
	log_transaction(amount, reason, "c")
	money_changed.emit(money, 0)

## what a purchase can use: cash and, with a working card, the account
func funds() -> int:
	return money + (Bank.balance() if Bank.card_ok() else 0)

func can_afford(amount: int) -> bool:
	return funds() >= amount

func spend(amount: int, reason := "") -> bool:
	if funds() < amount:
		notify.emit("Недостаточно денег: нужно $%d" % amount, 3.0)
		Audio.play("ui_error")
		return false
	var card := Bank.balance() if Bank.card_ok() else 0
	var cash := amount
	if bool(life["bank"]["card_first"]) and card >= amount:
		cash = 0
	elif money < amount:
		cash = 0 if card >= amount else money
	if cash > 0:
		add_money(-cash, reason)
	if amount > cash:
		Bank.pay_card(amount - cash, reason)
	Audio.play("cash")
	return true

## a bill that has to be paid (hospital, fine, wages): cash first, then the account even with a frozen card.
## Returns what is still owed.
func charge(amount: int, reason := "") -> int:
	var cash := mini(amount, maxi(money, 0))
	if cash > 0:
		add_money(-cash, reason)
	var acc := mini(amount - cash, maxi(Bank.balance(), 0))
	if acc > 0:
		Bank.debit(acc, reason)
	return amount - cash - acc

## everything the player owns less his debts
func net_worth() -> int:
	var t := money + Bank.balance() + CarMarket.collection_value() - Bank.debt_total()
	for d in Bank.deposits():
		t += int(d["sum"])
	for p in owned_properties:
		var pid := String(p)
		t += Business.sale_price(pid) if Business.is_business(pid) else Estate.value(pid)
	t += Land.total_value()
	return t

## regular income a day: businesses, rent and the average wage so far
func daily_income_estimate() -> int:
	var wages := 0
	for j in job_stats.values():
		wages += int(j.get("earned", 0))
	return Business.total_estimate() + Land.income_estimate() + Estate.rent_income() - Estate.lease_total() + wages / maxi(day, 1)

# ----------------------------------------------------------- wanted/health
func set_wanted(level: int) -> void:
	level = clampi(level, 0, 5)
	if level != wanted:
		wanted = level
		stats["wanted_max"] = maxi(int(stats["wanted_max"]), level)
		wanted_changed.emit(level)

## food, medicine, a doctor: the skill «Медицина» makes them work better. Returns what was gained.
func heal(hp: float) -> int:
	var before := health
	set_health(health + hp * (1.0 + 0.08 * Progress.skill_level("med")), armor)
	return roundi(health - before)

func set_health(hp: float, arm: float) -> void:
	health = clampf(hp, 0.0, max_health)
	armor = clampf(arm, 0.0, 100.0)
	health_changed.emit(health, armor)

# ----------------------------------------------------------- vehicles
func add_owned_vehicle(model: String, color: Color, color2: Color) -> Dictionary:
	# numbers are never used twice: an old offer in the phone for a car sold long ago would sell the new one
	var id := int(life["market"].get("last_car", 0)) + 1
	for v in owned_vehicles:
		id = maxi(id, int(v["id"]) + 1)
	life["market"]["last_car"] = id
	var v := {"id": id, "model": model, "color": color.to_html(false), "color2": color2.to_html(false),
		"rim": "c0c0c0", "tint": 0.0, "upgrades": {"engine": 0, "brakes": 0, "suspension": 0, "armor": 0, "turbo": 0},
		"health": 1000.0, "km": 0.0, "year": day, "garage": "", "plate": "SM%04d" % (randi() % 10000)}
	owned_vehicles.append(v)
	return v

func get_owned_vehicle(id: int) -> Dictionary:
	for v in owned_vehicles:
		if int(v["id"]) == id:
			return v
	return {}

## owned or rented for living
func has_property(pid: String) -> bool:
	return pid in owned_properties or Estate.leased(pid)

func all_properties() -> Array:
	return owned_properties + (life["estate"]["lease"] as Dictionary).keys()

## sold or taken by the bank: tenants, cars, furniture and the home spawn go with it
func lose_property(pid: String) -> void:
	owned_properties.erase(pid)
	Estate.evict_tenant(pid)
	CarMarket.evict(pid)
	(life["estate"]["furniture"] as Dictionary).erase(pid)
	(life["biz"] as Dictionary).erase(pid)
	if spawn_point == pid:
		spawn_point = "safehouse_rustside"

## a car that is sold or taken away; false while the player sits in it (it would vanish under him)
func remove_owned_vehicle(id: int) -> bool:
	var rec := get_owned_vehicle(id)
	if rec.is_empty():
		return false
	var w := GameWorld.instance
	if w != null and w.spawner != null and w.spawner.owned_spawned.has(id):
		var v: Variant = w.spawner.owned_spawned[id]
		if is_instance_valid(v):
			if (v as Vehicle).driver != null:
				return false
			(v as Vehicle).queue_free()
		w.spawner.owned_spawned.erase(id)
	owned_vehicles.erase(rec)
	return true

# ----------------------------------------------------------- weapons
func give_weapon(id: String, rounds: int) -> void:
	weapons[id] = 1
	ammo[id] = int(ammo.get(id, 0)) + rounds

# ----------------------------------------------------------- time
func time_string() -> String:
	var h := int(time_hours)
	var m := int((time_hours - h) * 60.0)
	return "%02d:%02d" % [h, m]

func is_night() -> bool:
	return time_hours < 6.0 or time_hours > 20.5

# ----------------------------------------------------------- save/load
var mp_dir := ""      # in the world of a group: the folder of the player's progress there (NetProgress)

func save_path(slot: int) -> String:
	return (mp_dir if mp_dir != "" else Settings.saves_dir) + "/save_%d.json" % slot

func to_dict() -> Dictionary:
	Bank.st()["balance_s"] = str(Bank.balance())
	return {
		"version": SAVE_VERSION, "money": money, "money_s": str(money), "health": health, "max_health": max_health, "armor": armor, "time": time_hours, "day": day,
		"weather": weather, "appearance": appearance, "outfit": outfit, "owned_clothes": owned_clothes,
		"owned_vehicles": owned_vehicles, "owned_properties": owned_properties, "weapons": weapons, "ammo": ammo,
		"current_weapon": current_weapon, "story_index": story_index, "missions_done": missions_done,
		"collectibles": collectibles, "stunts_done": stunts_done, "races_won": races_won, "job_stats": job_stats, "stats": stats,
		"transactions": transactions, "player_pos": [player_pos.x, player_pos.y, player_pos.z], "player_yaw": player_yaw,
		"spawn_point": spawn_point, "fuel": fuel,
		"life": life,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"game": Settings.game_version(),
	}

func save_game(slot: int) -> bool:
	# into a new file first, which then takes the place of the old one: a power cut or a full disk in the middle
	# of writing must not cost the save that was there
	var tmp := save_path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	var ok := f != null and f.store_string(JSON.stringify(to_dict(), "\t"))
	if f != null:
		f.close()
	if not ok or DirAccess.rename_absolute(tmp, save_path(slot)) != OK:
		notify.emit("Ошибка сохранения!", 3.0)
		return false
	if mp_dir == "" and Settings.base_dir != "user://" and not Settings.testing():
		SaveTransfer.mirror(slot, Settings.saves_dir, Settings.base_dir, Settings.game_version())
	notify.emit("Игра сохранена (слот %d)" % slot, 3.0)
	NetCloud.saved(slot)
	return true

func read_save(slot: int) -> Dictionary:
	if not FileAccess.file_exists(save_path(slot)):
		return {}
	var txt := FileAccess.get_file_as_string(save_path(slot))
	var d: Variant = JSON.parse_string(txt)
	if d is Dictionary:
		return d
	return {}

## "миссия 5" / "сюжет пройден" for the lists of saves
func save_progress_text(d: Dictionary) -> String:
	var i := int(d.get("story_index", 0))
	return "миссия %d" % (i + 1) if i < MissionManager.STORY.size() else "сюжет пройден"

func latest_slot() -> int:
	var best := -1
	var best_t := 0
	for s in range(0, 6):
		var p := save_path(s)
		if FileAccess.file_exists(p):
			var t := FileAccess.get_modified_time(p)
			if t > best_t:
				best_t = t
				best = s
	return best

func load_game(slot: int) -> bool:
	var d := read_save(slot)
	if d.is_empty():
		return false
	money = exact(d.get("money", 0), d.get("money_s"))
	max_health = clampf(float(d.get("max_health", 100.0)), 100.0, 200.0)
	paused_time = false
	health = clampf(float(d.get("health", 100.0)), 1.0, max_health)
	armor = float(d.get("armor", 0.0))
	time_hours = float(d.get("time", 12.0))
	day = int(d.get("day", 1))
	weather = String(d.get("weather", "clear"))
	appearance = d.get("appearance", {})
	outfit = d.get("outfit", {})
	owned_clothes = d.get("owned_clothes", [])
	owned_vehicles = d.get("owned_vehicles", [])
	owned_properties = d.get("owned_properties", ["safehouse_rustside"])
	weapons = d.get("weapons", {"fists": 1})
	ammo = d.get("ammo", {})
	current_weapon = String(d.get("current_weapon", "fists"))
	story_index = int(d.get("story_index", 0))
	missions_done = d.get("missions_done", [])
	collectibles = d.get("collectibles", [])
	stunts_done = d.get("stunts_done", [])
	races_won = d.get("races_won", [])
	job_stats = d.get("job_stats", {})
	var st: Dictionary = d.get("stats", {})
	_reset_stats()   # (what an old save does not have was kept from the game played before it)
	for k in st.keys():
		# JSON knows no whole numbers: the statistics showed "3.0 cars stolen"
		stats[k] = int(st[k]) if stats.get(k, 0) is int else st[k]
	transactions = d.get("transactions", [])
	life = LifeState.fix(d.get("life", {}))
	AutoBrand.register_all()
	_life_h = 0.0
	var pp: Array = d.get("player_pos", [])
	player_pos = Vector3(float(pp[0]), float(pp[1]), float(pp[2])) if pp.size() == 3 else Vector3.INF
	player_yaw = float(d.get("player_yaw", 0.0))
	spawn_point = String(d.get("spawn_point", "safehouse_rustside"))
	fuel = float(d.get("fuel", 1.0))
	wanted = 0
	is_new_game = false
	return true
