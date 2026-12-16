extends Node
## Loads every script to surface parse/compile errors.
func _ready() -> void:
	var bad := 0
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		var da := DirAccess.open(d)
		for sub in da.get_directories():
			stack.append(d + "/" + sub)
		for f in da.get_files():
			if f.ends_with(".gd"):
				var s: Script = load(d + "/" + f)
				if s == null or not s.can_instantiate():
					print("BROKEN: ", d + "/" + f)
					bad += 1
	print("scripts checked, broken=", bad)
	get_tree().quit()
