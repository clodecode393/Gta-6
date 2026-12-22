class_name IsleData
extends RefCounted
## What the player found and owns on the archipelago (Game.life["isles"]).

static func st() -> Dictionary:
	return Game.life["isles"]

## the boxes left behind on the uninhabited island
static func found(key: String) -> bool:
	return (st()["found"] as Array).has(key)

const CACHES := {"village1": [2400, "Жестянка с деньгами и письмо без адреса"], "village4": [3100, "Старинные монеты"], "village7": [1800, "Охотничий нож и свёрток банкнот"],
	"radar": [5200, "Сейф радиста: шифры, фляга и деньги"], "wreck": [6400, "Судовая касса «Ржавого кита»"], "bunker": [8800, "Золотой слиток в ящике с пайками"], "bunker2": [4500, "Папка «Туман» и пачка валюты"]}

static func open_cache(world: GameWorld, key: String) -> void:
	if found(key):
		return
	(st()["found"] as Array).append(key)
	var c: Array = CACHES[key]
	Game.add_money(int(c[0]), "Находка на острове Туманов")
	Progress.add_xp(60)
	Audio.play("cash", -4.0)
	var n := (st()["found"] as Array).size()
	world.hud.notify("%s: $%s. Найдено тайников: %d из %d" % [tr_(String(c[1])), Life.fmt(int(c[0])), n, CACHES.size()], 5.0)

static func tr_(s: String) -> String:
	return TranslationServer.translate(s)
