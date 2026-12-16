extends SceneTree
func _init() -> void:
	var n := Node3D.new()
	n.set_script(load("res://tests/world_view.gd"))
	root.add_child.call_deferred(n)
