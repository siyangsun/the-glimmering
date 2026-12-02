extends Control

const FloatingItem = preload("res://scripts/world/FloatingItem.gd")

@onready var _label: Label = $Label

var _max_wave_h: float = 0.0
var _expanded: bool = false
var _toggle_btn: Button
var _wave_btns: Array[Button] = []
var _item_panel: Control = null
var _speed_btn: Button
var _timer_label: Label
const SPEEDS: Array[float] = [1.0, 2.0, 4.0, 8.0]

func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	SignalBus.wave_hit.connect(_on_wave_hit)
	_label.add_theme_font_size_override(&"font_size", 14)
	_label.visible = false
	_add_toggle_button()
	_add_wave_buttons()
	_add_item_section()
	_add_speed_button()

func _add_toggle_button() -> void:
	_toggle_btn = Button.new()
	_toggle_btn.text = "DEBUG ▶"
	_toggle_btn.anchor_left   = 1.0
	_toggle_btn.anchor_right  = 1.0
	_toggle_btn.anchor_top    = 0.0
	_toggle_btn.anchor_bottom = 0.0
	_toggle_btn.offset_left   = -200.0
	_toggle_btn.offset_right  = -12.0
	_toggle_btn.offset_top    = 12.0
	_toggle_btn.offset_bottom = 42.0
	_toggle_btn.pressed.connect(_on_toggle)
	add_child(_toggle_btn)

func _on_toggle() -> void:
	_expanded = not _expanded
	_toggle_btn.text = "DEBUG ▼" if _expanded else "DEBUG ▶"
	_label.visible = _expanded
	for btn: Button in _wave_btns:
		btn.visible = _expanded
	if _item_panel:
		_item_panel.visible = _expanded
	_speed_btn.visible = _expanded
	_timer_label.visible = _expanded
	queue_redraw()

func _on_wave_hit(data: WaveData) -> void:
	_max_wave_h = maxf(_max_wave_h, WavePhysics.effective_height(data.height, GameManager.water_level()))

func _process(_delta: float) -> void:
	if not _expanded:
		return
	queue_redraw()
	_timer_label.text = "run: %.0fs   still: %.0fs   sun: %s" % [GameManager.run_time, GameManager._still_time, "on" if GameManager.sunbeam_active else "off"]
	var eyes: String    = "%.0f" % ImpairmentSystem.eyes_value
	var ears: String    = "[X]" if ImpairmentSystem.ears_impaired else " ok"
	var nose: String    = "[X]" if ImpairmentSystem.nose_impaired else " ok"
	var drown: String   = str(int(DrownMeter.value * 100.0)) + "%"
	var stagger: String = str(int(StaggerSystem.value * 100.0)) + "%"
	var down: String    = " [DOWN]" if StaggerSystem.is_knocked_down else ""
	var water: String   = "%.2fm" % GameManager.water_level()
	_label.text = (
		"dist:     %.1fm / 100m\n"
		+ "water:    %s\n"
		+ "drown:    %s\n"
		+ "stagger:  %s%s\n"
		+ "eyes:     %s / 100\n"
		+ "max wave: %.2fm\n"
		+ "ears:%s  nose:%s"
	) % [GameManager.distance, water, drown, stagger, down, eyes, _max_wave_h, ears, nose]

func _draw() -> void:
	if not _expanded:
		return
	var rect: Rect2 = _label.get_rect()
	rect.size = _label.get_minimum_size()  # hug the text rather than the full label rect
	if rect.size == Vector2.ZERO:
		return
	# Hug the height, but roughly double the width, extended rightward.
	var padded: Rect2 = rect.grow_individual(6.0, 6.0, rect.size.x + 6.0, 6.0)
	draw_rect(padded, Color(0.0, 0.0, 0.0, 0.55))
	draw_rect(padded, Color(1.0, 1.0, 1.0, 1.0), false, 1.0)

func _add_wave_buttons() -> void:
	var labels: Array[String] = ["small (25%)", "medium (70%)", "tall (92%)"]
	var fracs:  Array[float]  = [0.25, 0.70, 0.92]
	for i in range(3):
		var btn := Button.new()
		btn.text = labels[i]
		btn.visible = false
		btn.anchor_left   = 1.0
		btn.anchor_right  = 1.0
		btn.anchor_top    = 0.0
		btn.anchor_bottom = 0.0
		btn.offset_left   = -200.0
		btn.offset_right  = -12.0
		btn.offset_top    = 228.0 + float(i) * 36.0
		btn.offset_bottom = 258.0 + float(i) * 36.0
		var f: float = fracs[i]
		btn.pressed.connect(func() -> void: _spawn_wave_frac(f))
		add_child(btn)
		_wave_btns.append(btn)

