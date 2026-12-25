class_name TouchControls
extends CanvasLayer
## Buttons, sticks and pedals on the screen of a phone or tablet. What is shown depends on what the player does: on foot,
## at the wheel, in the air, on the water. Every button plays an action of the game (the same as its key on a computer),
## so everything the game can do works by touch as well. Sizes and places are in millimetres from the corners of the part
## of the screen that nothing covers; the player can move and resize them (TouchEditor).

const CTX_NAMES := {"foot": "Пешком", "armed": "С оружием", "car": "Машина", "bike": "Мотоцикл", "bicycle": "Велосипед",
	"boat": "Лодка", "heli": "Вертолёт", "plane": "Самолёт", "ride": "Пассажир"}

## id: [action, picture, kind]. Kinds: hold - pressed as long as the finger is there; tap; toggle; stick; wheel; pedal; steer
const B := {
	"stick": ["", "", "stick"], "wheel": ["", "wheel", "wheel"],
	"jump": ["jump", "jump", "hold"], "run": ["sprint", "run", "toggle"], "crouch": ["crouch", "crouch", "hold"],
	"use": ["interact", "hand", "hold"], "hit": ["attack", "fist", "hold"], "fire": ["attack", "fire", "hold"], "aim": ["aim", "aim", "toggle"],
	"reload": ["reload", "reload", "hold"], "swap": ["weapon_next", "swap", "hold"], "car": ["enter_vehicle", "in", "hold"], "out": ["enter_vehicle", "out", "hold"],
	"left": ["move_left", "left", "steer"], "right": ["move_right", "right", "steer"],
	"gas": ["move_forward", "gas", "pedal"], "brake": ["move_back", "brake", "brake"], "back": ["move_back", "back", "pedal"],
	"hbrake": ["jump", "hand_brake", "hold"], "hop": ["jump", "jump", "hold"],
	"cam": ["camera_toggle", "cam", "hold"], "light": ["headlights", "light", "hold"], "horn": ["horn", "horn", "hold"], "behind": ["look_back", "look_back", "hold"],
	"radio": ["radio_next", "radio", "hold"], "lean_b": ["bike_lean_back", "lean_b", "hold"], "lean_f": ["bike_lean_fwd", "lean_f", "hold"],
	"roll_l": ["roll_left", "roll_l", "hold"], "roll_r": ["roll_right", "roll_r", "hold"],
	"up": ["sprint", "up", "hold"], "down": ["crouch", "down", "hold"], "gear": ["landing_gear", "gear", "hold"], "flaps": ["flaps", "flaps", "hold"],
	"fast": ["sprint", "run", "hold"], "stop": ["cancel_job", "stop", "hold"], "turn_l": ["roll_left", "roll_l", "hold"], "turn_r": ["reload", "roll_r", "hold"],
	"skip": ["jump", "skip", "hold"], "close": ["pause", "stop", "hold"], "manage": ["roll_left", "more", "hold"],
	"pause": ["pause", "pause", "hold"], "phone": ["phone", "phone", "hold"], "map": ["map", "map", "hold"], "more": ["", "more", "menu"],
	"ind_l": ["indicator_left", "left", "hold"], "ind_r": ["indicator_right", "right", "hold"], "save": ["quicksave", "save", "hold"],
	"mines": ["detonate", "bomb", "hold"], "route": ["gps_cancel", "route", "hold"], "chat": ["chat", "chat", "hold"], "group": ["group", "group", "hold"],
	"walk": ["walk", "walk", "toggle"], "hide": ["", "eye", "menu"],
}
## what the buttons of the «…» panel are called
const NAMES := {"cam": "Камера", "walk": "Шаг", "save": "Сохранить", "mines": "Взорвать C4", "route": "Убрать маршрут", "chat": "Чат", "group": "Группа", "hide": "Скрыть всё",
	"behind": "Взгляд назад", "light": "Фары", "horn": "Сигнал", "radio": "Радио", "ind_l": "Поворотник", "ind_r": "Поворотник", "stop": "Закончить работу", "swap": "Оружие"}

## [id, corner, x mm, y mm (from that corner to the middle), diameter mm]
const TOP := [["pause", "tr", 5.0, 5.0, 8.0], ["phone", "tr", 14.5, 5.0, 8.0], ["map", "tr", 24.0, 5.0, 8.0], ["more", "tr", 33.5, 5.0, 8.0]]
const WHEELS := [["gas", "br", 9.0, 12.0, 15.0], ["brake", "br", 25.5, 9.5, 12.5], ["hbrake", "br", 9.0, 29.0, 10.0], ["back", "br", 23.5, 23.5, 11.0],
	["out", "br", 7.5, 41.0, 9.0], ["use", "br", 38.5, 7.5, 9.0], ["cam", "br", 19.5, 35.0, 8.0]]
