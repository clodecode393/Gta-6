class_name NetProto
extends RefCounted
## What the game and the server have to agree about. Three things have versions of their own:
##   ACCOUNT  the commands of accounts, friends and groups: only ever extended, so every version of the game can log in
##   SESSION  the packets of the shared world: both sides must have the same number
##   data()   the content (vehicles, map) as a short hash: the same cars and streets for everybody in a group

const ACCOUNT := 1
const SESSION := 1
const PORT := 24690
const CERT_NAME := "sanmirado"

const ROLES := ["watcher", "member", "mod", "admin", "owner"]
const ROLE_NAMES := {"owner": "Владелец", "admin": "Администратор", "mod": "Модератор", "member": "Участник", "watcher": "Наблюдатель"}
const ACCESS := ["open", "code", "invite"]
const ACCESS_NAMES := {"open": "Открытая", "code": "По коду", "invite": "Только по приглашению"}
const MODES := ["free", "race", "build", "coop", "battle"]
const MODE_NAMES := {"free": "Свободная игра", "race": "Гонки", "build": "Строительство", "coop": "Общий бизнес", "battle": "Сражения"}
const REGIONS := ["any", "eu", "ru", "na", "sa", "as"]
const REGION_NAMES := {"any": "Любой", "eu": "Европа", "ru": "Восточная Европа", "na": "Северная Америка", "sa": "Южная Америка", "as": "Азия"}
const SIZES := [2, 4, 8, 16, 32]
const STATUSES := ["online", "away", "dnd", "hidden"]
const STATUS_NAMES := {"online": "Онлайн", "away": "Отошёл", "dnd": "Не беспокоить", "hidden": "Невидимка", "offline": "Офлайн", "game": "В игре", "group": "В группе"}
const LIKES := {"drive": "Гонки", "build": "Строительство", "biz": "Бизнес", "fly": "Полёты", "sea": "Море", "jobs": "Работы", "story": "Миссии", "tour": "Путешествия"}

## what each role may do (the server decides by this table, the game only hides the buttons)
const RIGHTS := {
	"chat": 1, "build": 1, "drive": 1, "invite": 3, "kick": 2, "ban": 3, "roles": 3, "edit": 3, "code": 3, "world": 3, "biz": 3,
	"access": 4, "owner": 4, "close": 4, "restore": 4}

## the server answers with a code, the player reads this
const ERRORS := {
	"net": "Нет связи с сервером", "timeout": "Сервер не ответил", "busy": "Сервер занят, попробуйте через минуту",
	"auth": "Сначала войдите в аккаунт", "bad": "Запрос отклонён", "slow": "Слишком часто. Подождите немного",
	"empty": "Заполните все поля", "name_short": "Никнейм: от 3 до 20 букв, цифр, точек, дефисов или подчёркиваний",
	"name_bad": "Такой никнейм нельзя использовать", "name_taken": "Этот никнейм уже используется. Выберите другой",
	"pw_short": "Пароль слишком короткий: нужно не меньше 8 символов", "pw_weak": "Пароль слишком простой: добавьте буквы и цифры, не повторяйте никнейм",
	"pw_same": "Пароли не совпадают. Проверьте введённые данные", "login": "Неверный никнейм или пароль",
	"locked": "Слишком много неудачных попыток. Вход временно закрыт", "token": "Сеанс закончился, войдите снова",
	"recovery": "Код восстановления не подходит", "rename_wait": "Никнейм можно менять раз в 7 дней",
	"no_player": "Игрок не найден", "self": "Это вы сами", "friends_already": "Вы уже друзья", "req_already": "Заявка уже отправлена",
	"no_requests": "Игрок не принимает заявки в друзья", "blocked": "Игрок ограничил общение с вами", "no_dm": "Игрок не принимает личные сообщения",
	"not_friend": "Этого игрока нет в друзьях", "no_group": "Группа закрыта или не существует", "full": "В группе нет свободных мест",
	"code": "Неверный код группы", "code_wait": "Слишком много неверных кодов. Подождите 10 минут", "need_code": "Для входа нужен код группы",
	"need_invite": "В эту группу можно войти только по приглашению", "banned": "Вам закрыт вход в эту группу",
	"version": "Невозможно подключиться к группе. У вас разные версии SanMirado. Для совместной игры установите одинаковую версию",
	"rights": "Для этого не хватает прав в группе", "closed_join": "Группа сейчас не принимает новых игроков",
	"invited": "Игрок уже приглашён", "no_invites": "Игрок не принимает приглашения", "invite_old": "Приглашение больше не действует",
	"many_groups": "Слишком много групп: закройте одну из старых", "not_in": "Вы не в этой группе", "owner_leave": "Сначала передайте группу другому игроку",
	"limit": "Достигнут предел", "money": "В общей кассе не хватает денег", "far": "Слишком далеко", "taken": "Место занято",
	"elsewhere": "Вы вошли в эту группу с другого устройства", "kicked": "Вас удалили из группы", "closed": "Группа закрыта владельцем",
	"old_server": "Сервер старее этой версии игры: его нужно обновить", "old_client": "Игра старее сервера: обновите SanMirado",
	"cert": "Сертификат сервера изменился: это не тот сервер, к которому вы подключались раньше", "stopping": "Сервер выключается"}