func _spawn_wave_frac(eff_h_frac: float) -> void:
	var spawner: Node = get_tree().root.find_child("WaveSpawner", true, false)
	if spawner:
		spawner.spawn_wave_eff_frac(eff_h_frac)

# ── Item spawn section ────────────────────────────────────────────────────────

func _add_item_section() -> void:
	const BTN_SIZE: float  = 56.0
	const PAD: float       = 8.0
	const HEADER_H: float  = 20.0
	const SECTION_TOP: float = 346.0  # below last wave button (bottom=330)

	var ids: Array = ItemManager.CATALOG.keys()
	if ids.is_empty():
		return

	var count: int = ids.size()
	var panel_w: float = PAD + float(count) * BTN_SIZE + float(count - 1) * PAD + PAD
	var panel_h: float = PAD + HEADER_H + PAD + BTN_SIZE + PAD

	var style := StyleBoxFlat.new()
	style.bg_color    = Color(0.0, 0.0, 0.0, 0.55)
	style.border_width_left   = 1
	style.border_width_right  = 1
	style.border_width_top    = 1
	style.border_width_bottom = 1
	style.border_color = Color(1.0, 1.0, 1.0, 1.0)

	var panel := Panel.new()
	panel.visible       = false
	panel.anchor_left   = 1.0
	panel.anchor_right  = 1.0
	panel.anchor_top    = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left   = -(panel_w + 12.0)
	panel.offset_right  = -12.0
	panel.offset_top    = SECTION_TOP
	panel.offset_bottom = SECTION_TOP + panel_h
	panel.add_theme_stylebox_override(&"panel", style)
	add_child(panel)
	_item_panel = panel

	var header := Label.new()
	header.text     = "spawn item"
	header.position = Vector2(PAD, PAD)
	header.size     = Vector2(panel_w - PAD * 2.0, HEADER_H)
	header.add_theme_font_size_override(&"font_size", 11)
	panel.add_child(header)

	for i: int in ids.size():
		var id: StringName       = ids[i]
		var info: Dictionary     = ItemManager.CATALOG[id]
		var tex_path: String     = info["sprite"]
		var captured_id: StringName = id
		var bx: float = PAD + float(i) * (BTN_SIZE + PAD)
		var by: float = PAD + HEADER_H + PAD

		if ResourceLoader.exists(tex_path):
			var tex_btn := TextureButton.new()
			tex_btn.texture_normal = load(tex_path)
			tex_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tex_btn.stretch_mode   = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			tex_btn.position       = Vector2(bx, by)
			tex_btn.size           = Vector2(BTN_SIZE, BTN_SIZE)
			tex_btn.tooltip_text   = info["name"]
			tex_btn.pressed.connect(func() -> void: _spawn_item_debug(captured_id))
			panel.add_child(tex_btn)
		else:
			var btn := Button.new()
			btn.text     = info["name"]
			btn.position = Vector2(bx, by)
			btn.size     = Vector2(BTN_SIZE, BTN_SIZE)
			btn.pressed.connect(func() -> void: _spawn_item_debug(captured_id))
			panel.add_child(btn)

func _spawn_item_debug(id: StringName) -> void:
	var main: Node = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var render_layer: Node = main.get_node_or_null("RenderLayer")
	if not render_layer:
		return
	var dist: float = GameManager.distance + 5.0
	var item := FloatingItem.new()
	item.item_id = id
	item.distance_from_shore = dist
	item.lateral = randf_range(-1.5, 1.5)
	render_layer.add_child(item)

# ── Fast forward ──────────────────────────────────────────────────────────────

func _add_speed_button() -> void:
	_speed_btn = Button.new()
	_speed_btn.text = "speed: 1x"
	_speed_btn.visible = false
	_speed_btn.anchor_left  = 1.0
	_speed_btn.anchor_right = 1.0
	_speed_btn.offset_left   = -200.0
	_speed_btn.offset_right  = -12.0
	_speed_btn.offset_top    = 456.0
	_speed_btn.offset_bottom = 486.0
	_speed_btn.pressed.connect(_cycle_speed)
	add_child(_speed_btn)
	_timer_label = Label.new()
	_timer_label.visible = false
	_timer_label.anchor_left  = 1.0
	_timer_label.anchor_right = 1.0
	_timer_label.offset_left  = -200.0
	_timer_label.offset_right = -12.0
	_timer_label.offset_top   = 492.0
	_timer_label.add_theme_font_size_override(&"font_size", 14)
	add_child(_timer_label)

func _cycle_speed() -> void:
	var i: int = SPEEDS.find(Engine.time_scale)
	Engine.time_scale = SPEEDS[(i + 1) % SPEEDS.size()]
	_speed_btn.text = "speed: %dx" % int(Engine.time_scale)
