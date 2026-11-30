extends RefCounted

## Look shared by the title and pause menu buttons: bare text, brightening on hover.

static func apply(btn: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.add_theme_color_override(&"font_color", Color(0.62, 0.64, 0.68))
	btn.add_theme_color_override(&"font_focus_color", Color(0.62, 0.64, 0.68))
	btn.add_theme_color_override(&"font_hover_color", Color.WHITE)
	btn.add_theme_color_override(&"font_pressed_color", Color(0.6, 0.78, 0.95))
	btn.add_theme_color_override(&"font_hover_pressed_color", Color(0.6, 0.78, 0.95))