static func text(code: String) -> String:
	return String(ERRORS.get(code, "Ошибка сервера")) if code != "" else ""

static func may(role: String, what: String) -> bool:
	return ROLES.find(role) >= int(RIGHTS.get(what, 9))

static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "0"))

static var _data := ""

## the content every player of a group must have
static func data() -> String:
	if _data == "":
		var ids: Array = VehicleCatalog.base_ids()
		ids.sort()
		_data = ("%s|%d|%d|%s" % ["1", WorldGen.VERSION, Isles.VERSION, ",".join(PackedStringArray(ids))]).sha256_text().substr(0, 12)
	return _data

static func mine() -> Dictionary:
	return {"game": version(), "net": SESSION, "data": data(), "mods": ""}

## "" if both can play together, else what differs
static func differs(a: Dictionary, b: Dictionary) -> String:
	for k: String in ["game", "net", "data", "mods"]:
		if str(a.get(k, "")) != str(b.get(k, "")):
			return k
	return ""

const DIFF_NAMES := {"game": "разные версии игры", "net": "разный сетевой протокол", "data": "разные игровые данные", "mods": "разные модификации"}

## what is counted by the server for the profile: id: [name, text, statistic, goal]
const ACH := {"first": ["Первая встреча", "Войдите в общий мир", "sessions", 1], "host": ["Хозяин", "Создайте свою группу", "made", 1],
	"crowd": ["Своя компания", "Подружитесь с пятью игроками", "friends", 5], "often": ["Свой человек", "Сыграйте 25 раз", "sessions", 25],
	"hours": ["Десять часов вместе", "Проведите в общих мирах 10 часов", "secs", 36000], "km": ["Дальние поездки", "Проедьте вместе 100 км", "km", 100],
	"win": ["Быстрее всех", "Выиграйте гонку против игроков", "wins", 1], "winner": ["Чемпион улиц", "Выиграйте 20 гонок", "wins", 20],
	"builder": ["Архитектор", "Поставьте 50 построек в общих мирах", "built", 50], "team": ["Командная работа", "Выполните 10 общих заданий", "tasks", 10]}

# ------------------------------------------------------------------ names and passwords
static func name_error(n: String) -> String:
	if n.strip_edges() == "":
		return "empty"
	if n.length() < 3 or n.length() > 20:
		return "name_short"
	for ch in n:
		if not (ch.to_lower() != ch.to_upper() or ch.is_valid_int() or ch in "._-"):
			return "name_short"
	return "name_bad" if NetFilter.bad(n) or n.to_lower() in ["admin", "system", "server", "sanmirado", "админ", "сервер", "система"] else ""

static func password_error(p: String, n: String) -> String:
	if p == "":
		return "empty"
	if p.length() < 8:
		return "pw_short"
	var kinds := [false, false]
	var seen := {}
	for ch in p:
		seen[ch] = true
		kinds[0] = kinds[0] or not ch.is_valid_int()
		kinds[1] = kinds[1] or ch.is_valid_int() or ch.to_lower() == ch.to_upper()
	if p.length() > 200 or seen.size() < 5 or not kinds[0] or not kinds[1] or p.to_lower() == n.to_lower() \
			or p.to_lower() in ["password1", "qwerty123", "12345678a", "пароль123", "qwerty12345", "1q2w3e4r", "1q2w3e4r5t"]:
		return "pw_weak"
	return ""

# ------------------------------------------------------------------ packets of the shared world
const P_STATE := 1       # player → server: where I am
const P_WORLD := 2       # server → player: where the others are
const P_PING := 3
const P_FX := 4         # a shot, a blow or a blast: {gun, where}
const HZ := 15.0
const NEAR := 420.0      # everything 15 times a second up to here; farther away once a second (the map)

const F_DRIVE := 1       # at the wheel of a shared vehicle
const F_SIT := 2         # a passenger of it
const F_AIM := 4
const F_JUMPED := 8      # was put somewhere else on purpose (taxi, hospital, metro): no gliding across the city
const F_HIDDEN := 16     # indoors, in a train or a plane cabin
const F_DEAD := 32

const V_LIGHT := 1
const V_SIREN := 2
const V_HORN := 4
const V_BRAKE := 8
const V_LEFT := 16
const V_RIGHT := 32

const ANIMS := ["idle", "walk", "run", "sprint", "crouch", "crouch_walk", "jump", "fall", "swim", "swim_idle", "sit", "sit_ground", "drive", "ride",
	"phone", "talk", "cower", "hands_up", "lift", "work", "mop", "punch", "aim", "aim_walk", "dead", "dance", "wave", "hit", "eat", "lean",
	"drive_low", "drive_lie", "lie", "sunbathe"]