const LAY := {
	"foot": [["stick", "bl", 19.0, 18.0, 25.0], ["jump", "br", 9.0, 11.0, 12.0], ["run", "br", 23.0, 8.0, 10.0], ["use", "br", 21.5, 21.5, 11.0], ["crouch", "br", 7.5, 25.0, 9.0],
		["hit", "br", 35.5, 7.5, 9.0], ["car", "br", 9.0, 38.0, 11.0], ["swap", "br", 34.0, 19.0, 8.0]],
	"armed": [["stick", "bl", 19.0, 18.0, 25.0], ["fire", "br", 11.0, 14.0, 14.0], ["aim", "br", 27.0, 9.0, 10.5], ["jump", "br", 8.0, 30.0, 10.0], ["reload", "br", 23.0, 23.0, 9.0],
		["run", "br", 39.5, 7.5, 9.0], ["crouch", "br", 35.0, 19.5, 8.5], ["use", "br", 20.5, 35.0, 9.5], ["swap", "br", 33.0, 31.5, 8.0], ["car", "br", 8.0, 43.0, 10.0]],
	"car": WHEELS + [["light", "bl", 8.0, 30.0, 8.0], ["horn", "bl", 18.5, 30.0, 8.0]],
	"bike": WHEELS + [["lean_b", "bl", 8.0, 30.5, 9.0], ["lean_f", "bl", 19.5, 30.5, 9.0], ["roll_l", "bl", 31.0, 30.5, 8.5], ["roll_r", "bl", 42.0, 30.5, 8.5]],
	"bicycle": [["gas", "br", 9.0, 12.0, 15.0], ["brake", "br", 25.5, 9.5, 12.5], ["hop", "br", 9.0, 29.0, 11.0], ["back", "br", 23.5, 23.5, 11.0], ["out", "br", 7.5, 42.0, 9.0],
		["use", "br", 38.5, 7.5, 9.0], ["cam", "br", 20.5, 35.5, 8.0], ["lean_b", "bl", 8.0, 30.5, 9.0], ["lean_f", "bl", 19.5, 30.5, 9.0], ["roll_l", "bl", 31.0, 30.5, 8.5], ["roll_r", "bl", 42.0, 30.5, 8.5]],
	"boat": [["gas", "br", 9.0, 12.0, 15.0], ["brake", "br", 25.5, 9.5, 12.5], ["out", "br", 7.5, 29.0, 9.0], ["cam", "br", 20.0, 23.5, 8.0], ["use", "br", 38.5, 7.5, 9.0],
		["light", "bl", 8.0, 30.0, 8.0], ["horn", "bl", 18.5, 30.0, 8.0]],
	"heli": [["stick", "bl", 19.0, 18.0, 25.0], ["down", "br", 9.0, 9.0, 13.0], ["up", "br", 9.0, 24.5, 13.0], ["roll_l", "br", 34.5, 8.0, 10.0], ["roll_r", "br", 23.0, 8.0, 10.0],
		["cam", "br", 23.0, 20.0, 8.0], ["use", "br", 33.5, 20.0, 8.5], ["out", "br", 8.0, 38.5, 9.0]],
	"plane": [["stick", "bl", 19.0, 18.0, 25.0], ["down", "br", 9.0, 9.0, 13.0], ["up", "br", 9.0, 24.5, 13.0], ["roll_l", "br", 34.5, 8.0, 10.0], ["roll_r", "br", 23.0, 8.0, 10.0],
		["hbrake", "br", 22.5, 20.0, 9.0], ["gear", "br", 33.5, 20.0, 8.5], ["flaps", "br", 44.0, 20.0, 8.5], ["cam", "br", 21.0, 31.0, 8.0], ["use", "br", 45.5, 8.0, 8.5], ["out", "br", 8.0, 38.5, 9.0]],
	"ride": [["stick", "bl", 19.0, 18.0, 25.0], ["use", "br", 10.0, 12.0, 13.0], ["fast", "br", 25.0, 8.5, 10.0], ["cam", "br", 8.5, 27.0, 9.0], ["jump", "br", 23.0, 21.5, 9.5], ["crouch", "br", 36.5, 8.0, 9.0],
		["stop", "br", 20.5, 33.0, 8.0]],
	"seat": [["out", "br", 10.0, 12.0, 12.0], ["use", "br", 25.0, 9.0, 10.0], ["cam", "br", 9.0, 26.0, 9.0], ["horn", "bl", 9.0, 12.0, 9.0]],
	"hang": [["fast", "br", 25.0, 10.0, 13.0], ["jump", "br", 9.5, 12.0, 15.0], ["out", "br", 9.0, 30.0, 10.0]],
	"fun": [["stick", "bl", 19.0, 18.0, 25.0], ["use", "br", 12.0, 14.0, 17.0], ["stop", "br", 9.0, 32.0, 9.0]],
	"place": [["stick", "bl", 19.0, 18.0, 25.0], ["use", "br", 11.0, 13.0, 14.0], ["turn_l", "br", 38.0, 8.0, 10.0], ["turn_r", "br", 26.0, 8.0, 10.0], ["close", "br", 9.0, 30.0, 9.0], ["stop", "br", 9.0, 30.0, 9.0]],
	"cine": [["skip", "br", 10.0, 10.0, 12.0]],
	"none": [],
}
const STEER := {"buttons": [["left", "bl", 9.5, 12.5, 15.0], ["right", "bl", 27.0, 12.5, 15.0]], "wheel": [["wheel", "bl", 18.0, 16.0, 29.0]], "tilt": []}
const MORE := {
	"foot": ["cam", "walk", "save", "route", "mines", "stop"], "car": ["radio", "behind", "ind_l", "ind_r", "save", "route", "stop"], "bike": ["light", "horn", "radio", "behind", "save", "route", "stop"],
	"boat": ["radio", "behind", "save", "route", "stop"], "heli": ["behind", "light", "horn", "save", "route", "stop"], "ride": ["save", "route"]}

