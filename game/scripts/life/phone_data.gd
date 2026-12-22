class_name PhoneData
extends RefCounted
## What the smartphone remembers (saved): messages by contact, notifications, the call log, friendships.
## Everything that wants to tell the player something by phone goes through message() / note() / missed().

const CONTACTS := {
	# id: name, who they are, colour, kind (story / service / friend)
	"ray": ["Рэй Кастильо", "«Кастильо Кастомс», друг", Color(1.0, 0.55, 0.2), "story"],
	"nina": ["Нина", "гонщица, подруга", Color(1.0, 0.45, 0.85), "story"],
	"mia": ["Мия", "бариста", Color(0.95, 0.7, 0.45), "friend"],
	"artem": ["Артём", "тренер в зале", Color(0.45, 0.8, 0.5), "friend"],
	"leo": ["Лео", "рыбак с пристани", Color(0.4, 0.75, 0.95), "friend"],
	"vera": ["Вера", "врач", Color(0.95, 0.45, 0.5), "friend"],
	"emergency": ["Скорая помощь", "вызов врачей", Color(1.0, 0.3, 0.3), "service"],
	"police": ["Полиция", "сообщить о преступлении", Color(0.35, 0.55, 1.0), "service"],
	"mechanic": ["Механик", "пригонит вашу машину", Color(1.0, 0.8, 0.2), "service"],
	"taxi": ["Такси «Жёлтый»", "довезёт до метки", Color(1.0, 0.85, 0.1), "service"],
	"tow": ["Эвакуатор", "вытащит и поставит на колёса", Color(1.0, 0.6, 0.15), "service"],
	"bank": ["Банк «Сан-Мирадо Траст»", "счёт, карты, кредиты", Color(0.35, 0.9, 0.55), "service"],
	"realtor": ["Агентство «Новый дом»", "покупка и аренда жилья", Color(0.75, 0.85, 0.95), "service"],
	"sal": ["Сэл", "подержанные авто", Color(0.85, 0.75, 0.5), "service"],
	"jobs": ["Биржа труда", "заказы на работу", Color(0.6, 0.85, 1.0), "service"],
	"biz": ["Управляющий", "ваши предприятия", Color(0.8, 0.65, 1.0), "service"],
	"air": ["Авиакассы", "билеты, рейсы, задержки", Color(0.4, 0.75, 1.0), "service"],
	"city": ["Мэрия Сан-Мирадо", "штрафы и новости", Color(0.7, 0.75, 0.8), "service"],
}
const ORDER := ["ray", "nina", "mia", "artem", "leo", "vera", "emergency", "police", "mechanic", "taxi", "tow", "bank", "realtor", "sal", "jobs", "biz", "air", "city"]
const FRIENDS := ["mia", "artem", "leo", "vera"]

static func st() -> Dictionary:
	return Game.life["phone"]

static func name_of(who: String) -> String:
	return String(CONTACTS[who][0]) if CONTACTS.has(who) else who

static func color_of(who: String) -> Color:
	return CONTACTS[who][2] if CONTACTS.has(who) else Color(0.7, 0.72, 0.78)

static func kind_of(who: String) -> String:
	return String(CONTACTS[who][3]) if CONTACTS.has(who) else "other"

# ------------------------------------------------------------------ messages
static func thread(who: String) -> Array:
	var th: Dictionary = st()["threads"]
	if not th.has(who):
		th[who] = []
	return th[who]

static func unread(who := "") -> int:
	var u: Dictionary = st()["unread"]
	if who != "":
		return int(u.get(who, 0))
	var t := 0
	for k in u.keys():
		t += int(u[k])
	return t

## a message to the player. opts: answers he can give, [[text, id], ...]; the id goes to Life.reply()
static func message(who: String, text: String, urgent := false, opts: Array = [], data := {}) -> void:
	var m := {"me": false, "t": text, "d": Game.day, "h": Game.time_hours}
	if not opts.is_empty():
		m["opts"] = opts
		m["data"] = data
	var th := thread(who)
	th.append(m)
	while th.size() > 24:
		th.pop_front()
	var u: Dictionary = st()["unread"]
	u[who] = int(u.get(who, 0)) + 1
	Game.phone_event.emit("msg", who, text, urgent)

static func answer(who: String, text: String) -> void:
	thread(who).append({"me": true, "t": text, "d": Game.day, "h": Game.time_hours})

static func read_thread(who: String) -> void:
	(st()["unread"] as Dictionary).erase(who)
	Game.phone_event.emit("read", who, "", false)

## answers of an older message are no longer possible once it has been answered
static func close_options(m: Dictionary) -> void:
	m.erase("opts")

# ------------------------------------------------------------------ notifications
static func note(app: String, text: String, quiet := false) -> void:
	var n: Array = st()["notes"]
	n.push_front({"app": app, "t": text, "d": Game.day, "h": Game.time_hours, "new": true})
	if n.size() > 40:
		n.resize(40)
	Game.phone_event.emit("note", app, text, not quiet)

static func new_notes() -> int:
	var c := 0
	for n in st()["notes"]:
		c += int(bool(n.get("new", false)))
	return c

static func read_notes() -> void:
	for n in st()["notes"]:
		n["new"] = false

# ------------------------------------------------------------------ calls and friends
static func log_call(who: String, dir: String) -> void:
	var c: Array = st()["calls"]
	c.push_front({"who": who, "dir": dir, "d": Game.day, "h": Game.time_hours})
	if c.size() > 25:
		c.resize(25)

static func friendship(who: String) -> int:
	return clampi(int((st()["friends"] as Dictionary).get(who, 20)), 0, 100)

static func befriend(who: String, d: int) -> void:
	(st()["friends"] as Dictionary)[who] = clampi(friendship(who) + d, 0, 100)

static func time_text(h: float) -> String:
	return "%02d:%02d" % [int(h) % 24, int((h - floorf(h)) * 60.0)]

static func when_text(d: int, h: float) -> String:
	return time_text(h) if d == Game.day else ("вчера " + time_text(h) if d == Game.day - 1 else "день %d, %s" % [d, time_text(h)])
