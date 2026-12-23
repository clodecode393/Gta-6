class_name NetRide
extends RefCounted
## We sit in another player's vehicle as a passenger (Player.ride): held in the seat, the camera goes round the car.

var net: NetWorld
var car: Vehicle
var id := ""
var seat := 1
var close := false

func _init(n: NetWorld, v: Vehicle, vid: String, s: int) -> void:
	net = n
	car = v
	id = vid
	seat = s
	var pl := net.world.player
	if pl.vehicle != null:
		pl.exit_vehicle(true)
	pl.board_train(v)
	pl.ride = self
	pl.body.visible = true
	pl.weapon_node.visible = false
	pl.yaw = v.global_rotation.y

## every physics step
func hold() -> void:
	var pl := net.world.player
	if not is_instance_valid(car) or pl.ride != self or pl.dead:
		net.leave_seat()
		return
	pl.global_transform = Transform3D(car.global_basis.orthonormalized(), car.global_transform * net.seat_pos(car, seat))
	pl.body.position.y = NetWorld.seat_down(car, pl.body)
	pl.body.play("ride" if car.kind == "bike" else "sit", 0.2)
	pl.body.visible = not close
	Game.player_pos = car.global_position

func next_camera() -> void:
	close = not close

func camera(delta: float) -> void:
	var pl := net.world.player
	if not is_instance_valid(car):
		return
	pl.cam_pivot.rotation = Vector3(0, pl.yaw, 0)
	pl.cam_pitch.rotation.x = pl.pitch
	var sz: Vector3 = car.data["size"]
	if close:
		pl.cam_pivot.global_position = pl.global_position + car.global_basis.y * (0.95 + pl.body.position.y)
		pl.spring.spring_length = 0.0
		pl.spring.position = Vector3.ZERO
		return
	pl.spring.collision_mask = Layers.WORLD
	pl.cam_pivot.global_position = pl.cam_pivot.global_position.lerp(car.global_position + Vector3(0, sz.y * 0.7, 0), clampf(delta * 14.0, 0.0, 1.0))
	pl.spring.spring_length = lerpf(pl.spring.spring_length, 3.0 + sz.z * 0.85, clampf(delta * 4.0, 0.0, 1.0))
	pl.spring.position = Vector3(0, 0.8, 0)

func prompt() -> Dictionary:
	return {"text": "Выйти", "action": "ride", "cb": net.leave_seat}

## where the player stands if the game is saved now
func save_place() -> Vector3:
	return car.global_position + Vector3(2.5, 0.5, 0) if is_instance_valid(car) else net.world.player.global_position