var world: GameWorld
var pad: Control
var pill: Label
var ctx := "none"
var all: Array = []                    # the controls on the screen now
var fingers := {}                      # finger -> {"c": control or null, "k": what it does, "from", "at"}
var more_open := false
var hidden_all := false                # everything hidden for a picture
var editing := false                   # the editor moves the buttons, the game does not hear them
var edit_ctx := ""
var _held := {}                        # action -> strength given by the analogue controls
var _sig := ""
var _look := Vector2.ZERO
var _t := 0.0
const HOLD := 0.4                     # s, how long the brake holds the car before it goes backwards
var _rev_t := -1.0                     # how long it has held it; below 0: the brake is not pressed
var _ease := {}                        # steering and pedals: how far they are pressed
var _wheel := 0.0
var tilt := 0.0

func _ready() -> void:
	layer = 11
	name = "TouchControls"
	process_mode = Node.PROCESS_MODE_ALWAYS       # (a pause has to hide the buttons)
	Touch.view = self
	if editing:
		ctx = edit_ctx
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.theme = UIStyle.theme()
	pad.draw.connect(_draw_pad)
	pad.resized.connect(relayout)
	add_child(pad)
	pill = UIStyle.label("", 21, Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.78)
	sb.border_color = UIStyle.ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	pill.add_theme_stylebox_override("normal", sb)
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false
	pad.add_child(pill)
	relayout()

func _exit_tree() -> void:
	drop_all()
	if Touch.view == self:
		Touch.view = null

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		drop_all()

# ------------------------------------------------------------------ what is needed now
func _free_hands() -> bool:
	var h := world.hud
	return h.visible and not h.menu_open() and not (h.cheat_window != null and h.cheat_window.cursor_mode)

func context() -> String:
	if editing:
		return edit_ctx
	var pl := world.player
	if pl == null or not _free_hands() or not Touch.on():
		return "none"
	if world.life != null and world.life.fun != null and world.life.fun.game != "":
		return "fun"
	if pl.cutscene:
		return "cine"
	if world.life != null and world.life.furnisher != null and world.life.furnisher.busy() or Net.world != null and Net.world.build != null and Net.world.build.placing != "":
		return "place"
	if world.railway != null and world.railway.hanging():
		return "hang"
	if Net.world != null and Net.world.ride != null:
		return "seat"
	if pl.ride != null or pl.train_car != null:
		return "ride"
	if not pl.input_enabled or pl.dead:
		return "none"
	var v := pl.vehicle
	if v != null:
		if v.kind == "bike":
			return "bicycle" if v.is_bicycle() else "bike"
		return v.kind if LAY.has(v.kind) else "car"
	return "armed" if pl.is_armed() else "foot"

func _shown(id: String) -> bool:
	if editing:
		return true
	var pl := world.player
	var v := pl.vehicle
	match id:
		"car": return pl.nearest_vehicle(4.0) != null or world.railway != null and not world.railway._surf_target().is_empty()
		"swap": return Game.weapons.size() > 1
		"roll_l", "roll_r": return ctx in ["heli", "plane"] or v != null and v.kind == "bike" and v.airborne()
		"hit": return not pl.swimming and not pl.hands_full
		"gear": return v != null and v.has_gear()
		"close": return world.life.furnisher.busy()
		"stop": return ctx == "fun" or (not world.life.furnisher.busy() if ctx == "place" else _on_shift())
		"mines": return world.projectiles != null and world.projectiles.c4_count() > 0
		"route": return world.hud.waypoint != Vector3.INF
		"chat", "group": return Net.world != null
	return true

