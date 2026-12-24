class_name Bank
extends RefCounted
## Bank «Сан-Мирадо Траст»: the account, three kinds of cards, cash machines, transfers, deposits and loans
## (with a credit rating, daily payments and what happens when they are not paid). Wages, rent and business
## profit arrive here; purchases can be paid in cash or by card (see Game.spend).

const CARDS := {
	"debit": {"name": "Дебетовая «Мирадо»", "fee": 0.01, "atm": 10000, "back": 0.0, "price": 0, "need": 0, "color": Color(0.25, 0.5, 0.95)},
	"gold": {"name": "Золотая", "fee": 0.0, "atm": 50000, "back": 0.01, "price": 1500, "need": 20000, "color": Color(0.85, 0.65, 0.2)},
	"platinum": {"name": "Платиновая", "fee": 0.0, "atm": 1000000, "back": 0.02, "price": 9000, "need": 250000, "color": Color(0.62, 0.66, 0.72)},
}
const CARD_ORDER := ["debit", "gold", "platinum"]
const DEPOSIT_RATE := 0.004         # a day
const LOAN_TERMS := [[7, 0.08], [14, 0.14], [30, 0.24]]    # days, overpayment
const MORTGAGE := [40, 0.2, 0.2]    # days, overpayment, down payment
const CAR_LOAN := [20, 0.14, 0.2]
const MAX_OVERDUE := 4              # missed days before the bank takes something away

static func st() -> Dictionary:
	return Game.life["bank"]

static func balance() -> int:
	var b: Variant = st()["balance"]
	if b is float:                   # (just loaded: the exact sum is written beside it as text)
		b = Game.exact(b, st().get("balance_s"))
		st()["balance"] = b
	return int(b)

static func card() -> Dictionary:
	return CARDS.get(String(st()["card"]), CARDS["debit"])

static func card_ok() -> bool:
	return not bool(st()["frozen"])

static func score() -> int:
	return clampi(int(st()["score"]), 300, 850)

static func _score(d: int) -> void:
	st()["score"] = clampi(score() + d, 300, 850)

static func score_text() -> String:
	var s := score()
	return "отличный" if s >= 750 else ("хороший" if s >= 650 else ("средний" if s >= 550 else ("слабый" if s >= 450 else "плохой")))

# ------------------------------------------------------------------ movements
static func _move(amount: int, reason: String) -> void:
	st()["balance"] = mini(balance() + amount, Game.MAX_MONEY)
	Game.log_transaction(amount, reason, "b")
	Game.bank_changed.emit(balance(), amount)

## money arriving on the account (wages, rent, profit, transfers from others). While a loan is overdue the bank
## keeps half of it for the debt.
static func credit(amount: int, reason := "", earned := true) -> void:
	if amount <= 0:
		return
	if earned:
		Game.stats["money_earned"] = mini(int(Game.stats["money_earned"]) + amount, Game.MAX_MONEY)
	_move(amount, reason)
	if earned:
		for l in loans():
			if int(l["over"]) > 0:
				var part := mini(mini(amount / 2, int(l["left"])), balance())
				if part > 0:
					_move(-part, "Удержано за долг: " + String(l["name"]))
					_pay_loan(l, part)
				break

static func debit(amount: int, reason := "") -> bool:
	if amount <= 0:
		return true
	if balance() < amount:
		return false
	_move(-amount, reason)
	return true

## a purchase by card: cashback of the gold and platinum cards comes at midnight
static func pay_card(amount: int, reason := "") -> bool:
	if not card_ok() or not debit(amount, reason):
		return false
	st()["cashback"] = float(st()["cashback"]) + amount * float(card()["back"])
	return true

# ------------------------------------------------------------------ cash machines and the counter
static func atm_left() -> int:
	return int(card()["atm"]) - (int(st()["atm_sum"]) if int(st()["atm_day"]) == Game.day else 0)

static func atm_fee(amount: int) -> int:
	return ceili(amount * float(card()["fee"]))

## cash from the account; at the bank's own counter there is neither a fee nor a limit
static func withdraw(amount: int, counter := false) -> String:
	if amount <= 0:
		return "Введите сумму."
	if not counter:
		if not card_ok():
			return "Карта заблокирована. Разблокируйте её в приложении банка."
		if amount > atm_left():
			return "Дневной лимит карты: осталось $%d." % maxi(atm_left(), 0)
	var fee := 0 if counter else atm_fee(amount)
	if balance() < amount + fee:
		return "На счёте недостаточно денег (нужно $%d с комиссией)." % (amount + fee)
	if Game.money + amount > Game.MAX_MONEY:
		return "Столько наличных вам не унести."
	_move(-amount, "Снятие наличных")
	if fee > 0:
		_move(-fee, "Комиссия банкомата")
	if not counter:
		if int(st()["atm_day"]) != Game.day:
			st()["atm_day"] = Game.day
			st()["atm_sum"] = 0
		st()["atm_sum"] = int(st()["atm_sum"]) + amount
	Game.move_cash(amount, "Снято со счёта")
	Audio.play("cash", -4.0)
	return ""

