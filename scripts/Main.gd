extends Node

# ── Canvas layer stack (bottom → top) ──────────────────────────────────────────
# Every CanvasLayer.layer used in the game, in one place. The post-process at 8
# reads the screen below it, so anything under 8 is posterized into the world
# look; anything above 8 is drawn crisp on top. Layers marked (tscn) live in
# Main.tscn and are repeated here for reference only — keep the two in sync.
#
#   4   render        ocean, waves, floating items, paper boat   (tscn)
#   5   rain          rainstick streaks
#   6   goggle-lens   goggle edge warp; below dev-text so the text stays straight
#   7   dev-text      "meters from shore" overlay, posterized into the world
#   8   post-process  posterize + dither; reads everything below (tscn)
#   9   blind         blindness darkening
#   10  eye           eye-splash droplets
#   11  goggle        goggle tint
#   12  flash         wave-hit white flash
#   13  ui            face widget                                (tscn)
#   14  drown         drowning tunnel vignette
#   15  top-posterize gentle second posterize over the vignette
#   20  debug         debug panel                                (tscn)
#   60  menu          title screen
#   61  lost-and-found lost-and-found screen, over the menu
#   62  pause         Esc / P pause menu                         (PauseMenu)
#   128 cursor        software cursor                            (CursorManager)
const LAYER_RAIN: int            = 5
const LAYER_GOGGLE_LENS: int     = 6
const LAYER_BLIND: int           = 9
const LAYER_EYE: int             = 10
const LAYER_GOGGLE: int          = 11
const LAYER_FLASH: int           = 12
const LAYER_DROWN: int           = 14
const LAYER_TOP_POSTERIZE: int   = 15
const LAYER_MENU: int            = 60
const LAYER_LOST_AND_FOUND: int  = 61
const LAYER_PAUSE: int           = 62

const LAF_ROW_SIZE: Vector2 = Vector2(520.0, 72.0)
const FADE_TIME: float = 0.3  # menu screens fade in and out

# TeX Gyre Pagella, a free Palatino. Bundled so every platform shows the same type.
const FONT_REGULAR: Font = preload("res://assets/fonts/texgyrepagella-regular.otf")
const FONT_ITALIC: Font = preload("res://assets/fonts/texgyrepagella-italic.otf")

# "CLAIMED" tag on equipped lost and found items: Cutive Mono (SIL OFL), a typewriter face.
const CLAIMED_COLOR: Color = Color(0.55, 0.7, 0.72)
const FONT_CLAIMED: Font = preload("res://assets/fonts/CutiveMono-Regular.ttf")

const FloatingItem = preload("res://scripts/world/FloatingItem.gd")
const PaperBoat = preload("res://scripts/world/PaperBoat.gd")
const PauseMenu = preload("res://scripts/ui/PauseMenu.gd")
const MenuStyle = preload("res://scripts/ui/MenuStyle.gd")

# ── Item spawning ─────────────────────────────────────────────────────────────
# Distances from shore at which items appear (ahead of the player by SPAWN_AHEAD).
const SPAWN_AHEAD: float = 14.0
var _spawn_distances: Array[float] = []
var _active_items: Array[Node] = []
var _paper_boat: Node2D = null

# ── Persistent UI ─────────────────────────────────────────────────────────────
var _flash_rect: ColorRect = null
var _goggle_tint: ColorRect = null
var _goggle_lens: ColorRect = null
var _menu_layer: CanvasLayer = null

func _ready() -> void:
	_apply_font()
	_build_vfx()
	var pause := PauseMenu.new()
	pause.layer = LAYER_PAUSE
	pause.font = FONT_REGULAR
	pause.main_menu_requested.connect(_on_main_menu_requested)
	add_child(pause)
	SignalBus.game_ended.connect(_on_game_ended)
	SignalBus.wave_hit.connect(_on_wave_hit_flash)
	SignalBus.coughed.connect(func() -> void: _cough_left = COUGH_TIME)
	SignalBus.knocked_down.connect(func() -> void: _cough_left = COUGH_TIME)  # same heave
	_show_intro()