func _on_shift() -> bool:
	return world.jobs != null and world.jobs.job != "" or world.life != null and world.life.fun != null and world.life.fun.contests != null and world.life.fun.contests.on != "" \
		or world.rescue != null and world.rescue.work != null and not world.rescue.work.duty.is_empty() or world.player.ride != null

## everything that decides what is on the screen, in one line of text: laid out anew when it changes
func _signature() -> String:
	var s := ctx
	if ctx != "none":
		for r: Array in _rows():
			s += "1" if _shown(r[0]) else "0"
	return s + ("m" if more_open else "") + ("h" if hidden_all else "")

func _rows() -> Array:
	var c := ctx
	var rows: Array = LAY.get(c, []).duplicate()
	if c in ["car", "bike", "bicycle", "boat"]:
		rows = STEER[String(Touch.cfg("steer"))] + rows
		if _rig():
			rows.append_array([["fire", "br", 38.0, 20.0, 11.0], ["reload", "br", 32.0, 32.0, 8.5]])
	if c != "none":
		if c != "cine" and c != "fun" and c != "place":
			rows.append_array(TOP)
		elif c == "fun":
			rows.append(TOP[0])
	return rows

## a fire engine, a crane, a sweeper: the vehicle works with more than its wheels
func _rig() -> bool:
	return not editing and world.player.vehicle != null and world.player.vehicle.rig != null

func relayout() -> void:
	if not is_inside_tree() or world == null and not editing:
		return
	var u := Device.mm()
	var safe := Device.safe()
	var size := float(Touch.cfg("size"))
	var spread := float(Touch.cfg("spread"))
	var own: Dictionary = Touch.cfg("layout")
	var tall := Device.portrait()
	# a small phone or a narrow window: everything shrinks a little instead of running into each other
	var fit := clampf(safe.size.x / u / (112.0 if not tall else 62.0), 0.6, 1.0) if not Device.tablet() else 1.15
	var was := all
	all = []
	for r: Array in _rows():
		var id := String(r[0])
		if not _shown(id):
			continue
		var key := ("p/" if tall else "") + _slot() + "/" + id
		var mine: Array = own.get(key, [0.0, 0.0, 1.0])
		var x := float(r[2])
		var y := float(r[3])
		if String(Touch.cfg("steer")) == "wheel" and id in ["light", "horn", "lean_b", "lean_f", "roll_l", "roll_r"] and String(r[1]) == "bl":
			y += 6.5              # (the wheel is taller than the two buttons)
		if tall and String(r[1]) == "br":
			if x > 28.0:                     # (no room beside the stick when the phone stands upright: one floor up)
				x -= 26.0
				y += 43.5
			y += 26.0
		elif tall and String(r[1]) == "bl" and x > 30.0:
			x -= 23.0
			y += 10.5
		var sx := 1.0 if String(r[1])[1] == "l" else -1.0
		var sy := 1.0 if String(r[1])[0] == "t" else -1.0
		var corner := Vector2(safe.position.x if sx > 0.0 else safe.end.x, safe.position.y if sy > 0.0 else safe.end.y)
		var k := fit * lerpf(1.0, size, 0.75) * (spread if String(r[1])[0] == "b" else 1.0)
		var d := float(r[4]) * u * fit * size * float(mine[2])
		var at := corner + Vector2(x * sx, y * sy) * u * k + Vector2(float(mine[0]), float(mine[1])) * u
		at = at.clamp(safe.position + Vector2(d, d) * 0.45, (safe.end - Vector2(d, d) * 0.45).max(safe.position + Vector2(d, d) * 0.45))
		var def: Array = B[id]
		all.append({"id": id, "act": def[0], "pic": def[1], "kind": def[2], "at": at, "r": d * 0.5, "key": key, "down": false, "lit": false})
	if more_open and not editing:
		_lay_more(u, safe, size)
	# a finger stays on its button when the others move about
	for c: Dictionary in all:
		for o: Dictionary in was:
			if o["id"] == c["id"]:
				c["lit"] = o["lit"]
				c["down"] = o["down"]
				for f: Dictionary in fingers.values():
					if is_same(f["c"], o):
						f["c"] = c
	for f: Dictionary in fingers.values():
		if f["c"] != null and not all.any(func(c: Dictionary) -> bool: return is_same(c, f["c"])):
			_let(f["c"])
			f["c"] = null
			f["k"] = "gone"
	_pill_place()
	pad.queue_redraw()

func _slot() -> String:
	return ctx

