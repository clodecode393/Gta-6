class_name UIStyle
extends RefCounted
## Shared fonts, colours and widget factories for a consistent modern HUD look.

const ACCENT := Color(1.0, 0.36, 0.55)
const ACCENT2 := Color(0.25, 0.85, 1.0)
const PANEL := Color(0.04, 0.04, 0.07, 0.82)
const MONEY := Color(0.45, 0.95, 0.45)
static var _theme: Theme
static var title_font: Font
static var body_font: Font

static func theme() -> Theme:
	if _theme:
		return _theme
	title_font = load("res://assets/fonts/RussoOne-Regular.ttf")
	var osw: FontFile = load("res://assets/fonts/Oswald.ttf")
	var fv := FontVariation.new()
	fv.base_font = osw
	fv.variation_opentype = {"wght": 500}
	body_font = fv
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 20
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	t.set_stylebox("panel", "PanelContainer", sb)
	t.set_stylebox("panel", "Panel", sb)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(0.1, 0.1, 0.15, 0.85)
	bn.set_corner_radius_all(4)
	bn.content_margin_left = 16; bn.content_margin_right = 16; bn.content_margin_top = 6; bn.content_margin_bottom = 6
	var bh := bn.duplicate() as StyleBoxFlat
	bh.bg_color = ACCENT
	var bp := bn.duplicate() as StyleBoxFlat
	bp.bg_color = ACCENT.darkened(0.25)
	var bd := bn.duplicate() as StyleBoxFlat
	bd.bg_color = Color(0.1, 0.1, 0.12, 0.5)
	for st in [["normal", bn], ["hover", bh], ["pressed", bp], ["focus", bh], ["disabled", bd]]:
		t.set_stylebox(st[0], "Button", st[1])
		t.set_stylebox(st[0], "OptionButton", st[1])
	t.set_color("font_color", "Button", Color(0.95, 0.95, 0.97))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.55))
	t.set_color("font_color", "Label", Color(0.95, 0.95, 0.97))
	t.set_constant("outline_size", "Label", 0)
	var tab := StyleBoxFlat.new()
	tab.bg_color = Color(0.12, 0.12, 0.17, 0.9)
	tab.content_margin_left = 14; tab.content_margin_right = 14; tab.content_margin_top = 6; tab.content_margin_bottom = 6
	var tabs := tab.duplicate() as StyleBoxFlat
	tabs.bg_color = ACCENT
	t.set_stylebox("tab_unselected", "TabContainer", tab)
	t.set_stylebox("tab_selected", "TabContainer", tabs)
	t.set_stylebox("tab_hovered", "TabContainer", tabs)
	t.set_stylebox("panel", "TabContainer", sb)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.25, 0.25, 0.3)
	sl.content_margin_top = 3; sl.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", sl)
	var gr := StyleBoxFlat.new()
	gr.bg_color = ACCENT
	gr.content_margin_top = 3; gr.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", gr)
	t.set_stylebox("grabber_area_highlight", "HSlider", gr)
	_theme = t
	return t

static func label(text: String, size := 20, color := Color(0.95, 0.95, 0.97), title := false, outline := 0) -> Label:
	theme()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", title_font)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	return l

static func button(text: String, cb: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func() -> void:
		Audio.play("ui_click", -6.0)
		cb.call())
	b.mouse_entered.connect(func() -> void: Audio.play("ui_hover", -14.0))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

static func bar(color: Color, w: float, h: float) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = Vector2(w, h)
	p.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	return p
