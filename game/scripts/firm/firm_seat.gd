class_name FirmSeat
extends RefCounted
## The player in a seat that moves (a ride in the park) or stands (the cinema): his place, his eyes, the view from
## outside, getting off again. It is the `ride` of the player, like AirFlight in an aeroplane.

var pl: Player
var ride: FirmRides.Ride
var seat: Node3D
var cam := 0
var t := 0.0
var back := Vector3.ZERO          # where to stand afterwards
var film := Vector3.INF
var _fixed := Transform3D.IDENTITY
var _over := false
var _spin := 0.0
var _own: Node3D

func begin(r: FirmRides.Ride, s: Node3D) -> void:
	ride = r
	seat = s
	pl = GameWorld.instance.player
	back = r.exit
	pl.board_train(s, r.eye)
	pl.ride = self
	pl.yaw = 0.0
	pl.pitch = 0.0
	pl.work_anim = "sit"
	pl.body.play("sit", 0.1)
	update(0.0)

## a seat that does not move: looking at a place (the screen of the cinema)
static func watch(at: Vector3, to: Vector3) -> void:
	var w := GameWorld.instance
	if w.player.ride != null or w.player.train_car != null:
		return
	var q := FirmSeat.new()
	q.pl = w.player
	q.back = w.player.global_position
	q.film = to
	q._own = Node3D.new()
	w.add_child(q._own)
	var d := to - at
	q._own.global_transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.z)), at)
	q.seat = q._own
	q.pl.board_train(q._own, Vector3(0, 1.15, 0))
	q.pl.ride = q
	q.pl.yaw = 0.0
	q.pl.pitch = atan2(d.y - 1.15, Vector2(d.x, d.z).length())
	q.pl.work_anim = "sit"
	w.hud.notify("Приятного просмотра! E — встать", 4.0)

func eye() -> Vector3:
	return ride.eye if ride != null else Vector3(0, 1.15, 0)

func prompt() -> Dictionary:
	return {"text": "Сойти" if ride != null else "Встать", "action": "life", "cb": stop}

func next_camera() -> void:
	cam = (cam + 1) % 2 if ride != null else 0

func update(d: float) -> void:
	if _over:
		return
	if pl.ride != self or not is_instance_valid(seat):
		_done()
		return
	t += d
	pl.global_position = seat.global_transform * eye() - Vector3(0, 1.0, 0)
	if ride == null:
		return
	var long := t > ride.length()
	if ride.kind in ["coaster", "splash"]:
		long = ride.runs >= 1
	if long or pl.dead:
		stop()

func camera(d: float) -> void:
	if _over or not is_instance_valid(seat):
		return
	if ride == null:
		update(d)
	var g := seat.global_transform.orthonormalized()
	var rot := Basis(Vector3.UP, pl.yaw)
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	if cam == 0:
		pl.spring.spring_length = 0.0
		pl.cam_pivot.global_transform = Transform3D(g.basis * rot, g * eye())
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.3, 1.2), 0, 0)
		pl.camera.set_meta("close", true)
	else:
		var far := 9.0 if ride.kind in ["coaster", "splash", "carousel"] else 22.0
		pl.spring.spring_length = far
		pl.cam_pivot.global_transform = Transform3D(Basis(Vector3.UP, g.basis.get_euler().y) * rot, g * eye())
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - 0.25, -1.2, 0.3), 0, 0)
		pl.camera.remove_meta("close")
	pl.camera.fov = float(Settings.g("fov")) + (clampf(ride.v * 0.5, 0.0, 12.0) if ride != null and cam == 0 else 0.0)
	pl.body.visible = cam == 1
	if cam == 1:
		pl.rotation = g.basis.get_euler()

func stop() -> void:
	if _over:
		return
	var r := ride
	_done()
	if pl.ride == self:
		pl.leave_train(back, pl.yaw + (seat.global_rotation.y if is_instance_valid(seat) else 0.0))
	if r != null and t > 12.0:
		Progress.add_xp(6, "fun")
		Game.heal(10.0)

func _done() -> void:
	_over = true
	if ride != null:
		ride.rider = null
	if is_instance_valid(_own):
		_own.queue_free()