# Cough heave: the whole screen bobs up and down, slowly, easing out.
const COUGH_TIME: float = 1.6
const COUGH_HZ: float = 2.2      # bobs per second; kept slow
const COUGH_PX: float = 18.0
var _cough_left: float = 0.0

func _shake_screen(delta: float) -> void:
	var y: float = 0.0
	if _cough_left > 0.0:
		_cough_left = maxf(_cough_left - delta, 0.0)
		y = sin((COUGH_TIME - _cough_left) * COUGH_HZ * TAU) * COUGH_PX * (_cough_left / COUGH_TIME)
	# Only the world stack (below the post-process at 8) moves; HUD and shaders stay put.
	for child: Node in get_children():
		if child is CanvasLayer and (child as CanvasLayer).layer < 8:
			(child as CanvasLayer).offset.y = y

func _process(delta: float) -> void:
	_shake_screen(delta)
	if not GameManager.is_playing:
		return
	_update_item_spawns()
	_update_goggle_tint()
	_update_paper_boat()

# ── Goggle overlay ────────────────────────────────────────────────────────────

func _update_goggle_tint() -> void:
	if _goggle_tint:
		_goggle_tint.visible = ItemManager.is_enabled(&"goggles")
		_goggle_lens.visible = _goggle_tint.visible

# ── Paper boat companion ───────────────────────────────────────────────────────

func _update_paper_boat() -> void:
	var want: bool = ItemManager.is_enabled(&"paperboat")
	var have: bool = _paper_boat != null and is_instance_valid(_paper_boat)
	if want and not have:
		_paper_boat = PaperBoat.new()
		$RenderLayer.add_child(_paper_boat)
	elif not want and have:
		_paper_boat.queue_free()
		_paper_boat = null

# ── Item spawning ─────────────────────────────────────────────────────────────

func _generate_spawn_distances() -> void:
	_spawn_distances.clear()
	# Two items per run at random distances between 15 and 85 m.
	var positions: Array[float] = []
	while positions.size() < 2:
		var d: float = randf_range(15.0, 85.0)
		var ok: bool = true
		for p: float in positions:
			if absf(p - d) < 15.0:
				ok = false
				break
		if ok:
			positions.append(d)
	_spawn_distances = positions

func _update_item_spawns() -> void:
	var i: int = 0
	while i < _spawn_distances.size():
		if GameManager.distance + SPAWN_AHEAD >= _spawn_distances[i]:
			_spawn_item_at(_spawn_distances[i])
			_spawn_distances.remove_at(i)
		else:
			i += 1

func _spawn_item_at(shore_dist: float) -> void:
	var id: StringName = ItemManager.pick_for_spawn()
	if id == &"":
		return
	var item := FloatingItem.new()
	item.item_id = id
	item.distance_from_shore = shore_dist
	item.lateral = randf_range(-1.5, 1.5)
	# Draw on the ocean render layer, above WaveRenderer2D so it sits on the water.
	$RenderLayer.add_child(item)
	_active_items.append(item)

func _clear_items() -> void:
	for item: Node in _active_items:
		if is_instance_valid(item):
			item.queue_free()
	_active_items.clear()
	_spawn_distances.clear()
	if _paper_boat != null and is_instance_valid(_paper_boat):
		_paper_boat.queue_free()
		_paper_boat = null

# ── Intro ─────────────────────────────────────────────────────────────────────

# ~4s title card on first load. The fading text keeps the black screen from reading
# as frozen; the menu appears underneath as the card fades out.
func _show_intro() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LAYER_MENU + 1
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := Label.new()
	title.text = "salt on my eyelids again.."
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", FONT_ITALIC)
	title.add_theme_font_size_override(&"font_size", 32)
	title.modulate.a = 0.0
	layer.add_child(title)
	var t := create_tween()
	t.tween_property(title, "modulate:a", 1.0, 1.8)
	t.tween_interval(1.4)
	t.tween_callback(_show_menu)
	t.tween_property(bg, "modulate:a", 0.0, 0.8)
	t.parallel().tween_property(title, "modulate:a", 0.0, 0.8)
	t.tween_callback(layer.queue_free)
	# Hidden skip: any click jumps straight to the menu. No on-screen hint, on purpose.
	bg.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			t.kill()
			_show_menu()
			layer.queue_free())

