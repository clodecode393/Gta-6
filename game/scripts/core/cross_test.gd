extends "res://scripts/core/net_test.gd"
## A telephone and a computer in one shared world, each a game of its own on its own device:
##   --autotest=x_pc      the computer: starts the server on port 25999, makes the group, waits for the telephone
##   --autotest=x_phone   the telephone: finds the friend, comes into his world, loses the network in between
## Run by tools/android_test.sh (Android emulator + the Linux game on the machine around it) or as two games on one computer.

const PORT := 25999
const PLACE := Vector3(40, 0, 60)

func _ready() -> void:
	main = get_parent()
	mode = main.autotest
	await get_tree().process_frame
	dir = OS.get_user_data_dir() + "/cross"
	port = PORT
	Settings.data["show_fps"] = false
	await call("_" + mode)
	_kill()
	print("==== CROSS RESULTS ====")
	var fails := 0
	for r in results:
		if not r[1]:
			print("FAIL %s  %s" % [r[0], r[2]])
			fails += 1
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()

func _said(what: String) -> bool:
	return Net.world != null and str(Net.world.hud.texts()).contains(what)

func _come(gid: String, look: Dictionary, shirt: String) -> bool:
	NetProgress.open(gid)
	Game.reset_new_game(look, {"shirt_color": shirt, "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.money = 200000
	NetProgress.close()
	var r := await Net.enter(gid)
	if r.has("err"):
		print("  enter: ", r)
		return false
	NetProgress.open(gid)
	main._net_start(r)
	await _till(func() -> bool: return Net.world != null and Net.world.ready_done and not is_instance_valid(main.loading), 400.0)
	w = main.world
	pl = w.player if w != null else null
	return Net.world != null

func _stand(side: float) -> Vector3:
	var at := w.gen.nearest_road_point(PLACE)[2] as Vector3
	w.teleport(at + Vector3(side, 0.5, 0), 0.0)
	return at

# ================================================================== the computer
func _x_pc() -> void:
	await _serve()
	print("PC server ", addr)
	Net._file = dir + "/pc.dat"
	Net.use_server("127.0.0.1:%d" % PORT)
	await _till(func() -> bool: return Net.state == Net.ONLINE and not Net.server.is_empty(), 20.0)
	# somebody has played at the computer: his saved game lies in the account
	var r: Dictionary = await Net.register("Igrok_Oba", PW, PW, true)
	_check("account", r.has("me"), _err(r))
	var keep := Settings.saves_dir
	_save_as(dir + "/pc_saves", 1, 9, 4321)
	await NetCloud.sync()
	_check("save_in_the_account", int(NetCloud.list.get("1", {}).get("day", 0)) == 9, str(NetCloud.list))
	Settings.saves_dir = keep
	await Net.logout()
	r = await Net.register("Kompyuter", PW, PW, true)
	r = await Net.ask("g_create", {"name": "Телефон и компьютер", "max": 4, "opts": {"pvp": false}})
	var gid := String(r["g"]["id"])
	_check("in_the_world", await _come(gid, {"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, "b3261e"), "")
	var n: NetWorld = Net.world
	_stand(-3.0)
	print("PC READY")
	# a friend asks, he is answered and invited
	var who := ""
	var t0 := Time.get_ticks_msec()
	while who == "" and Time.get_ticks_msec() - t0 < 900000:
		await _wait(1.0)
		var f: Dictionary = await Net.ask("friends")
		for q: Dictionary in f.get("req_in", f.get("in", [])):
			who = String(q["id"])
	_check("friend_request_arrives", who != "", "")
	await Net.ask("answer", {"id": who, "yes": true})
	r = await Net.ask("g_invite", {"g": gid, "id": who, "mins": 60})
	_check("invited", not r.has("err"), _err(r))
	_check("sees_the_phone", await _till(func() -> bool: return n.puppets.size() == 1, 600.0), "")
	_check("hears_the_phone", await _till(func() -> bool: return _said("Привет с телефона"), 300.0), str(n.hud.texts()))
	await Net.ask("w_chat", {"text": "Привет с компьютера"})
	if n.puppets.size() == 1:
		var p: NetPuppet = n.puppets.values()[0]
		await _till(func() -> bool: return p.visible and p.global_position.distance_to(pl.global_position) < 9.0, 60.0)
		_check("phone_beside_me", p.global_position.distance_to(pl.global_position) < 9.0, "%.1f m" % p.global_position.distance_to(pl.global_position))
		await _till(func() -> bool: return _said("Иду"), 120.0)
		var from := p.global_position
		var far := {"d": 0.0}
		await _till(func() -> bool:
			far["d"] = maxf(far["d"], p.global_position.distance_to(from))
			return far["d"] > 3.0, 60.0)
		_check("phone_walks_here_too", far["d"] > 3.0, "%.1f m" % far["d"])
	# the telephone loses the network and comes back
	_check("phone_was_away_and_is_back", await _till(func() -> bool: return _said("Снова тут"), 900.0), str(n.hud.texts()))
	_check("what_he_wrote_meanwhile", _said("Написано без связи"), str(n.hud.texts()))
	await Net.ask("w_chat", {"text": "Вижу тебя"})
	await _till(func() -> bool: return n.puppets.is_empty(), 400.0)
	_check("phone_left", n.puppets.is_empty(), "")
	await _wait(120.0 if OS.get_environment("CROSS_FAST") == "" else 15.0)      # (it still fetches the saved game)
	await main.return_to_menu()

# ================================================================== the telephone
func _want(what: String) -> void:
	print("WANT " + what)

func _x_phone() -> void:
	var at := "10.0.2.2:%d" % PORT if OS.get_name() == "Android" else "127.0.0.1:%d" % PORT
	print("LINE device %s %s, mobile %s" % [OS.get_name(), OS.get_model_name(), Device.mobile()])
	DirAccess.make_dir_recursive_absolute(dir)
	Net._file = dir + "/phone.dat"
	Net.use_server(at)
	_check("server_found", await _till(func() -> bool: return Net.state == Net.ONLINE and not Net.server.is_empty(), 60.0), "%s %s" % [Net.state, Net.why])
	var r: Dictionary = await Net.register("Telefon", PW, PW, true)
	_check("registered", r.has("me"), _err(r))
	# the one at the computer is there when his world is
	var pc := ""
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000 and pc == "":
		r = await Net.ask("add", {"who": "Kompyuter"})
		if not r.has("err"):
			pc = "Kompyuter"
		else:
			await _wait(3.0)
	_check("friend_asked", pc != "", _err(r))
	var gid := ""
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000 and gid == "":
		r = await Net.ask("g_invites")
		for q: Dictionary in r.get("in", []):
			gid = String(q["g"])
		await _wait(1.0)
	await Net.refresh_friends()
	r = await Net.ask("friends")
	_check("friends_now", (r.get("friends", []) as Array).size() == 1, str(r).substr(0, 120))
	_check("invitation", gid != "", str(r).substr(0, 120))
	_check("in_the_world", await _come(gid, {"body": "f", "skin": "e8b896", "hair": "long", "hair_color": "3d2412"}, "2255dd"), "")
	var n: NetWorld = Net.world
	if n == null:
		return
	_check("sees_the_computer", await _till(func() -> bool: return n.puppets.size() == 1, 30.0), "")
	_stand(3.0)
	var p: NetPuppet = n.puppets.values()[0]
	await _till(func() -> bool: return p.visible and p.global_position.distance_to(pl.global_position) < 9.0, 60.0)
	await _wait(1.0)
	_check("beside_me", p.visible and p.global_position.distance_to(pl.global_position) < 9.0 and p.pname == "Kompyuter", "%s %.1f m" % [p.pname, p.global_position.distance_to(pl.global_position)])
	_check("his_clothes", p.body.look["shirt"].to_html(false) == "b3261e", "")
	await Net.ask("w_chat", {"text": "Привет с телефона"})
	_check("chat", await _till(func() -> bool: return _said("Привет с компьютера"), 60.0), str(n.hud.texts()))
	pl.yaw = atan2(pl.global_position.x - p.global_position.x, pl.global_position.z - p.global_position.z)
	await _wait(1.0)
	print("SHOT x_together")
	if OS.get_environment("AUTOTEST_SHOTS") != "":
		await _shot("x_together")
	await _wait(3.0)
	await Net.ask("w_chat", {"text": "Иду"})
	var from := pl.global_position
	pl.yaw = 0.0
	Input.action_press("move_forward")
	await _till(func() -> bool: return pl.global_position.distance_to(from) > 5.0, 60.0)
	Input.action_release("move_forward")
	_check("walks", pl.global_position.distance_to(from) > 5.0, "")
	await _wait(3.0)
	# the network goes and comes back
	_want("netoff")
	if OS.get_name() != "Android":
		Net._ws = null
		Net._failed("net")
		Net._wait = 6.0
	_check("notices_the_loss", await _till(func() -> bool: return Net.state != Net.ONLINE, 300.0), str(Net.state))
	var late := {"r": {}}
	(func() -> void: late["r"] = await Net.ask("w_chat", {"text": "Написано без связи"}, 120.0)).call()
	_check("still_plays", is_instance_valid(main.world) and main.world.player == pl and Net.in_session(), "")
	_want("neton")
	_check("back_by_itself", await _till(func() -> bool: return Net.state == Net.ONLINE and Net.logged_in() and Net.in_session(), 300.0), "%s %s" % [Net.state, Net.why])
	_check("sees_him_again", await _till(func() -> bool: return Net.world != null and Net.world.puppets.size() == 1, 60.0), "")
	_check("said_without_a_connection", await _till(func() -> bool: return not late["r"].is_empty(), 30.0) and not late["r"].has("err"), str(late))
	r = await Net.ask("w_chat", {"text": "Снова тут"})
	_check("chat_after_it", await _till(func() -> bool: return _said("Вижу тебя"), 60.0), str(r))
	var gold := Game.money
	await main.return_to_menu()
	_check("left_the_world", not Net.in_session() and gold > 0, "")
	# the account of the one who has played at the computer: his saved game is here now
	await Net.logout()
	var keep := Settings.saves_dir
	Settings.saves_dir = dir + "/phone_saves"
	DirAccess.make_dir_recursive_absolute(Settings.saves_dir)
	r = await Net.login("Igrok_Oba", PW, true)
	_check("same_account", r.has("me"), _err(r))
	await NetCloud.sync()
	var d := NetCloud.read(1)
	_check("saved_game_of_the_computer", int(d.get("day", 0)) == 9 and int(d.get("money", 0)) == 4321, str(d).substr(0, 100))
	Settings.saves_dir = keep
	Net.stop()
