class_name RescueCrew
extends ServiceUnit
## A fire engine, a ladder, a rescue lorry, an ambulance or a tow truck at a call that is there in the street: the crew
## gets out, each one goes to something that is still to be done and does it; when nothing is left they leave.

const PACE := {"fire": 0.052, "cut": 0.085, "valve": 0.16, "aid": 0.13, "clear": 0.3, "ladder": 0.2}      # of a task, a second and person

var scene: RescueScene
var unit := {}                    # of the player's service; {}: the city's
var skill := 40.0
var _tasks := {}                  # crew member -> task
var _jets := {}
var _calm := 0.0
var _think := 0.0

func begin(s: RescueScene, type: String, u := {}) -> String:
	scene = s
	unit = u
	skill = float(u.get("skill", 45.0))
	var p := s.at
	var e := start(s.world, type, func() -> Vector3: return p, Callable(), 1.0)
	if e != "":
		return e
	car.set_meta("mission", "rescue")
	if not u.is_empty():
		dress(car)
	return ""

## the colours and the name of the player's service
static func dress(v: Vehicle) -> void:
	v.set_colors(Color(String(Rescue.co()["body"])), Color(String(Rescue.co()["line"])))
	if v.has_node("Name"):
		v.get_node("Name").free()
	var n := Node3D.new()
	n.name = "Name"
	v.add_child(n)
	var sz: Vector3 = v.data["size"]
	for sd: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = Lang.t(String(Rescue.co()["name"])).to_upper()
		l.font = UIStyle.title_font
		l.font_size = 40
		l.pixel_size = 0.0055
		l.modulate = Color(String(Rescue.co()["line"])) if v.model_id != "ambulance" else Color(0.8, 0.1, 0.1)
		l.outline_size = 6
		l.outline_modulate = Color(0.05, 0.05, 0.06, 0.7)
		l.shaded = true
		l.double_sided = false
		l.visibility_range_end = 90.0
		l.position = Vector3(sd * (sz.x * 0.5 + 0.05), 1.0 if v.model_id != "ambulance" else 1.5, 0.2)
		l.rotation.y = sd * PI * 0.5
		n.add_child(l)

func _physics_process(delta: float) -> void:
	if not state in [St.WALK, St.WORK]:
		super(delta)
		return
	if world == null or world.interactions.inside != null:
		return
	t += delta
	if not is_instance_valid(car) or car.health <= 0.0 or car.driver != null:
		_finish()
		return
	if state == St.WALK and t > 0.6:
		state = St.WORK
		if not unit.is_empty() and not scene_gone() and String((unit["job"] as Dictionary).get("ph", "")) == "go":
			Rescue.arrive(unit, scene.c)
	if scene_gone() or not scene.has_later([kind]):
		_calm += delta
		if _calm > 1.5:
			_leave()
		return
	_calm = 0.0
	if t > 260.0:
		_leave()
		return
	if kind == "ladder":
		_lift(delta)
	_think -= delta
	if _think <= 0.0:
		_think = 0.5
		_share_out()
	for i in crew.size():
		_do(i, delta)

func scene_gone() -> bool:
	return not is_instance_valid(scene) or scene.over

func _share_out() -> void:
	for x: Dictionary in scene.tasks:
		x["by"] = 0
	for i in crew.size():
		if not _alive(crew[i]):
			_tasks.erase(i)
			continue
		var x: Dictionary = _tasks.get(i, {})
		if x.is_empty() or not scene.open_(x):
			x = {} if kind == "ladder" else scene.next_task([kind], crew[i].global_position)
			_tasks[i] = x
		if not x.is_empty():
			x["by"] = int(x["by"]) + 1

func _stand(i: int, x: Dictionary) -> Vector3:
	var p: Vector3 = x["p"]
	var g := world.gen
	if String(x["k"]) == "fire":
		# at a distance, on the side of the engine
		var from := car.global_position
		var d := Vector3(from.x - p.x, 0, from.z - p.z)
		if not scene.front.is_empty():
			d = scene.front["n"]
		d = d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)
		var q := p + d * 7.0 + Vector3(-d.z, 0, d.x) * (i * 1.8 - 0.9)
		return Vector3(q.x, g.height_at(q.x, q.z) + 0.1, q.z)
	return p + Vector3(0.9 if i % 2 == 0 else -0.9, 0, 0.7)

func _do(i: int, delta: float) -> void:
	var m := crew[i]
	var x: Dictionary = _tasks.get(i, {})
	if not _alive(m) or x.is_empty() or not scene.open_(x):
		_dry(i)
		if _alive(m) and m.state != Ped.S.IDLE:
			m.state = Ped.S.IDLE
			m.timer = 1e9
			m.play("talk")
		return
	var goal := _stand(i, x)
	if Vector2(m.global_position.x - goal.x, m.global_position.z - goal.z).length() > 1.4 and t < 200.0 and not m.has_meta("stuck"):
		_dry(i)
		if m.state != Ped.S.GOTO or m.target.distance_to(goal) > 1.0:
			m.target = goal
			m.state = Ped.S.GOTO
			m.speed = 3.2
			m.set_meta("since", t)
		elif t - float(m.get_meta("since", t)) > 9.0:
			m.set_meta("stuck", true)      # (a fence or a car in the way: works from where he stands)
		return
	var p: Vector3 = x["p"]
	if m.state != Ped.S.IDLE:
		m.state = Ped.S.IDLE
		m.timer = 1e9
	m._face(p - m.global_position)
	var k := String(x["k"])
	var want := "aim" if k == "fire" else ("crouch" if k in ["aid", "valve"] else "work")
	m.play(want)
	var pace := float(PACE[k]) * (0.75 + skill / 160.0) * delta
	if k == "fire":
		if not _jets.has(i):
			_jets[i] = WaterJet.make(world, 17.0, 0.6)
		var from := m.global_position + Vector3(0, 1.25, 0) - m.global_basis.z * 0.5
		(_jets[i] as WaterJet).update(from, WaterJet.aim(from, p, 17.0), delta, [car.get_rid()])
		x["wet"] = 1.6
	scene.did(x, pace, false)
	if k == "clear" and float(x["left"]) < 0.4 and is_instance_valid(x["node"]):
		var w := x["node"] as Vehicle
		if not bool(w.get_meta("towed", false)):
			scene.events()._hook(car, w)
			(scene.ev["cars"] as Array).erase(w)

func _dry(i: int) -> void:
	if _jets.has(i):
		(_jets[i] as Node).queue_free()
		_jets.erase(i)

## the ladder goes up to the person, brings him down
func _lift(delta: float) -> void:
	var x := scene.next_task(["ladder"], car.global_position)
	if x.is_empty() or car.rig == null:
		return
	car.rig.aim = 1.0
	car.rig.face(x["p"])
	if car.rig.k > 0.85:
		scene.did(x, float(PACE["ladder"]) * (0.75 + skill / 160.0) * delta, false)

func _leave() -> void:
	for i in crew.size():
		_dry(i)
	if car.rig != null:
		car.rig.aim = 0.0
	state = St.BACK
	t = 0.0
	for c in crew:
		if _alive(c):
			c.remove_meta("stuck")
			c.target = car.exit_position()
			c.state = Ped.S.GOTO
			c.speed = 2.4

func _exit_tree() -> void:
	for i: int in _jets.keys():
		if is_instance_valid(_jets[i]):
			(_jets[i] as Node).queue_free()
	_jets.clear()