# ── Menu ──────────────────────────────────────────────────────────────────────

func _show_menu(end_msg: String = "", epitaph: String = "") -> void:
	if _menu_layer and is_instance_valid(_menu_layer):
		_menu_layer.queue_free()

	var font := FONT_REGULAR

	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = LAYER_MENU
	add_child(_menu_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.88)
	bg.anchor_right  = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter  = Control.MOUSE_FILTER_STOP
	_menu_layer.add_child(bg)

	var center := Control.new()
	center.anchor_right  = 1.0
	center.anchor_bottom = 1.0
	center.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(center)

	var top_offset: float = 0.42
	if end_msg != "":
		var end_label := Label.new()
		end_label.text = end_msg
		end_label.anchor_left   = 0.5
		end_label.anchor_right  = 0.5
		end_label.anchor_top    = 0.32
		end_label.anchor_bottom = 0.32
		end_label.offset_left   = -200.0
		end_label.offset_right  =  200.0
		end_label.offset_top    = -20.0
		end_label.offset_bottom =  20.0
		end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_label.add_theme_font_override(&"font", font)
		end_label.add_theme_font_size_override(&"font_size", 26)
		center.add_child(end_label)
		top_offset = 0.48

	if epitaph != "":
		var ep_label := Label.new()
		ep_label.text = epitaph
		ep_label.anchor_left   = 0.5
		ep_label.anchor_right  = 0.5
		ep_label.anchor_top    = 0.40
		ep_label.anchor_bottom = 0.40
		ep_label.offset_left   = -360.0
		ep_label.offset_right  =  360.0
		ep_label.offset_top    = -30.0
		ep_label.offset_bottom =  70.0
		ep_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ep_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ep_label.add_theme_font_override(&"font", FONT_ITALIC)
		ep_label.add_theme_font_size_override(&"font_size", 18)
		ep_label.modulate = Color(0.82, 0.82, 0.82)
		center.add_child(ep_label)
		top_offset = 0.60

	var btn_ocean := _make_menu_button("go to the ocean", font)
	btn_ocean.anchor_top    = top_offset
	btn_ocean.anchor_bottom = top_offset
	btn_ocean.offset_top    = -20.0
	btn_ocean.offset_bottom =  20.0
	btn_ocean.pressed.connect(_on_go_to_ocean)
	center.add_child(btn_ocean)

	var btn_laf := _make_menu_button("lost and found", font)
	btn_laf.anchor_top    = top_offset + 0.09
	btn_laf.anchor_bottom = top_offset + 0.09
	btn_laf.offset_top    = -20.0
	btn_laf.offset_bottom =  20.0
	btn_laf.pressed.connect(_show_lost_and_found)
	center.add_child(btn_laf)

	if not OS.has_feature("web"):  # quit() just kills the canvas in a browser
		var btn_quit := _make_menu_button("quit", font)
		btn_quit.anchor_top    = top_offset + 0.18
		btn_quit.anchor_bottom = top_offset + 0.18
		btn_quit.offset_top    = -20.0
		btn_quit.offset_bottom =  20.0
		btn_quit.pressed.connect(func() -> void: get_tree().quit())
		center.add_child(btn_quit)
	_fade_in(_menu_layer)

func _on_go_to_ocean() -> void:
	if _menu_layer and is_instance_valid(_menu_layer):
		_fade_out(_menu_layer)
		_menu_layer = null
	_clear_items()
	get_tree().call_group(&"waves", &"queue_free")  # leftovers from the last run
	_generate_spawn_distances()
	GameManager.reset()  # each system resets itself on SignalBus.game_reset

