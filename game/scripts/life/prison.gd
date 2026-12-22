class_name Prison
extends Node
## Prison after an arrest with three stars or more (or for giving oneself up): the term runs with the game time,
## and passes sooner by sleeping, working in the laundry, or bail.

var world: GameWorld
var poi := {}
var _abs := -1.0
var _entering := false
var held := false             # sits in the cell now (the term may run out while he sleeps)

func setup(w: GameWorld) -> void:
	world = w

func _door() -> Dictionary:
	for p in world.gen.pois:
		if String(p["type"]) == "police" and String(p["id"]) == "police_castillo":
			return p
	for p in world.gen.pois:
		if String(p["type"]) == "police":
			return p
	return {"pos": Vector3(-1500, 5, 300), "yaw": 0.0}

func active() -> bool:
	return Law.jailed()

## the sentence; the caller has faded the screen to black
func lock_up(stars: int, gave_up: bool) -> void:
	var h := Law.term(stars) * (0.6 if gave_up else 1.0)
	Law.st()["jail_h"] = h
	Law.add_record("Арест при розыске %d ★, срок %d ч%s" % [stars, ceili(h), " (явка с повинной)" if gave_up else ""])
	Progress.add_rep(-4 if not gave_up else 0)
	enter()

func enter() -> void:
	var d := _door()
	poi = {"id": "prison", "type": "prison", "name": "Тюрьма Сан-Мирадо", "pos": d["pos"], "yaw": d["yaw"], "face": d.get("face", Vector2(0, 1))}
	_abs = Game.day * 24.0 + Game.time_hours
	_entering = true
	held = true
	await world.interactions.enter_as(poi, "prison", true)
	_entering = false
	if is_instance_valid(world):
		world.hud.notify("Срок: %d ч. Спите, работайте или внесите залог $%s." % [ceili(float(Law.st()["jail_h"])), Life.fmt(price())], 7.0, Color(0.7, 0.85, 1.0))

func price() -> int:
	return int(Law.bail() * (0.5 if Progress.has_perk("crime") else 1.0))

func _process(_delta: float) -> void:
	if world == null or not world.ready_done or not held or _entering or world.respawning:
		return
	var now := Game.day * 24.0 + Game.time_hours
	if _abs < 0.0:
		_abs = now
	var passed := now - _abs
	_abs = now
	if passed > 0.0:
		Law.st()["jail_h"] = maxf(0.0, float(Law.st()["jail_h"]) - passed)
	var here: Variant = world.interactions.inside
	if here == null or String((here as Dictionary)["type"]) != "prison":
		Law.st()["jail_h"] = 0.0       # (taken out by a cheat)
		_abs = -1.0
		held = false
		world.hud.set_objective("")
		return
	if float(Law.st()["jail_h"]) <= 0.0 and not world.interactions.busy():
		release("Срок отбыт. Вы свободны!")
	else:
		world.hud.set_objective("Заключение: осталось %d ч" % ceili(float(Law.st()["jail_h"])))

func release(text: String) -> void:
	Law.st()["jail_h"] = 0.0
	_abs = -1.0
	held = false
	world.hud.set_objective("")
	world.hud.notify(text, 5.0, Color(0.6, 1.0, 0.7))
	Progress.count("served")
	await world.interactions.leave_interior()

func _pass(hours: float, note: String) -> bool:
	if world.interactions.busy() or not active():
		return false
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.5)
	Game.skip_hours(hours)
	await world.hud.fade(0.0, 0.5)
	world.interactions.set_busy(false)
	if note != "":
		world.hud.notify(note, 4.0)
	return true

func sleep() -> void:
	var to_morning := fposmod(7.0 - Game.time_hours, 24.0)
	if to_morning < 2.0:
		to_morning = 8.0
	if await _pass(minf(to_morning, float(Law.st()["jail_h"])), "Вы поспали."):
		Game.set_health(minf(Game.max_health, Game.health + 40.0), Game.armor)

## four hours at the machines count twice and pay a little
func work() -> void:
	if await _pass(minf(4.0, float(Law.st()["jail_h"])), "Смена в прачечной: +$60, срок меньше ещё на 4 ч."):
		Law.st()["jail_h"] = maxf(0.0, float(Law.st()["jail_h"]) - 4.0)
		Bank.credit(60, "Работа в заключении")
		Progress.train("craft", 0.1)

func train() -> void:
	world.player.play_emote("punch", 1.0)
	if await _pass(minf(2.0, float(Law.st()["jail_h"])), "Два часа у турника: сила и выносливость растут."):
		Progress.train("strength", 0.25)
		Progress.train("stamina", 0.2)

func window() -> void:
	var cost := price()
	world.hud.open_menu("Окно дежурного", [
		{"text": "Осталось %d ч. Судимостей: %d." % [ceili(float(Law.st()["jail_h"])), (Law.st()["record"] as Array).size()], "disabled": true, "act": func() -> void: pass},
		{"text": "Внести залог и выйти", "price": cost, "act": func() -> void:
			if Game.spend(cost, "Залог"):
				world.hud.close_menu()
				release("Залог внесён. Вы свободны.")},
		{"text": "Обратно", "act": func() -> void: world.hud.close_menu()}])