static func deposit_cash(amount: int) -> String:
	if amount <= 0:
		return "Введите сумму."
	if Game.money < amount:
		return "Столько наличных у вас нет."
	if balance() + amount > Game.MAX_MONEY:
		return "Банк не может принять такую сумму."
	Game.move_cash(-amount, "Внесено на счёт")
	_move(amount, "Взнос наличными")
	Audio.play("cash", -4.0)
	return ""

## to a person or another account; between accounts of the bank it is free
static func transfer(amount: int, who: String) -> String:
	if amount <= 0:
		return "Введите сумму."
	if balance() < amount:
		return "На счёте недостаточно денег."
	_move(-amount, "Перевод: " + who)
	return ""

static func order_card(id: String) -> String:
	var c: Dictionary = CARDS.get(id, {})
	if c.is_empty() or String(st()["card"]) == id:
		return "Эта карта у вас уже есть."
	if Game.net_worth() < int(c["need"]):
		return "Карта для клиентов с капиталом от $%d." % int(c["need"])
	if balance() < int(c["price"]):
		return "Выпуск стоит $%d — на счёте недостаточно." % int(c["price"])
	if int(c["price"]) > 0:
		_move(-int(c["price"]), "Выпуск карты «%s»" % c["name"])
	st()["card"] = id
	st()["frozen"] = false
	return ""

# ------------------------------------------------------------------ deposits
static func deposits() -> Array:
	return st()["deposits"]

static func open_deposit(amount: int, days: int) -> String:
	if amount < 100:
		return "Вклад — от $100."
	if balance() < amount:
		return "На счёте недостаточно денег."
	_move(-amount, "Открыт вклад на %d дн." % days)
	deposits().append({"sum": amount, "days": days, "left": days, "rate": DEPOSIT_RATE * (1.0 + days / 30.0)})
	return ""

static func deposit_payout(d: Dictionary) -> int:
	return int(d["sum"]) + int(int(d["sum"]) * float(d["rate"]) * int(d["days"]))

## before its time only the money itself comes back, without interest
static func close_deposit(d: Dictionary) -> void:
	deposits().erase(d)
	credit(int(d["sum"]), "Вклад закрыт досрочно", false)

# ------------------------------------------------------------------ loans
static func loans() -> Array:
	return st()["loans"]

static func debt_total() -> int:
	var t := 0
	for l in loans():
		t += int(l["left"])
	return t

static func daily_payment() -> int:
	var t := 0
	for l in loans():
		t += mini(int(l["daily"]), int(l["left"]))
	return t

## what the bank trusts the player with: rating, everything he owns and his regular income, less what he owes
static func credit_limit() -> int:
	if score() < 420 or overdue():
		return 0
	var v := (score() - 400) * 40.0 + Game.net_worth() * 0.25 + Game.daily_income_estimate() * 8.0 - debt_total()
	return maxi(0, int(v / 500.0) * 500)

static func overdue() -> bool:
	for l in loans():
		if int(l["over"]) > 0:
			return true
	return false

static func loan_total(amount: int, over: float) -> int:
	return int(amount * (1.0 + over))

static func take_loan(amount: int, term: int) -> String:
	if amount < 500:
		return "Кредит — от $500."
	if amount > credit_limit():
		return "Банк отказал: ваш лимит сейчас $%d." % credit_limit()
	var t: Array = LOAN_TERMS[clampi(term, 0, LOAN_TERMS.size() - 1)]
	_add_loan("cash", "Кредит на %d дн." % t[0], amount, int(t[0]), float(t[1]), "")
	credit(amount, "Кредит выдан", false)
	return ""

static func _add_loan(kind: String, name: String, amount: int, days: int, over: float, ref: String) -> Dictionary:
	var total := loan_total(amount, over)
	var l := {"id": int(st()["next"]), "kind": kind, "name": name, "sum": amount, "left": total, "daily": ceili(total / float(days)), "days": days, "over": 0, "ref": ref}
	st()["next"] = int(st()["next"]) + 1
	loans().append(l)
	_score(-5)
	return l

static func down_payment(price: int, terms: Array) -> int:
	return int(price * float(terms[2]))