# Quit a run from the pause menu. No ending is recorded.
func _on_main_menu_requested() -> void:
	GameManager.abandon_run()
	_clear_items()
	get_tree().call_group(&"waves", &"queue_free")
	_show_menu()

func _make_menu_button(txt: String, font: Font) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.anchor_left   = 0.5
	btn.anchor_right  = 0.5
	btn.add_theme_font_override(&"font", font)
	btn.add_theme_font_size_override(&"font_size", 20)
	btn.offset_left   = -120.0
	btn.offset_right  =  120.0
	MenuStyle.apply(btn)
	return btn

# CanvasLayers have no modulate, so fade their top-level controls.
func _fade_in(layer: CanvasLayer) -> void:
	for c: Control in layer.get_children():
		c.modulate.a = 0.0
		c.create_tween().tween_property(c, "modulate:a", 1.0, FADE_TIME)

# Fades, then frees the layer.
func _fade_out(layer: CanvasLayer) -> void:
	var t := layer.create_tween().set_parallel()
	for c: Control in layer.get_children():
		t.tween_property(c, "modulate:a", 0.0, FADE_TIME)
	t.chain().tween_callback(layer.queue_free)
	var blocker := Control.new()  # swallows clicks so nothing fires twice mid-fade
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(blocker)

# ── Lost and Found ────────────────────────────────────────────────────────────

func _show_lost_and_found() -> void:
	var font := FONT_REGULAR

	var laf_layer := CanvasLayer.new()
	laf_layer.layer = LAYER_LOST_AND_FOUND
	add_child(laf_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.06, 0.96)
	bg.anchor_right  = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter  = Control.MOUSE_FILTER_STOP
	laf_layer.add_child(bg)

	var root := Control.new()
	root.anchor_right  = 1.0
	root.anchor_bottom = 1.0
	root.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	laf_layer.add_child(root)

	var title := Label.new()
	title.text = "lost and found"
	title.anchor_left   = 0.5
	title.anchor_right  = 0.5
	title.anchor_top    = 0.12
	title.anchor_bottom = 0.12
	title.offset_left   = -200.0
	title.offset_right  =  200.0
	title.offset_top    = -20.0
	title.offset_bottom =  20.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", font)
	title.add_theme_font_size_override(&"font_size", 28)
	root.add_child(title)

	var list := GridContainer.new()
	list.columns = 3
	list.set_anchors_preset(Control.PRESET_CENTER)
	list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	list.grow_vertical = Control.GROW_DIRECTION_BOTH
	list.add_theme_constant_override(&"h_separation", 48)
	list.add_theme_constant_override(&"v_separation", 28)
	root.add_child(list)

	var has_items: bool = false

	for id: StringName in ItemManager.CATALOG:
		if not ItemManager.is_collected(id):
			continue
		has_items = true
		list.add_child(_build_laf_entry(id, font))

	if not has_items:
		var empty := Label.new()
		empty.text = "nothing washed ashore yet."
		empty.anchor_left   = 0.5
		empty.anchor_right  = 0.5
		empty.anchor_top    = 0.45
		empty.anchor_bottom = 0.45
		empty.offset_left   = -200.0
		empty.offset_right  =  200.0
		empty.offset_top    = -16.0
		empty.offset_bottom =  16.0
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_override(&"font", font)
		empty.add_theme_font_size_override(&"font_size", 18)
		root.add_child(empty)

	var btn_back := _make_menu_button("back", font)
	btn_back.anchor_top    = 0.82
	btn_back.anchor_bottom = 0.82
	btn_back.offset_top    = -20.0
	btn_back.offset_bottom =  20.0
	btn_back.pressed.connect(_fade_out.bind(laf_layer), CONNECT_ONE_SHOT)
	var esc := Shortcut.new()
	var esc_key := InputEventKey.new()
	esc_key.keycode = KEY_ESCAPE
	esc.events = [esc_key]
	btn_back.shortcut = esc
	btn_back.shortcut_in_tooltip = false
	root.add_child(btn_back)
	_fade_in(laf_layer)

