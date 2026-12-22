class_name AuctionSale
extends RefCounted
## One lot under the hammer. The others bid when they like the price, the more hot-blooded sooner; after each bid the
## auctioneer counts to three. The player is "me".

const PEOPLE := ["Маркус Рейн", "Елена Вос", "Коллекционер из Дубая", "Дейв Коллинз", "Мадам Лоран", "Сеть «Ретро»", "Рита Кастильо", "Господин Танака", "Олли Бергер", "Музей «Век Моторов»", "Аноним по телефону", "Грета Хольм"]
const WAIT := 5.0

var lot: Dictionary
var price := 0
var leader := ""
var left := WAIT + 2.0
var done := false
var result := ""
var log: Array = []             # [who, price]
var folk: Array = []            # {name, max, hot, t}
var rng := RandomNumberGenerator.new()

func _init(l: Dictionary, seed_ := -1) -> void:
	lot = l
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	price = int(l["start"])
	var names := PEOPLE.duplicate()
	var n := rng.randi_range(3, 5) + (1 if Auction.has("vip") else 0) + (1 if Auction.has("online") else 0)
	for k in n:
		var i := rng.randi() % names.size()
		folk.append({"name": names[i], "max": int(int(l["worth"]) * rng.randf_range(0.6, 1.18) * (1.08 if Auction.has("vip") else 1.0)), "hot": rng.randf_range(0.5, 1.6), "t": rng.randf_range(0.5, 3.0)})
		names.remove_at(i)

## how much more the next bid is
func step_of() -> int:
	return maxi(50, int(price * 0.05 / 50.0) * 50)

func next_price() -> int:
	return price if log.is_empty() else price + step_of()

func can_bid(more := 1.0) -> String:
	if done:
		return "Молоток уже упал."
	if int(lot["own"]) >= 0:
		return "Это ваша машина."
	if leader == "me":
		return "Ваша ставка и так самая высокая."
	if Game.funds() < _mine(more):
		return "У вас нет столько денег."
	return ""

func _mine(more: float) -> int:
	return next_price() if more <= 1.0 else price + int(step_of() * more)

func bid(more := 1.0) -> String:
	var e := can_bid(more)
	if e != "":
		return e
	_put("me", _mine(more))
	# a bold bid frightens some of the others
	if more > 1.0:
		for f: Dictionary in folk:
			if rng.randf() < 0.25:
				f["max"] = int(int(f["max"]) * 0.93)
	return ""

func _put(who: String, p: int) -> void:
	price = p
	leader = who
	left = WAIT
	log.push_front([who, p])
	for f: Dictionary in folk:
		f["t"] = rng.randf_range(0.6, 4.2) / float(f["hot"])

func step(delta: float) -> void:
	if done:
		return
	left -= delta
	for f: Dictionary in folk:
		if String(f["name"]) == leader:
			continue
		f["t"] = float(f["t"]) - delta
		if float(f["t"]) <= 0.0:
			f["t"] = 99.0
			if next_price() <= int(f["max"]):
				var jump := 1.0 if rng.randf() < 0.8 else 2.0
				var p := next_price() + int((jump - 1.0) * step_of())
				_put(String(f["name"]), p if p <= int(f["max"]) else next_price())
				return
	if left <= 0.0:
		finish()

func finish() -> void:
	done = true
	result = Auction.settle(lot, leader, price)

## nobody looks: the whole sale at once
func play_out() -> String:
	var guard := 0
	while not done and guard < 4000:
		step(0.25)
		guard += 1
	return result

## "раз… два…"
func call_out() -> String:
	if done:
		return "Продано!" if leader != "" else "Снято с торгов"
	if left < 1.4:
		return "Два…"
	if left < 2.8:
		return "Раз…"
	return "Кто больше?"
