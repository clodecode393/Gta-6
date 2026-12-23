class_name WaterJet
extends Node3D
## A jet of water from a cannon or a hose: drops on their curve, spray where it lands. `update` says where that is.

const G := 9.8

var world: GameWorld
var on := false
var hit := Vector3.INF
var speed := 24.0
var thick := 1.0
var _drops: GPUParticles3D
var _spray: GPUParticles3D
var _snd: AudioStreamPlayer3D
var _t := 0.0

static func make(w: GameWorld, v := 24.0, k := 1.0) -> WaterJet:
	var j := WaterJet.new()
	j.world = w
	j.speed = v
	j.thick = k
	w.rescue.add_child(j)
	return j

func _ready() -> void:
	_drops = world.projectiles._emitter(Color(0.8, 0.9, 1.0, 0.5), int(110 * thick), 1.2, speed, 0.34 * thick, false)
	var pm := _drops.process_material as ParticleProcessMaterial
	pm.direction = Vector3(0, 0, -1)
	pm.spread = 1.6
	pm.initial_velocity_min = speed * 0.97
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -G, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	_drops.local_coords = false
	_drops.visibility_aabb = AABB(Vector3(-45, -30, -45), Vector3(90, 60, 90))
	_drops.emitting = false
	add_child(_drops)
	_spray = world.projectiles._emitter(Color(0.88, 0.94, 1.0, 0.4), int(26 * thick), 0.7, 3.2, 0.8, false)
	(_spray.process_material as ParticleProcessMaterial).spread = 70.0
	(_spray.process_material as ParticleProcessMaterial).gravity = Vector3(0, -6, 0)
	_spray.top_level = true
	_spray.emitting = false
	add_child(_spray)

func stop() -> void:
	on = false
	hit = Vector3.INF
	_drops.emitting = false
	_spray.emitting = false
	if _snd != null:
		_snd.queue_free()
		_snd = null

## `dir`: where the mouth looks; gives the place that gets wet
func update(from: Vector3, dir: Vector3, delta: float, skip: Array = []) -> Vector3:
	dir = dir.normalized()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), from)
	if not on:
		on = true
		_drops.emitting = true
		_spray.emitting = true
		_t = 0.0
		_snd = Audio.make_emitter(self, "amb_rain_heavy", -6.0, 60.0)
		if _snd != null:
			_snd.play()
	_t -= delta
	if _t <= 0.0:
		_t = 0.08
		var sp := get_world_3d().direct_space_state
		var a := from
		var v := dir * speed
		hit = Vector3.INF
		var fly := 0.0
		for i in 26:
			var b := a + v * 0.09
			v.y -= G * 0.09
			var q := PhysicsRayQueryParameters3D.create(a, b, Layers.WORLD | Layers.VEHICLE | Layers.PROP)
			q.exclude = skip
			var h := sp.intersect_ray(q)
			if not h.is_empty():
				hit = h["position"]
				fly += a.distance_to(hit) / maxf(v.length(), 1.0)
				break
			fly += 0.09
			a = b
		if hit == Vector3.INF:
			hit = a
		_drops.lifetime = clampf(fly, 0.15, 2.4)
		_spray.global_position = hit
	return hit

## how to hold it to hit a place: the flat one of the two curves
static func aim(from: Vector3, to: Vector3, v: float) -> Vector3:
	var d := to - from
	var x := Vector2(d.x, d.z).length()
	var s2 := v * v
	var root := s2 * s2 - G * (G * x * x + 2.0 * d.y * s2)
	var a := atan2(s2 - sqrt(maxf(root, 0.0)), G * x) if x > 0.3 else PI * 0.49
	return (Vector3(d.x, 0, d.z).normalized() * cos(a) + Vector3(0, sin(a), 0)).normalized()