# The whole row is one toggle button; everything on it is display only.
func _build_laf_entry(id: StringName, font: Font) -> Button:
	var info: Dictionary = ItemManager.CATALOG[id]
	var row := Button.new()
	row.toggle_mode = true
	row.button_pressed = ItemManager.is_enabled(id)
	row.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS  # react on press, not release
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = LAF_ROW_SIZE
	MenuStyle.add_sounds(row)
	# state -> background alpha: hover brightens, equipped stays lit.
	var shades: Dictionary = {&"normal": 0.0, &"hover": 0.09, &"pressed": 0.14, &"hover_pressed": 0.22}
	for state: StringName in shades:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.7, 0.85, 1.0, shades[state])
		box.set_corner_radius_all(6)
		row.add_theme_stylebox_override(state, box)

	var tex_path: String = info["sprite"]
	if ResourceLoader.exists(tex_path):
		var icon := TextureRect.new()
		icon.texture = load(tex_path)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(12.0, 12.0)
		icon.size = Vector2(60.0, 48.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)

	var name_label := Label.new()
	name_label.text = info["name"]
	name_label.position = Vector2(88.0, 10.0)
	name_label.add_theme_font_override(&"font", font)
	name_label.add_theme_font_size_override(&"font_size", 20)
	row.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = info["description"]
	desc_label.position = Vector2(88.0, 40.0)
	desc_label.add_theme_font_override(&"font", font)
	desc_label.add_theme_font_size_override(&"font_size", 15)
	desc_label.modulate = Color(0.7, 0.7, 0.7)
	row.add_child(desc_label)

	# Rubber-stamp look: boxed, slightly crooked, a little faded.
	var claimed := PanelContainer.new()
	var stamp_box := StyleBoxFlat.new()
	stamp_box.bg_color = Color(CLAIMED_COLOR, 0.06)
	stamp_box.set_border_width_all(2)
	stamp_box.border_color = CLAIMED_COLOR
	stamp_box.set_corner_radius_all(3)
	stamp_box.set_content_margin_all(5.0)
	stamp_box.content_margin_left = 10.0
	stamp_box.content_margin_right = 10.0
	claimed.add_theme_stylebox_override(&"panel", stamp_box)
	claimed.visible = row.button_pressed
	claimed.position = Vector2(LAF_ROW_SIZE.x - 170.0, 16.0)
	claimed.rotation_degrees = -6.0
	claimed.modulate.a = 0.85
	claimed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	claimed.resized.connect(func() -> void: claimed.pivot_offset = claimed.size * 0.5)
	var stamp_text := Label.new()
	stamp_text.text = "CLAIMED"
	stamp_text.add_theme_font_override(&"font", FONT_CLAIMED)
	stamp_text.add_theme_font_size_override(&"font_size", 21)
	stamp_text.add_theme_color_override(&"font_color", CLAIMED_COLOR)
	stamp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	claimed.add_child(stamp_text)
	row.add_child(claimed)

	row.toggled.connect(func(on: bool) -> void:
		ItemManager.set_enabled(id, on)
		claimed.visible = on)

	return row

# ── Game lifecycle ────────────────────────────────────────────────────────────

func _on_game_ended(ending: StringName) -> void:
	_clear_items()
	await get_tree().create_timer(1.8).timeout
	var msg: String = Endings.message_for(ending)
	if ending == &"drown":
		AudioManager.play_elegy_loop()
	_show_menu(msg, Endings.epitaph_for(ending))

# ── VFX & world ───────────────────────────────────────────────────────────────

func _on_wave_hit_flash(wave_data: WaveData) -> void:
	var eff_h: float = WavePhysics.effective_height(wave_data.height, GameManager.water_level())
	if WavePhysics.wave_category(eff_h, GameManager.player_height()) < 2:
		return
	if not _flash_rect:
		return
	_flash_rect.size = get_viewport().get_visible_rect().size
	_flash_rect.color.a = 0.88
	var tween := create_tween()
	tween.tween_property(_flash_rect, "color:a", 0.0, 0.45)

