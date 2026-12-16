extends SceneTree
func _init() -> void:
	print("init start")
	var w := WorldGen.new()
	print("created")
	quit()
