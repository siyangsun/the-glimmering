extends CanvasLayer

## Esc or P pauses a run. Only reacts while a run is live (or already paused), so
## it never pops up over the title / ending screens. Pausing freezes the whole
## tree (waves, audio, tweens); this node and CursorManager keep running.

const MenuStyle = preload("res://scripts/ui/MenuStyle.gd")

const SETTINGS_PATH: String = "user://settings.cfg"

signal main_menu_requested

var font: Font = null  # set by Main before this enters the tree
var _menu: Control
var _credits: Control
var _short: Control
var _full: Control
var _more_btn: Control
var _volume: HSlider

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # a missing file just leaves the default
	_volume.value = cfg.get_value("audio", "volume", 1.0)
	_apply_volume(_volume.value)
	_volume.value_changed.connect(_on_volume_changed)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo or (key.keycode != KEY_ESCAPE and key.keycode != KEY_P):
		return
	if get_tree().paused:
		_set_paused(false)
	elif GameManager.is_playing:
		_set_paused(true)
	get_viewport().set_input_as_handled()

func _set_paused(on: bool) -> void:
	_show_full(false)     # always reopen on the main page, not wherever
	_show_credits(false)  # the credits were left
	get_tree().paused = on
	visible = on

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override(&"separation", 24)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	_menu = box
	_build_credits()

	var title := Label.new()
	title.text = "the sea waits."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", font)
	title.add_theme_font_size_override(&"font_size", 26)
	box.add_child(title)

	box.add_child(_button("resume", func() -> void: _set_paused(false)))
	box.add_child(_button("fullscreen", _toggle_fullscreen))
	box.add_child(_build_volume())
	box.add_child(_button("credits", func() -> void: _show_credits(true)))
	box.add_child(_button("back to main menu", func() -> void:
		_set_paused(false)
		main_menu_requested.emit()))
	if not OS.has_feature("web"):  # quit() just kills the canvas in a browser
		box.add_child(_button("quit", func() -> void: get_tree().quit()))

func _build_volume() -> Control:
	var column := VBoxContainer.new()
	var label := Label.new()
	label.text = "volume"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", 20)
	column.add_child(label)
	_volume = HSlider.new()
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.custom_minimum_size = Vector2(240.0, 24.0)
	_volume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_volume.focus_mode = Control.FOCUS_NONE
	column.add_child(_volume)
	return column

func _apply_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))  # bus 0 = Master

func _on_volume_changed(v: float) -> void:
	_apply_volume(v)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", v)
	cfg.save(SETTINGS_PATH)

func _toggle_fullscreen() -> void:
	var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _button(text: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(240.0, 40.0)
	btn.add_theme_font_override(&"font", font)
	btn.add_theme_font_size_override(&"font_size", 20)
	btn.pressed.connect(on_press)
	MenuStyle.apply(btn)
	return btn

## Godot is MIT: the notice must ship with the game. Short credit first, full text
## (incl. third-party notices, packed from web/LICENSES.txt) one click deeper.
func _build_credits() -> void:
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 120.0
	panel.offset_right = -120.0
	panel.offset_top = 80.0
	panel.offset_bottom = -80.0
	panel.add_theme_constant_override(&"separation", 24)
	panel.visible = false
	add_child(panel)
	_credits = panel

	var short := Label.new()
	short.text = "made with the Godot Engine\ngodotengine.org\n\nCopyright (c) 2014-present Godot Engine contributors\nCopyright (c) 2007-2014 Juan Linietsky, Ariel Manzur\nMIT license"
	short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	short.size_flags_vertical = Control.SIZE_EXPAND_FILL
	short.add_theme_font_override(&"font", font)
	short.add_theme_font_size_override(&"font_size", 20)
	panel.add_child(short)
	_short = short

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.visible = false
	panel.add_child(scroll)
	var text := Label.new()
	text.text = FileAccess.get_file_as_string("res://web/LICENSES.txt")  # packed via export include_filter
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override(&"font_size", 16)
	scroll.add_child(text)
	_full = scroll

	var more := _button("full license text", func() -> void: _show_full(true))
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_child(more)
	var back := _button("back", _on_credits_back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_child(back)
	_more_btn = more

func _show_credits(on: bool) -> void:
	_credits.visible = on
	_menu.visible = not on

func _show_full(on: bool) -> void:
	_full.visible = on
	_short.visible = not on
	_more_btn.visible = not on

func _on_credits_back() -> void:
	if _full.visible:
		_show_full(false)
	else:
		_show_credits(false)