const GUNS := ["fists", "bat", "pistol", "smg", "shotgun", "rifle", "knife", "revolver", "lmg", "sniper", "minigun", "rpg", "glauncher",
	"grenade", "molotov", "smoke", "flash", "c4", "mine"]

## one player: {flags, pos, yaw, anim, aspd, gun, hp} and, with F_DRIVE, {vid, q, vel, steer, vf, thr}
static func pack(b: StreamPeerBuffer, s: Dictionary) -> void:
	var fl := int(s["flags"])
	b.put_u8(fl)
	var p: Vector3 = s["pos"]
	b.put_float(p.x); b.put_float(p.y); b.put_float(p.z)
	b.put_16(int(wrapf(float(s["yaw"]), -PI, PI) * 10000.0))
	b.put_u8(int(s["anim"]))
	b.put_8(clampi(int(float(s["aspd"]) * 32.0), -127, 127))
	b.put_u8(int(s["gun"]))
	b.put_u8(clampi(int(s["hp"]), 0, 255))
	if fl & (F_DRIVE | F_SIT):
		b.put_u32(int(s["vid"]))
	if fl & F_DRIVE:
		var q: Quaternion = s["q"]
		for c: float in [q.x, q.y, q.z, q.w]:
			b.put_16(int(clampf(c, -1.0, 1.0) * 32000.0))
		var v: Vector3 = s["vel"]
		for c2: float in [v.x, v.y, v.z]:
			b.put_16(int(clampf(c2, -320.0, 320.0) * 100.0))
		b.put_8(int(clampf(float(s["steer"]), -1.0, 1.0) * 100.0))
		b.put_u8(int(s["vf"]))
		b.put_u8(int(clampf(float(s["thr"]), 0.0, 1.0) * 100.0))

## {} for a packet that is too short or holds nonsense
static func unpack(b: StreamPeerBuffer) -> Dictionary:
	if b.get_available_bytes() < 19:
		return {}
	var s := {"flags": b.get_u8()}
	s["pos"] = Vector3(b.get_float(), b.get_float(), b.get_float())
	s["yaw"] = b.get_16() / 10000.0
	s["anim"] = b.get_u8()
	s["aspd"] = b.get_8() / 32.0
	s["gun"] = b.get_u8()
	s["hp"] = b.get_u8()
	var fl := int(s["flags"])
	if fl & (F_DRIVE | F_SIT):
		if b.get_available_bytes() < 4:
			return {}
		s["vid"] = b.get_u32()
	if fl & F_DRIVE:
		if b.get_available_bytes() < 17:
			return {}
		var q := Quaternion(b.get_16() / 32000.0, b.get_16() / 32000.0, b.get_16() / 32000.0, b.get_16() / 32000.0)
		s["q"] = q.normalized() if q.length_squared() > 0.2 else Quaternion.IDENTITY
		s["vel"] = Vector3(b.get_16(), b.get_16(), b.get_16()) / 100.0
		s["steer"] = b.get_8() / 100.0
		s["vf"] = b.get_u8()
		s["thr"] = b.get_u8() / 100.0
	return s

static func sane(s: Dictionary) -> bool:
	if s.is_empty():
		return false
	var p: Vector3 = s["pos"]
	return p.is_finite() and absf(p.x) < 60000.0 and absf(p.z) < 60000.0 and p.y > -400.0 and p.y < 20000.0 \
		and int(s["anim"]) < ANIMS.size() and int(s["gun"]) < GUNS.size()

# ------------------------------------------------------------------ what can be put up in a shared world
## id: [name, price from the common purse, half size, kind of business (income a minute per level)]
const BUILD := {
	"cone": ["Конус", 50, 0.3], "barrier": ["Барьер", 150, 1.2], "ramp": ["Трамплин", 1200, 3.0], "bigramp": ["Большой трамплин", 4000, 6.0],
	"lamp": ["Фонарь", 400, 0.4], "bench": ["Скамейка", 300, 1.0], "tent": ["Шатёр", 1500, 2.5], "flag": ["Флаг группы", 800, 0.4],
	"fire": ["Костёр", 200, 0.8], "crate": ["Ящик", 100, 0.6], "wall": ["Стена", 500, 2.0], "platform": ["Площадка", 2500, 4.0],
	"cafe": ["Кафе группы", 25000, 3.0, 90], "garage": ["Мастерская группы", 60000, 4.0, 240], "club": ["Клуб группы", 150000, 5.0, 650]}
const BUILD_MAX := 400
const BIZ_LEVELS := 5

static func income(kind: String, level: int) -> int:
	return int(float((BUILD[kind] as Array)[3]) * level * (1.0 + 0.15 * (level - 1))) if (BUILD[kind] as Array).size() > 3 else 0

static func upgrade_price(kind: String, level: int) -> int:
	return int(float((BUILD[kind] as Array)[1]) * 0.8 * level)
