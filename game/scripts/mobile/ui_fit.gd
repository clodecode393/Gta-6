class_name UIFit
extends Node
## Phones and tablets: how large the interface is drawn, and windows that would stick out of the screen brought inside.

func _ready() -> void:
	name = "UIFit"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(scale_now)
	scale_now()

var _t := 0.0
var _wide := false

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	var w := get_tree().get_nodes_in_group("wide").any(func(n: Node) -> bool: return n is Control and (n as Control).is_visible_in_tree())
	if w != _wide:
		_wide = w
		Phone.turn(w)

## Lying down the picture is 1280 x 720 units like on a computer; the long screens of phones have room at the sides, so
## there everything can be drawn up to a quarter larger. Standing upright it is 760 units wide.
static func scale_now() -> void:
	var t := Engine.get_main_loop() as SceneTree
	if t == null or not Device.mobile():
		return
	var win := t.root
	var px := Vector2(win.size)
	var own := clampf(float(Touch.cfg("ui_scale")), 0.8, 1.3)
	var base := Vector2i(1280, 720)
	var f := 1.0
	if px.y > px.x:
		base = Vector2i(760, 1280)
	elif not Device.tablet():
		f = clampf(px.x / px.y * 720.0 / 1280.0, 1.0, 1.25)
	if win.content_scale_size != base:
		win.content_scale_size = base
	if not is_equal_approx(win.content_scale_factor, f * own):
		win.content_scale_factor = f * own
	Device.ui_scale = f * own