## a purchase on credit: the down payment is taken now, the rest is a loan tied to what was bought
static func buy_on_credit(kind: String, price: int, name: String, ref: String) -> String:
	var terms: Array = MORTGAGE if kind == "estate" else CAR_LOAN
	var down := down_payment(price, terms)
	if score() < 480 or overdue():
		return "Банк отказал: кредитный рейтинг %d (%s)." % [score(), score_text()]
	var daily := ceili(loan_total(price - down, float(terms[1])) / float(terms[0]))
	if daily > maxi(400, int(Game.daily_income_estimate() * 0.8) + Game.funds() / 20):
		return "Банк отказал: платёж $%d в день для вас слишком велик." % daily
	if not Game.spend(down, "Первый взнос: " + name):
		return "Нужен первый взнос $%d." % down
	_add_loan(kind, ("Ипотека: " if kind == "estate" else "Автокредит: ") + name, price - down, int(terms[0]), float(terms[1]), ref)
	return ""

static func _pay_loan(l: Dictionary, amount: int) -> void:
	l["left"] = maxi(0, int(l["left"]) - amount)
	if int(l["left"]) <= 0:
		loans().erase(l)
		_score(25)
		PhoneData.message("bank", "Кредит «%s» полностью погашен. Спасибо! Рейтинг: %d." % [l["name"], score()])

static func repay(l: Dictionary, amount: int) -> String:
	amount = mini(amount, int(l["left"]))
	if amount <= 0:
		return "Введите сумму."
	if balance() < amount:
		return "На счёте недостаточно денег."
	_move(-amount, "Погашение: " + String(l["name"]))
	l["over"] = 0
	_pay_loan(l, amount)
	return ""

## the loan on something that has been sold or given away is due at once
static func settle_ref(ref: String) -> int:
	for l in loans():
		if String(l["ref"]) == ref and ref != "":
			return int(l["left"])
	return 0

static func close_ref(ref: String) -> void:
	for l in loans().duplicate():
		if String(l["ref"]) == ref and ref != "":
			_pay_loan(l, int(l["left"]))

# ------------------------------------------------------------------ midnight
static func daily() -> void:
	var back := int(float(st()["cashback"]))
	if back > 0:
		st()["cashback"] = float(st()["cashback"]) - back
		credit(back, "Кэшбэк по карте", false)
	for d in deposits().duplicate():
		d["left"] = int(d["left"]) - 1
		if int(d["left"]) <= 0:
			deposits().erase(d)
			var pay := deposit_payout(d)
			credit(pay, "Вклад с процентами", false)
			PhoneData.message("bank", "Вклад завершён: $%d с процентами зачислены на счёт." % pay)
	for l in loans().duplicate():
		if not loans().has(l):
			continue
		var pay2 := mini(int(l["daily"]), int(l["left"]))
		if balance() + Game.money >= pay2:
			var from_acc := mini(balance(), pay2)
			if from_acc > 0:
				_move(-from_acc, "Платёж: " + String(l["name"]))
			if pay2 > from_acc:
				Game.add_money(-(pay2 - from_acc), "Платёж: " + String(l["name"]))
			l["over"] = 0
			_score(2)
			_pay_loan(l, pay2)
		else:
			l["over"] = int(l["over"]) + 1
			l["left"] = int(int(l["left"]) * 1.03)
			_score(-30)
			if int(l["over"]) >= MAX_OVERDUE:
				_collect(l)
			else:
				PhoneData.message("bank", "Просрочен платёж $%d по «%s» (%d-й день). Пополните счёт, иначе банк взыщет долг имуществом." % [pay2, l["name"], int(l["over"])], true)

## the bank takes what the loan was for, or one of the cars; with nothing to take it keeps half of the wages
static func _collect(l: Dictionary) -> void:
	var ref := String(l["ref"])
	if String(l["kind"]) == "estate" and Game.has_property(ref):
		loans().erase(l)
		Game.lose_property(ref)
		PhoneData.message("bank", "«%s»: из-за долга банк забрал недвижимость. Кредит закрыт." % l["name"], true)
		return
	var rec := {}
	if String(l["kind"]) == "auto":
		rec = Game.get_owned_vehicle(int(ref.trim_prefix("car_")))
	if rec.is_empty():
		for v in Game.owned_vehicles:
			if rec.is_empty() or CarMarket.value(v) < CarMarket.value(rec):
				rec = v
	if rec.is_empty():
		PhoneData.message("bank", "Долг «%s» передан на взыскание: половина ваших доходов идёт в его счёт." % l["name"], true)
		return
	var worth := int(CarMarket.value(rec) * 0.7)
	var nm := CarMarket.title(rec)
	Game.remove_owned_vehicle(int(rec["id"]))
	if String(l["kind"]) == "auto" or worth >= int(l["left"]):
		loans().erase(l)
		var rest := maxi(0, worth - int(l["left"]))
		PhoneData.message("bank", "За долг «%s» банк изъял %s. Кредит закрыт." % [l["name"], nm], true)
		credit(rest, "Остаток после взыскания", false)
	else:
		l["over"] = 1
		PhoneData.message("bank", "За долг «%s» банк изъял %s ($%d в счёт долга)." % [l["name"], nm, worth], true)
		_pay_loan(l, worth)
