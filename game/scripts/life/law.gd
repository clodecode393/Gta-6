class_name Law
extends RefCounted
## The law on paper: fines and penalty points, the criminal record, prison terms, medical insurance.
## What happens in the street (cameras, traffic stops, the prison cell) is in TrafficLaw and Prison.

const LIMIT_CITY := 80.0            # km/h; the game is quick, so are its speed limits
const LIMIT_AVENUE := 110.0
const LIMIT_HIGHWAY := 160.0
const POINTS_MAX := 12              # from here on the driving licence is suspended
const SUSPEND_DAYS := 3
const JAIL_HOURS := {1: 0, 2: 0, 3: 12, 4: 24, 5: 48}

static func st() -> Dictionary:
	return Game.life["law"]

# ------------------------------------------------------------------ fines
static func fines() -> Array:
	return st()["fines"]

static func total() -> int:
	var t := 0
	for f in fines():
		t += int(f["sum"])
	return t

## a fine: three days to pay it, then it grows by a half and the bailiffs take it from the account
static func fine(what: String, sum: int, points := 0) -> Dictionary:
	var f := {"id": int(st()["next"]), "what": what, "sum": sum, "day": Game.day, "due": Game.day + 3, "late": false}
	st()["next"] = int(st()["next"]) + 1
	fines().append(f)
	st()["points"] = int(st()["points"]) + points
	Progress.count("fines")
	PhoneData.message("city", "Штраф: %s — $%d. Оплатить до дня %d (потом +50 %%).%s" % [what, sum, int(f["due"]), " Штрафные баллы: %d из %d." % [int(st()["points"]), POINTS_MAX] if points > 0 else ""], true,
		[["Оплатить $%d" % sum, "fine_pay"]], {"id": int(f["id"])})
	if int(st()["points"]) >= POINTS_MAX and int(st()["license_until"]) <= Game.day:
		st()["points"] = 0
		st()["license_until"] = Game.day + SUSPEND_DAYS
		PhoneData.message("city", "Водительские права приостановлены на %d дня: набрано %d баллов. Если остановит патруль — эвакуация и крупный штраф." % [SUSPEND_DAYS, POINTS_MAX], true)
	return f

static func find(id: int) -> Dictionary:
	for f in fines():
		if int(f["id"]) == id:
			return f
	return {}

static func pay(id: int) -> String:
	var f := find(id)
	if f.is_empty():
		return "Этот штраф уже оплачен."
	if not Game.spend(int(f["sum"]), "Штраф: " + String(f["what"])):
		return "Не хватает денег: нужно $%d." % int(f["sum"])
	fines().erase(f)
	return ""

static func pay_all() -> String:
	if fines().is_empty():
		return "Штрафов нет."
	if not Game.spend(total(), "Оплата штрафов"):
		return "Нужно $%d." % total()
	fines().clear()
	return ""

static func licensed() -> bool:
	return Game.day >= int(st()["license_until"])

## overdue fines: +50 %, then the bailiffs; nothing to take: the police look for the debtor
static func debtor() -> bool:
	return fines().any(func(f: Dictionary) -> bool: return bool(f["late"]))

static func daily() -> void:
	for f in fines().duplicate():
		if Game.day <= int(f["due"]):
			continue
		if not bool(f["late"]):
			f["late"] = true
			f["sum"] = int(int(f["sum"]) * 1.5)
		var left := Game.charge(int(f["sum"]), "Взыскан штраф: " + String(f["what"]))
		if left <= 0:
			fines().erase(f)
			PhoneData.message("city", "Просроченный штраф «%s» взыскан со счёта: $%d." % [f["what"], int(f["sum"])], true)
		else:
			f["sum"] = left
			PhoneData.message("city", "Долг по штрафу «%s»: $%d. Денег нет — вы в списке должников, патруль может вас задержать." % [f["what"], left], true)
	if Game.day % 2 == 0 and int(st()["points"]) > 0:
		st()["points"] = int(st()["points"]) - 1

# ------------------------------------------------------------------ record and prison
static func add_record(what: String) -> void:
	var r: Array = st()["record"]
	r.push_front({"what": what, "day": Game.day})
	if r.size() > 20:
		r.resize(20)

static func jailed() -> bool:
	return float(st()["jail_h"]) > 0.0

static func term(stars: int) -> float:
	var h := float(JAIL_HOURS.get(clampi(stars, 1, 5), 12))
	# repeat offenders sit longer
	return h * (1.0 + 0.1 * mini((st()["record"] as Array).size(), 5))

static func bail() -> int:
	return maxi(1500, int(ceilf(float(st()["jail_h"]))) * 180)

# ------------------------------------------------------------------ medicine
const INSURANCE_PRICE := 450
const INSURANCE_DAYS := 14

static func insured() -> bool:
	return Game.day < int(Game.life["med"]["insured_until"])

static func buy_insurance() -> String:
	if not Game.spend(INSURANCE_PRICE, "Медицинская страховка"):
		return "Нужно $%d." % INSURANCE_PRICE
	var m: Dictionary = Game.life["med"]
	m["insured_until"] = maxi(int(m["insured_until"]), Game.day) + INSURANCE_DAYS
	return ""

## what medical help costs the player: the insurance pays four fifths of it
static func med_price(base: int) -> int:
	return maxi(1, int(base * (0.2 if insured() else 1.0) * (0.5 if Firm.has_part("uni", "med") else 1.0)))