func _lay_more(u: float, safe: Rect2, size: float) -> void:
	var ids: Array = (MORE.get({"armed": "foot", "bicycle": "bike", "plane": "heli", "seat": "ride", "hang": "ride"}.get(ctx, ctx), []) as Array).duplicate()
	ids.append_array(["chat", "group", "hide"])
	ids = ids.filter(func(i: String) -> bool: return _shown(i))
	var d := 8.6 * u * minf(size, 1.2)
	var cell := Vector2(d * 1.75, d * 1.62)
	var cols := clampi(int(safe.size.x * 0.6 / cell.x), 3, 5)
	var o := Vector2(safe.end.x - cell.x * minf(cols, ids.size()) - d * 0.2, safe.position.y + 11.0 * u)
	for i in ids.size():
		var def: Array = B[ids[i]]
		all.append({"id": ids[i], "act": def[0], "pic": def[1], "kind": def[2], "at": o + Vector2((i % cols + 0.5) * cell.x, (i / cols + 0.45) * cell.y), "r": d * 0.5, "key": "", "down": false, "lit": false, "more": true})

# ------------------------------------------------------------------ fingers
func _hit(p: Vector2) -> Dictionary:
	var best := {}
	var bd := 1.0
	for c: Dictionary in all:
		var r := float(c["r"])
		var reach := r * 1.0 + Device.mm() * 0.9     # (a little larger than drawn, not so large that a swipe hits it)
		var k := (c["at"] as Vector2).distance_to(p) / reach
		if k < bd:
			bd = k
			best = c
	return best

func _of(id: String) -> Dictionary:
	for c: Dictionary in all:
		if c["id"] == id:
			return c
	return {}

## something of the interface under the finger that wants the touch for itself (the cheat window, the chat line)
func _taken(p: Vector2) -> bool:
	for c in world.hud.root.get_children():
		var q := c as Control
		if q != null and q.is_visible_in_tree() and q.mouse_filter == Control.MOUSE_FILTER_STOP and not q is Minimap and q.get_global_rect().has_point(p):
			return true
	return false

func _input(e: InputEvent) -> void:
	_which(e)
	if editing or ctx == "none":
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			if _taken(t.position):
				return
			_down(t.index, t.position)
			get_viewport().set_input_as_handled()
		elif fingers.has(t.index):
			_up(t.index)
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if fingers.has(d.index):
			_move(d.index, d.position, d.relative)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION and not _taken((e as InputEventMouse).position):
		get_viewport().set_input_as_handled()     # (the first finger also plays the mouse: the game has heard it already)

## a gamepad or a keyboard picked up, the screen touched again: the buttons go and come
func _which(e: InputEvent) -> void:
	var now := Touch.how
	if e is InputEventScreenTouch:
		now = "touch"
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5:
		now = "pad"
	elif e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and not get_viewport().gui_get_focus_owner() is LineEdit:
		now = "keys"
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and (e as InputEventMouseMotion).relative.length() > 3.0:
		now = "keys"
	if now != Touch.how:
		Touch.how = now
		drop_all()
		if world != null and not world.hud.menu_open():
			Touch.capture()
		if world != null:
			world.hud.arrange()

func _down(i: int, p: Vector2) -> void:
	if hidden_all:
		hidden_all = false          # one touch brings everything back
		world.hud.arrange()
		fingers[i] = {"c": null, "k": "gone", "from": p, "at": p}
		return
	if pill.visible and pill.get_global_rect().grow(Device.mm() * 0.8).has_point(p):
		var u := {"id": "pill", "act": world.hud.prompt_act, "kind": "hold", "down": false, "lit": false}
		fingers[i] = {"c": u, "k": "button", "from": p, "at": p}
		_press(u)
		return
	var c := _hit(p)
	if c.is_empty():
		if more_open:
			more_open = false
			world.hud.arrange()
		var st := _of("stick")
		var safe := Device.safe()
		if not st.is_empty() and p.x < safe.position.x + safe.size.x * (0.4 if not Device.portrait() else 0.55) and p.y > safe.position.y + safe.size.y * 0.38 and not _busy("stick"):
			if not bool(Touch.cfg("stick_fixed")):
				st["home"] = p                      # (the stick comes to the thumb)
			fingers[i] = {"c": st, "k": "stick", "from": st.get("home", st["at"]), "at": p}
			st["down"] = true
			_stick(st, fingers[i])
		else:
			fingers[i] = {"c": null, "k": "look" if not _busy("look") else "gone", "from": p, "at": p}
		pad.queue_redraw()
		return
	match String(c["kind"]):
		"stick":
			if not _busy("stick"):
				if not bool(Touch.cfg("stick_fixed")):
					c["home"] = p
				fingers[i] = {"c": c, "k": "stick", "from": c.get("home", c["at"]), "at": p}
				c["down"] = true
				_stick(c, fingers[i])
		"wheel":
			fingers[i] = {"c": c, "k": "wheel", "from": p, "at": p}
			c["down"] = true
		"menu":
			fingers[i] = {"c": null, "k": "gone", "from": p, "at": p}
			_menu(String(c["id"]))
		_:
			fingers[i] = {"c": c, "k": "button", "from": p, "at": p}
			_press(c)
	Device.buzz()
	pad.queue_redraw()

