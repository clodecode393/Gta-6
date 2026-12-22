class_name Fun
extends Node3D
## Free time: sports grounds, the gym, bowling, darts, the arcade, fishing and car contests.

var world: GameWorld
var game := ""                 # what is being played ("" = nothing)

func setup(w: GameWorld) -> void:
	world = w

func busy() -> bool:
	return game != ""

func phone_list() -> Array:
	return []

func gym(_what: String) -> void:
	pass

func start_bag() -> void:
	pass

func start_bowling() -> void:
	pass

func start_arcade() -> void:
	pass

func start_darts() -> void:
	pass
