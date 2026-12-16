extends Control
func _ready() -> void:
	var l := Label.new()
	l.text = "Привет, Сан-Мирадо! ВЫ ПОГИБЛИ 12345"
	l.add_theme_font_size_override("font_size", 48)
	l.position = Vector2(20, 20)
	add_child(l)
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/706041016735/scratchpad/font.png")
	get_tree().quit()