func _build_vfx() -> void:
	# Rainstick rain — above the ocean, below the post-process shader so the
	# streaks get posterized into the world look. Toggles itself on the item.
	var rain_layer := CanvasLayer.new()
	rain_layer.layer = LAYER_RAIN
	add_child(rain_layer)
	var rain := CPUParticles2D.new()
	rain.set_script(preload("res://scripts/ui/RainEffect.gd"))
	rain_layer.add_child(rain)

	# Drowning tunnel vignette — above the post-process shader (layer 8) and the
	# other overlays, so it's a crisp tunnel laid over the finished image.
	var drown_layer := CanvasLayer.new()
	drown_layer.layer = LAYER_DROWN
	add_child(drown_layer)
	var drown_rect := ColorRect.new()
	drown_rect.set_script(preload("res://scripts/ui/DrownVignette.gd"))
	drown_layer.add_child(drown_rect)

	# A gentle second posterize pass over the vignette — far fewer bands than the
	# main post-process, just enough to give the smooth tunnel a little grain.
	var top_pp_layer := CanvasLayer.new()
	top_pp_layer.layer = LAYER_TOP_POSTERIZE
	add_child(top_pp_layer)
	var top_pp_rect := ColorRect.new()
	top_pp_rect.set_script(preload("res://scripts/rendering/PostProcess.gd"))
	var top_pp_mat := ShaderMaterial.new()
	top_pp_mat.shader = preload("res://assets/shaders/post_process.gdshader")
	top_pp_mat.set_shader_parameter(&"posterize_levels", 24.0)
	top_pp_mat.set_shader_parameter(&"dither_strength", 0.03)
	top_pp_rect.material = top_pp_mat
	top_pp_layer.add_child(top_pp_rect)

	var eye_layer := CanvasLayer.new()
	eye_layer.layer = LAYER_EYE
	add_child(eye_layer)
	var eye_rect := ColorRect.new()
	eye_rect.set_script(preload("res://scripts/ui/EyeEffect.gd"))
	eye_layer.add_child(eye_rect)

	var blind_layer := CanvasLayer.new()
	blind_layer.layer = LAYER_BLIND
	add_child(blind_layer)
	var blind_rect := ColorRect.new()
	blind_rect.set_script(preload("res://scripts/ui/BlindOverlay.gd"))
	blind_layer.add_child(blind_rect)

	var flash_layer := CanvasLayer.new()
	flash_layer.layer = LAYER_FLASH
	add_child(flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(0.92, 0.94, 0.97, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(_flash_rect)

	# Goggle tint — teal overlay, visible only when goggles are enabled.
	var goggle_layer := CanvasLayer.new()
	goggle_layer.layer = LAYER_GOGGLE
	add_child(goggle_layer)
	_goggle_tint = ColorRect.new()
	_goggle_tint.color = Color(0.08, 0.52, 0.70, 0.5)
	_goggle_tint.anchor_right  = 1.0
	_goggle_tint.anchor_bottom = 1.0
	_goggle_tint.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	_goggle_tint.visible = false
	goggle_layer.add_child(_goggle_tint)

	var lens_layer := CanvasLayer.new()
	lens_layer.layer = LAYER_GOGGLE_LENS
	add_child(lens_layer)
	_goggle_lens = ColorRect.new()
	_goggle_lens.set_script(preload("res://scripts/rendering/PostProcess.gd"))  # full-rect, ignores mouse
	var lens_mat := ShaderMaterial.new()
	lens_mat.shader = preload("res://assets/shaders/goggle_lens.gdshader")
	_goggle_lens.material = lens_mat
	_goggle_lens.visible = false
	lens_layer.add_child(_goggle_lens)

func _apply_font() -> void:
	await get_tree().process_frame
	_set_font_recursive(get_tree().root, FONT_REGULAR)

func _set_font_recursive(node: Node, font: Font) -> void:
	if node is Label:
		(node as Label).add_theme_font_override(&"font", font)
	for child in node.get_children():
		_set_font_recursive(child, font)