func _busy(k: String) -> bool:
	return fingers.values().any(func(f: Dictionary) -> bool: return f["k"] == k)

func _move(i: int, p: Vector2, rel: Vector2) -> void:
	var f: Dictionary = fingers[i]
	f["at"] = p
	match String(f["k"]):
		"stick": _stick(f["c"], f)
		"look": _look += rel
		"wheel":
			var c: Dictionary = f["c"]
			var a := (p - rel - (c["at"] as Vector2)).angle_to(p - (c["at"] as Vector2))
			_wheel = clampf(_wheel + a, -2.0, 2.0)
			pad.queue_redraw()
		"button":
			# (a thumb on the trigger or on the sights still turns the camera)
			if f["c"] != null and String((f["c"] as Dictionary)["id"]) in ["fire", "aim", "hit"]:
				_look += rel
			# from one steering button or pedal over to the next without lifting the thumb
			elif f["c"] != null and String((f["c"] as Dictionary)["kind"]) in ["steer", "pedal", "brake"]:
				var n := _hit(p)
				if not n.is_empty() and not is_same(n, f["c"]) and String(n["kind"]) in ["steer", "pedal", "brake"] and not bool(n["down"]):
					_let(f["c"])
					f["c"] = n
					_press(n)
					Device.buzz(10, 0.2)

func _up(i: int) -> void:
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	if f["c"] != null:
		_let(f["c"])
	pad.queue_redraw()

func _press(c: Dictionary) -> void:
	c["down"] = true
	match String(c["kind"]):
		"hold": _event(String(c["act"]), true)
		"toggle":
			c["lit"] = not bool(c["lit"])
			_event(String(c["act"]), bool(c["lit"]))

func _let(c: Dictionary) -> void:
	c["down"] = false
	match String(c["kind"]):
		"hold":
			_event(String(c["act"]), false)
			if more_open and bool(c.get("more", false)):
				more_open = false
				world.hud.arrange.call_deferred()
		"stick":
			c.erase("home")
			c["v"] = Vector2.ZERO
			for a in ["move_left", "move_right", "move_forward", "move_back"]:
				_give(a, 0.0)
			var run := _of("run")
			if not run.is_empty() and bool(run["lit"]):
				run["lit"] = false
				_event("sprint", false)

func _event(act: String, on: bool) -> void:
	if act == "":
		return
	var e := InputEventAction.new()
	e.action = act
	e.pressed = on
	e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)

func _give(act: String, v: float) -> void:
	if v > 0.001:
		Input.action_press(act, v)
		_held[act] = v
	elif _held.has(act):
		Input.action_release(act)
		_held.erase(act)

func drop_all() -> void:
	for f: Dictionary in fingers.values():
		if f["c"] != null:
			_let(f["c"])
	fingers.clear()
	for c: Dictionary in all:
		if c["kind"] == "toggle" and bool(c["lit"]):
			_event(String(c["act"]), false)
		c["lit"] = false
		c["down"] = false
	for a: String in _held.keys():
		Input.action_release(a)
	_held.clear()
	_ease.clear()
	_wheel = 0.0
	_look = Vector2.ZERO
	if pad != null:
		pad.queue_redraw()

func _menu(id: String) -> void:
	match id:
		"more":
			more_open = not more_open
			world.hud.arrange()
		"hide":
			more_open = false
			hidden_all = true
			world.hud.arrange()
			relayout()

func _stick(c: Dictionary, f: Dictionary) -> void:
	var r := float(c["r"]) * 0.82 / float(Touch.cfg("stick_sens"))
	var o: Vector2 = f["from"]
	var v := ((f["at"] as Vector2) - o) / maxf(r, 1.0)
	var len := v.length()
	if len < 0.14:
		c["v"] = Vector2.ZERO
	else:
		c["v"] = v / len * clampf((len - 0.14) / 0.76, 0.0, 1.0)
	var s: Vector2 = c["v"]
	_give("move_left", maxf(-s.x, 0.0))
	_give("move_right", maxf(s.x, 0.0))
	_give("move_forward", maxf(-s.y, 0.0))
	_give("move_back", maxf(s.y, 0.0))
	# the thumb pushed well past the edge, forwards: running
	if bool(Touch.cfg("auto_run")) and len > 1.7 and v.y < -0.8:
		var run := _of("run")
		if not run.is_empty() and not bool(run["lit"]):
			run["lit"] = true
			_event("sprint", true)
	pad.queue_redraw()

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	var now := context()
	if now != ctx:
		drop_all()
		ctx = now
		if more_open:
			more_open = false
			world.hud.arrange()
		_sig = ""
	_t -= delta
	if _t <= 0.0 or _sig == "":
		_t = 0.12
		var s := _signature()
		if s != _sig:
			_sig = s
			relayout()
		_pill_text()
	pad.visible = ctx != "none" and not hidden_all
	if editing or ctx == "none":
		return
	_steer(delta)
	if _look != Vector2.ZERO:
		# a swipe over 60 mm turns by about 170 degrees, whatever the screen
		var k := 0.05 / Device.mm() * float(Touch.cfg("cam_sens"))
		world.player.look(_look * k)
		_look = Vector2.ZERO

func _steer(delta: float) -> void:
	for c: Dictionary in all:
		var id := String(c["id"])
		match String(c["kind"]):
			"steer":
				var v := move_toward(float(_ease.get(id, 0.0)), 1.0 if bool(c["down"]) else 0.0, delta * (3.2 * float(Touch.cfg("steer_sens")) if bool(c["down"]) else 9.0))
				_ease[id] = v
				_give(String(c["act"]), v)
			"pedal", "brake":
				var on := bool(c["down"])
				var v := move_toward(float(_ease.get(id, 0.0)), 1.0 if on else 0.0, delta * (4.5 * float(Touch.cfg("pedal_sens")) if on else 14.0))
				_ease[id] = v
	var veh := world.player.vehicle
	if ctx in ["car", "bike", "bicycle", "boat"] and veh != null:
		_give("move_forward", float(_ease.get("gas", 0.0)))
		# the brake stops the car, holds it for a moment and then goes backwards, like S on a keyboard; pressed while the car
		# stands it goes backwards at once. The button R does so in any case
		var brk := float(_ease.get("brake", 0.0))
		var rev := float(_ease.get("back", 0.0))
		if brk <= 0.0:
			_rev_t = -1.0
		elif _rev_t < 0.0:
			_rev_t = HOLD if veh.speed < 0.6 else 0.0
		elif veh.speed < 0.6:
			_rev_t += delta
		if brk > 0.0 and ctx != "boat" and veh.speed < 0.6 and _rev_t < HOLD:
			brk = 0.0
			if not bool(_of("hbrake").get("down", false)):
				_give("jump", 1.0) if ctx != "bicycle" else null
		elif _held.has("jump"):
			_give("jump", 0.0)
		_give("move_back", maxf(brk, rev))
		match String(Touch.cfg("steer")):
			"wheel":
				if not _busy("wheel") and _wheel != 0.0:
					_wheel = move_toward(_wheel, 0.0, delta * 9.0)
					pad.queue_redraw()
				var s := clampf(_wheel / (1.25 / float(Touch.cfg("steer_sens"))), -1.0, 1.0)
				_give("move_left", maxf(-s, 0.0))
				_give("move_right", maxf(s, 0.0))
			"tilt":
				_tilt(delta)

## the phone held like a steering wheel
func _tilt(delta: float) -> void:
	var a := tilt_angle() - float(Touch.cfg("tilt_zero"))
	if bool(Touch.cfg("tilt_flip")):
		a = -a
	var dead := deg_to_rad(1.6)
	var full := deg_to_rad(26.0) / float(Touch.cfg("tilt_sens"))
	var want := signf(a) * clampf((absf(a) - dead) / (full - dead), 0.0, 1.0)
	tilt = lerpf(tilt, want, clampf(delta * 14.0, 0.0, 1.0))
	_give("move_left", maxf(-tilt, 0.0))
	_give("move_right", maxf(tilt, 0.0))

static func tilt_angle() -> float:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	return atan2(g.x, Vector2(g.y, g.z).length()) if g.length() > 1.0 else 0.0

# ------------------------------------------------------------------ the offer to do something, as a button
func _pill_text() -> void:
	var h := world.hud
	var on := ctx != "none" and not editing and h.prompt_raw != "" and not h.cine
	if on and pill.text != h.prompt_raw:
		pill.text = h.prompt_raw
		_pill_place()
	pill.visible = on
	var q := on and h.prompt_raw.contains("[Q")
	var had := not _of("manage").is_empty()
	if q and not had:
		var u := Device.mm()
		all.append({"id": "manage", "act": "roll_left", "pic": "more", "kind": "hold", "at": pill.position + Vector2(pill.size.x + 6.5 * u, pill.size.y * 0.5), "r": 4.4 * u, "key": "", "down": false, "lit": false})
		pad.queue_redraw()
	elif had and not q:
		all.erase(_of("manage"))
		pad.queue_redraw()

func _pill_place() -> void:
	if pill == null or pill.text == "":
		return
	var safe := Device.safe()
	var u := Device.mm()
	var most := minf(safe.size.x * (0.36 if not Device.portrait() else 0.8), 62.0 * u)
	pill.custom_minimum_size = Vector2.ZERO
	var f := pill.get_theme_font("font")
	var w := minf(f.get_string_size(Lang.t(pill.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 50.0, most)
	pill.size = Vector2(w, 0)
	pill.size = Vector2(w, maxf(pill.get_minimum_size().y, 8.0 * u))
	pill.position = Vector2(safe.get_center().x - w * 0.5, safe.end.y - pill.size.y - (10.5 if not Device.portrait() else 4.0) * u)

# ------------------------------------------------------------------ the picture
func _draw_pad() -> void:
	var o := float(Touch.cfg("opacity"))
	var badge := bool(Touch.cfg("badges"))
	var font := UIStyle.title_font
	if more_open and not editing:
		var r := Rect2()
		for c: Dictionary in all:
			if bool(c.get("more", false)):
				var q := Rect2(c["at"], Vector2.ZERO).grow(float(c["r"]) * 1.7)
				r = q if r.size == Vector2.ZERO else r.merge(q)
		pad.draw_rect(r, Color(0.03, 0.03, 0.06, 0.62))
	for c: Dictionary in all:
		var at: Vector2 = c["at"]
		var r := float(c["r"])
		var on := bool(c["down"]) or bool(c["lit"])
		var a := clampf(o * (1.7 if on else 1.0), 0.0, 1.0)
		var tint := UIStyle.ACCENT if on else Color(0.05, 0.06, 0.1)
		if String(c["id"]) == "use" and world != null and not editing and world.hud.prompt_raw != "":
			tint = Color(0.1, 0.45, 0.3)
		match String(c["kind"]):
			"stick":
				var home: Vector2 = c.get("home", at)
				var held: bool = c["down"]
				pad.draw_circle(home, r, Color(0.05, 0.06, 0.1, a * (0.5 if held else 0.35)))
				pad.draw_arc(home, r, 0, TAU, 40, Color(1, 1, 1, a * (0.75 if held else 0.45)), 2.5, true)
				pad.draw_circle(home + (c.get("v", Vector2.ZERO) as Vector2) * r * 0.72, r * 0.4, Color(1, 1, 1, a * (0.85 if held else 0.45)))
				continue
			"wheel":
				var col := Color(1, 1, 1, clampf(a * 1.1, 0.0, 1.0))
				pad.draw_arc(at, r * 0.92, 0, TAU, 48, Color(0.05, 0.06, 0.1, a), r * 0.24, true)
				pad.draw_arc(at, r * 0.92, 0, TAU, 48, col, r * 0.1, true)
				for k: float in [0.0, PI, PI * 0.5]:
					pad.draw_line(at, at + Vector2.from_angle(k + _wheel) * r * 0.88, col, r * 0.12, true)
				pad.draw_circle(at, r * 0.2, col)
				pad.draw_circle(at + Vector2.from_angle(_wheel - PI * 0.5) * r * 0.92, r * 0.09, UIStyle.ACCENT)
				continue
		pad.draw_circle(at, r, Color(tint, a * 0.8))
		pad.draw_arc(at, r, 0, TAU, 32, Color(1, 1, 1, a * 0.75), maxf(r * 0.05, 1.5), true)
		TouchIcons.draw(pad, String(c["pic"]), at, r * 0.52, Color(1, 1, 1, clampf(a * 1.55, 0.0, 1.0)))
		if bool(c.get("more", false)):
			var nm := Lang.t(String(NAMES.get(c["id"], "")))
			var fs := 15
			var w := UIStyle.body_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			while w > r * 3.3 and fs > 9:
				fs -= 1
				w = UIStyle.body_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			pad.draw_string(UIStyle.body_font, at + Vector2(-w * 0.5, r + fs * 1.1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
		elif badge and String(c["act"]) != "" and String(c["id"]) != "back" and r > Device.mm() * 3.6:
			# the name of the key: hints like «[E] …» mean this button
			var t := Settings.binding_text(String(c["act"]))
			if t.length() <= 5 and t != "—":
				var fs := maxi(int(r * 0.34), 10)
				var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var q := at + Vector2(r * 0.72, r * 0.72)
				pad.draw_rect(Rect2(q - Vector2(w * 0.5 + 4, fs * 0.62), Vector2(w + 8, fs * 1.24)), Color(0, 0, 0, clampf(a * 1.1, 0.0, 0.85)))
				pad.draw_string(font, q + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, clampf(a * 1.6, 0.0, 1.0)))
