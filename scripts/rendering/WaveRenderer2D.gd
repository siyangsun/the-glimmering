extends Node2D

const _WATER_TEX: Texture2D = preload("res://assets/textures/water1.png")

const SKY_TOP:     Color = Color(0.78, 0.80, 0.82)
const SKY_HORIZON: Color = Color(0.38, 0.41, 0.45)

# Tint applied to water texture — keeps the palette cohesive.
const OCEAN_TINT:  Color = Color(0.75, 0.88, 1.00, 1.0)
const WAVE_TINT:   Color = Color(0.18, 0.38, 0.62, 1.0)

# Horizon haze: ocean surface and distant waves fade toward this grey.
const OCEAN_HORIZON_BLEND: float = 0.65  # max blend toward SKY_HORIZON at waterline
const WAVE_HORIZON_BLEND: float  = 0.55  # max blend for waves at spawn distance
const WAVE_FADE_DIST: float      = 0.25  # t_progress fraction where fade reaches zero

# Foam band that slides down the wave from t=0.5 to impact
const FOAM_START_T: float      = 0.75
const FOAM_HEIGHT_FRAC: float  = 0.25   # foam band height as fraction of wave height
const N_FOAM_STRIPS: int       = 32
const FOAM_JITTER_FREQ: float  = 8.5    # horizontal oscillations across wave width
const FOAM_JITTER_FREQ2: float = 19.0   # second frequency layered in for irregularity
const FOAM_JITTER_SPEED: float = 5.5    # animation speed
const FOAM_JITTER_AMP: float   = 0.42   # fraction of foam_h for top-edge wobble
const FOAM_COL: Color          = Color(0.96, 0.98, 1.00, 0.92)
const FOAM_SHADOW_COL: Color   = Color(0.04, 0.07, 0.14, 0.60)
const FOAM_SHADOW_FRAC: float  = 0.20   # dark gradient height below foam band

# Wave texture jitter
const WAVE_JITTER_AMP: float   = 0.06   # horizontal wobble
const WAVE_JITTER_V_AMP: float = 0.8    # vertical wobble (ripple)
const WAVE_JITTER_FREQ: float  = 3.0
const WAVE_JITTER_SPEED: float = 0.3

# Perspective floor strips — more = smoother curves near the horizon.
const N_STRIPS: int = 80
# Horizontal UV pan (in texture-widths). Negative = shift left.
const WATER_PAN_U: float    = -1.5
# >1 zooms out (shows more texture); 1.3 = 30% further out than physical.
const WATER_ZOOM: float     = 4.0
# X-axis jitter: sine wave varying per strip row, animated over time.
const WATER_JITTER_AMP: float   = 0.08   # UV units; tweak for more/less wobble
const WATER_JITTER_FREQ: float  = 6.0    # oscillations across the water height
const WATER_JITTER_SPEED: float = 0.4    # animation speed (UV units / s)

const _SPLASH_GRAVITY: float    = 900.0  # px/s² downward pull
const _SPLASH_FADE_RATE: float  = 0.65   # alpha units per second
const _SPLASH_COLOR: Color      = Color(0.96, 0.98, 1.00)

var _splash_blobs: Array = []

# Rain ripples on the calm water. Drawn under the waves (so a passing wave hides
# them), projected onto the water plane — bigger up close, smaller far off. A few
# nearby, many more small flat ones in the distance. Spawned with the rainstick.
const _RIPPLE_LIFE: float         = 0.9    # seconds per ripple
const _RIPPLE_MAX_R: float        = 0.30   # world metres — fully expanded ring radius
const _RIPPLE_MIN_DIST: float     = 1.2    # metres ahead of the player
const _RIPPLE_MAX_DIST: float     = 6.0
const _RIPPLE_FAR_DIST: float     = 25.0
const _RIPPLE_FAR_CHANCE: float   = 0.75   # share of spawns landing beyond MAX_DIST
# Vertical squash follows the viewing foreshortening (eye_y / dist), so far/small
# ripples read as thin flat ellipses and near ones are rounder.
const _RIPPLE_SQUASH_MIN: float   = 0.06   # farthest / flattest
const _RIPPLE_SQUASH_MAX: float   = 0.5    # nearest / roundest
const _RIPPLE_MAX_COUNT: int      = 50
const _RIPPLE_INTERVAL_MIN: float = 0.015
const _RIPPLE_INTERVAL_MAX: float = 0.05
const _RIPPLE_COLOR: Color        = Color(0.85, 0.92, 1.0)

# Sand underfoot at the start: a gradient on the bottom of the screen that slides
# out of view as the player wades off the shore.
const _SAND_COLOR: Color      = Color(0.84, 0.73, 0.46)
const _SAND_GONE_DIST: float  = 10.0  # metres from shore where it has fully left
const _SAND_HEIGHT_FRAC: float = 0.42  # of viewport height, at the shoreline
const _SAND_ALPHA: float      = 0.85  # at the very bottom
const _SAND_MID_ALPHA: float  = 0.40  # halfway up the gradient; higher = fades more evenly

# Footstep puddles: big ripples centred just below the screen, on the stepping side,
# so their upper arcs spread into view. Only in the first few metres. Share the rain ripples' update and drawing.
const _STEP_MAX_DIST: float   = 5.0   # metres from shore
const _STEP_LIFE: float       = 1.1
const _STEP_RADIUS_FRAC: float = 0.20  # of viewport width, fully expanded
const _STEP_SIDE_FRAC: float  = 0.17  # left/right of centre, of viewport width
const _STEP_Y_FRAC: float     = 1.05  # centre, of viewport height; > 1 is off screen

# Stopped watch: the world dims as the run goes on.
const _WATCH_DARK_TIME: float = 150.0  # seconds to reach full dimming
const _WATCH_DARK_MAX: float  = 0.55

# Lighthouse: once unlocked, a faint beam crosses the far water and picks out the
# crests of distant waves.
const _BEAM_PERIOD: float      = 9.0   # seconds between sweeps
const _BEAM_SWEEP: float       = 4.0   # seconds a sweep takes to cross
const _LIGHTHOUSE_COLOR: Color = Color(0.72, 0.85, 1.0)  # cold
const _SUN_X: float            = 0.65  # sunbeam's fixed spot, fraction of screen width
const _SUN_BOOST: float        = 2.5   # static beam needs more punch than a passing sweep
const _SUN_RADIUS: float       = 46.0  # px, outer edge of the blur
const _SUN_RISE: float         = 0.33  # start height above the horizon, fraction of sky height
const _SUN_LOG_K: float        = 9.0   # higher = holds brightness longer, then falls harder
const _SUN_COLOR: Color        = Color(1.0, 0.9, 0.6)    # warm
const _BEAM_ALPHA: float       = 0.16  # on the water
const _BEAM_CREST_ALPHA: float = 0.75  # on wave crests
const _BEAM_MIN_DIST: float    = 6.0   # metres; nearer waves need no help
const _BEAM_FADE_IN: float     = 0.25  # per second, when first unlocked

var _beam_strength: float = 0.0
var _sun_in: float = 0.0  # sunbeam fade-in, separate from its distance fade
var _beam_color: Color = _LIGHTHOUSE_COLOR

var _ripples: Array = []
var _ripple_timer: float = 0.0

# SKY_HORIZON dimmed by the current distance-based darkening; the water haze and
# wave far-fade blend toward this so the horizon has no brightness seam.
var _horizon_col: Color = SKY_HORIZON

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	SignalBus.wave_hit.connect(_on_wave_hit_splash)
	SignalBus.foot_landed.connect(_on_foot_landed)

func _on_wave_hit_splash(wave_data: WaveData) -> void:
	var unsubmerged_h: float = GameManager.unsubmerged_height()
	var spray: bool = wave_data.height < 0.5 * unsubmerged_h  # small wave: a light mist, not a splash
	var vp: Rect2  = get_viewport_rect()
	var vw: float  = vp.size.x
	var vh: float  = vp.size.y
	# norm_strength: 0 at the minimum threshold, 1 at 2× unsubmerged height.
	var norm: float = 0.0 if spray else clampf((wave_data.height - 0.5 * unsubmerged_h) / (1.5 * unsubmerged_h), 0.0, 1.0)
	var n: int = randi_range(3, 6) if spray else int(randf_range(5.0, 10.0) + norm * 14.0)
	for i in range(n):
		var speed: float  = randf_range(150.0, 300.0) if spray else randf_range(200.0, 450.0) + norm * 500.0
		var spread: float = randf_range(-0.55, 0.55)
		_splash_blobs.append({
			"px":    vw * 0.5 + randf_range(-vw * 0.30, vw * 0.30),
			"py":    vh * randf_range(0.78, 0.96),
			"vx":    sin(spread) * speed,
			"vy":    -cos(spread) * speed,
			"r":     randf_range(4.0, 9.0) if spray else randf_range(7.0, 18.0) + norm * 10.0,
			"alpha": randf_range(0.65, 1.0),
		})

func _process(delta: float) -> void:
	var i: int = _splash_blobs.size() - 1
	while i >= 0:
		var b: Dictionary = _splash_blobs[i]
		b["vy"] += _SPLASH_GRAVITY * delta
		b["px"] += b["vx"] * delta
		b["py"] += b["vy"] * delta
		b["alpha"] -= _SPLASH_FADE_RATE * delta
		if b["alpha"] <= 0.0:
			_splash_blobs.remove_at(i)
		i -= 1
	_update_ripples(delta)
	var beam_target: float = 0.0
	var sun_on: bool = GameManager.sunbeam_active and GameManager.distance < GameManager.SUNBEAM_FADE_DIST
	_sun_in = move_toward(_sun_in, 1.0 if sun_on else 0.0, _BEAM_FADE_IN * delta)
	if sun_on:
		# Sits at its full height from the start and fades in; only distance moves it.
		beam_target = 1.0 - GameManager.distance / GameManager.SUNBEAM_FADE_DIST
		_beam_strength = beam_target
		_beam_color = _SUN_COLOR
	elif ItemManager.is_enabled(&"stoppedwatch") and GameManager.distance >= GameManager.LIGHTHOUSE_DIST:
		beam_target = 1.0
		_beam_color = _LIGHTHOUSE_COLOR
	_beam_strength = move_toward(_beam_strength, beam_target, _BEAM_FADE_IN * delta)
	var dim: float = 0.0
	if ItemManager.is_enabled(&"stoppedwatch"):
		dim = clampf(GameManager.run_time / _WATCH_DARK_TIME, 0.0, 1.0) * _WATCH_DARK_MAX
	modulate = Color(1.0 - dim, 1.0 - dim, 1.0 - dim)
	_apply_view_roll()
	queue_redraw()

# Camera roll: rotate the whole render layer about the screen centre. Scaled up just
# enough to keep the rotated corners covered (no 3D camera exists to do this for us).
func _apply_view_roll() -> void:
	var layer := get_parent() as CanvasLayer
	if layer == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var roll: float = GameManager.cam_roll
	var cover: float = 1.0 + absf(roll) * maxf(vp.x / vp.y, vp.y / vp.x) * 1.1
	var c: Vector2 = vp * 0.5
	layer.transform = Transform2D().translated(c) \
		* Transform2D(roll, Vector2(cover, cover), 0.0, Vector2.ZERO) \
		* Transform2D().translated(-c)

func _draw() -> void:
	var vp: Rect2       = get_viewport_rect()
	var vw: float       = vp.size.x
	var vh: float       = vp.size.y
	var focal: float    = WavePhysics.focal_length(vh)
	var horizon_px: float = vh * WavePhysics.HORIZON_Y_FRAC
	var eye_y: float    = _eye_height()

	var sky_pts := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(vw, 0.0),
		Vector2(vw, horizon_px), Vector2(0.0, horizon_px),
	])
	# Sky dims by up to 30% as the player wades farther from shore. The water haze
	# and wave far-fade share the darkened horizon (_horizon_col) to avoid a seam.
	var sky_dark: float = 0.3 * clampf(GameManager.distance / GameManager.GOAL_DISTANCE, 0.0, 1.0)
	var sky_top: Color = SKY_TOP.darkened(sky_dark)
	_horizon_col = SKY_HORIZON.darkened(sky_dark)
	var sky_cols := PackedColorArray([sky_top, sky_top, _horizon_col, _horizon_col])
	draw_polygon(sky_pts, sky_cols)
	_draw_sun(vw, horizon_px)
	_draw_water_surface(vw, vh, horizon_px, eye_y)
	_draw_sand(vw, vh)
	_draw_ripples(vw, focal, horizon_px, eye_y)
	var beam: Vector2 = _beam_state(vw)  # x position, strength
	_draw_beam(beam, vh, horizon_px)

	var waves: Array = get_tree().get_nodes_in_group(&"waves")
	waves.sort_custom(func(a: Node, b: Node) -> bool:
		return (a as Wave).dist_to_player() > (b as Wave).dist_to_player()
	)
	for w: Node in waves:
		_draw_wave(w as Wave, vw, vh, focal, horizon_px, eye_y)
		# Inside the loop so nearer waves still cover the lit crests behind them.
		_draw_lit_crest(w as Wave, beam, vw, vh, focal, horizon_px, eye_y)

	for b in _splash_blobs:
		draw_circle(Vector2(b["px"], b["py"]), b["r"],
			Color(_SPLASH_COLOR.r, _SPLASH_COLOR.g, _SPLASH_COLOR.b, b["alpha"]))

# ── Water surface ────────────────────────────────────────────────────────────

func _draw_water_surface(vw: float, vh: float, horizon_px: float, eye_y: float) -> void:
	var tex_size: float = float(_WATER_TEX.get_width())  # square texture
	var focal: float    = WavePhysics.focal_length(vh)
	var half_vw: float  = vw * 0.5
	var safe_eye: float = maxf(eye_y, 0.05)
	var time: float     = Time.get_ticks_msec() * 0.001

	# Depth-based warp: as water rises, near-horizon strips compress more.
	# compress_deep: how narrow top-of-water UV is at full submersion.
	var water_ratio: float = clampf(GameManager.water_level() / GameManager.STANDING_CAM_Y, 0.0, 1.0)

	for i in range(N_STRIPS):
		var t0: float = float(i)     / float(N_STRIPS)
		var t1: float = float(i + 1) / float(N_STRIPS)
		var y0: float = horizon_px + t0 * (vh - horizon_px)
		var y1: float = horizon_px + t1 * (vh - horizon_px)

		var py0: float   = maxf(y0 - horizon_px, 0.1)
		var py1: float   = maxf(y1 - horizon_px, 0.1)
		var dist0: float = safe_eye * focal / py0
		var dist1: float = safe_eye * focal / py1

		# Compress near-horizon strips more as player goes deeper.
		# factor = 1 at strip bottom, lerps down toward compress_deep at strip top.
		var compress_deep: float = lerpf(1.0, 0.15, water_ratio)
		var cf0: float = lerpf(compress_deep, 1.0, t0)
		var cf1: float = lerpf(compress_deep, 1.0, t1)

		# UV half-span with zoom and depth warp applied.
		var uh0: float = half_vw * dist0 / (focal * tex_size) * WATER_ZOOM * cf0
		var uh1: float = half_vw * dist1 / (focal * tex_size) * WATER_ZOOM * cf1
		var v0: float  = dist0 / tex_size
		var v1: float  = dist1 / tex_size

		# X-axis jitter: sine wave keyed to strip position + time.
		# Applied as a pan offset before the trapezoidal UV is laid out.
		var jitter0: float = sin(t0 * WATER_JITTER_FREQ + time * WATER_JITTER_SPEED) * WATER_JITTER_AMP
		var jitter1: float = sin(t1 * WATER_JITTER_FREQ + time * WATER_JITTER_SPEED) * WATER_JITTER_AMP
		var pan0: float = WATER_PAN_U + jitter0
		var pan1: float = WATER_PAN_U + jitter1

		var points := PackedVector2Array([
			Vector2(0.0, y0), Vector2(vw, y0),
			Vector2(vw,  y1), Vector2(0.0, y1),
		])
		var uvs := PackedVector2Array([
			Vector2(pan0 - uh0, v0), Vector2(pan0 + uh0, v0),
			Vector2(pan1 + uh1, v1), Vector2(pan1 - uh1, v1),
		])
		var h_top: float = (1.0 - t0) * (1.0 - t0) * OCEAN_HORIZON_BLEND
		var h_bot: float = (1.0 - t1) * (1.0 - t1) * OCEAN_HORIZON_BLEND
		var col_top: Color = OCEAN_TINT.lerp(_horizon_col, h_top)
		var col_bot: Color = OCEAN_TINT.lerp(_horizon_col, h_bot)
		var tint := PackedColorArray([col_top, col_top, col_bot, col_bot])
		draw_polygon(points, tint, uvs, _WATER_TEX)

func _draw_sand(vw: float, vh: float) -> void:
	var gone: float = GameManager.distance / _SAND_GONE_DIST
	if gone >= 1.0:
		return
	var height: float = vh * _SAND_HEIGHT_FRAC
	var top: float = vh - height * (1.0 - gone)  # slides down, off the bottom edge
	var mid: float = top + height * 0.5
	var clear := Color(_SAND_COLOR, 0.0)
	var faint := Color(_SAND_COLOR, _SAND_MID_ALPHA)
	var solid := Color(_SAND_COLOR, _SAND_ALPHA)
	draw_polygon(
		PackedVector2Array([Vector2(0.0, top), Vector2(vw, top), Vector2(vw, mid), Vector2(0.0, mid)]),
		PackedColorArray([clear, clear, faint, faint]))
	draw_polygon(
		PackedVector2Array([Vector2(0.0, mid), Vector2(vw, mid),
							Vector2(vw, top + height), Vector2(0.0, top + height)]),
		PackedColorArray([faint, faint, solid, solid]))

# ── Lighthouse ───────────────────────────────────────────────────────────────

# Log-shaped fade: holds its glow through the shallows, then drops away toward 50m.
func _sun_brightness() -> float:
	return log(1.0 + _SUN_LOG_K * _beam_strength) / log(1.0 + _SUN_LOG_K) * _sun_in

# Faint blurry ball over the sunbeam's spot. It sinks toward the horizon and fades
# with the beam (both follow _beam_strength), so it sets as you wade out.
func _draw_sun(vw: float, horizon_px: float) -> void:
	if _beam_color != _SUN_COLOR or _beam_strength <= 0.0:
		return
	var c := Vector2(vw * _SUN_X, horizon_px - _beam_strength * horizon_px * _SUN_RISE)
	for i: int in 14:  # stacked translucent discs, big and faint to small and denser
		var f: float = float(i) / 13.0
		draw_circle(c, _SUN_RADIUS * (1.0 - f * 0.85), Color(_SUN_COLOR, 0.035 * _sun_brightness()))

# Vector2(beam centre in px, strength 0..1). Strength is 0 between sweeps.
func _beam_state(vw: float) -> Vector2:
	if _beam_color == _SUN_COLOR:  # sunbeam: steady, no sweep
		return Vector2(vw * _SUN_X, _sun_brightness())
	var t: float = fmod(Time.get_ticks_msec() * 0.001, _BEAM_PERIOD) / _BEAM_SWEEP
	if t >= 1.0 or _beam_strength <= 0.0:
		return Vector2.ZERO
	return Vector2(lerpf(-0.2, 1.2, t) * vw, sin(t * PI) * _beam_strength)

# Narrow at the horizon, wider and fading to nothing toward the player.
func _draw_beam(beam: Vector2, vh: float, horizon_px: float) -> void:
	if beam.y <= 0.0:
		return
	var far_y: float = horizon_px
	var near_y: float = horizon_px + (vh - horizon_px) * 0.55
	var lit := Color(_beam_color, _BEAM_ALPHA * beam.y * (_SUN_BOOST if _beam_color == _SUN_COLOR else 1.0))
	var off := Color(_beam_color, 0.0)
	for side: float in [-1.0, 1.0]:
		draw_polygon(
			PackedVector2Array([Vector2(beam.x, far_y), Vector2(beam.x + side * 90.0, far_y),
				Vector2(beam.x + side * 300.0, near_y), Vector2(beam.x, near_y)]),
			PackedColorArray([lit, off, off, off]))

func _draw_lit_crest(wave: Wave, beam: Vector2, vw: float, vh: float, focal: float,
		horizon_px: float, eye_y: float) -> void:
	var dist: float = wave.dist_to_player()
	if beam.y <= 0.0 or dist < _BEAM_MIN_DIST or beam.x < -220.0 or beam.x > vw + 220.0:
		return
	var y: float = WavePhysics.wave_screen_span(
		wave.eff_height() - GameManager.water_level(), dist, eye_y, horizon_px, focal, vh).x
	var lit := Color(_beam_color, _BEAM_CREST_ALPHA * beam.y)
	var off := Color(_beam_color, 0.0)
	draw_polyline_colors(
		PackedVector2Array([Vector2(beam.x - 220.0, y), Vector2(beam.x, y), Vector2(beam.x + 220.0, y)]),
		PackedColorArray([off, lit, off]), 4.0)

# ── Waves ────────────────────────────────────────────────────────────────────

func _draw_wave(wave: Wave, vw: float, vh: float, focal: float,
		horizon_px: float, eye_y: float) -> void:
	var dist: float  = wave.dist_to_player()
	if dist < 0.1:
		return

	var t: float     = wave.t_progress()   # cosmetics only: haze fade + foam timing
	var eff_h: float = wave.eff_height()

	var player_h: float = GameManager.player_height()

	# Wave is a full-width wall on the waterline; both edges from one projection.
	# eff_h - water_level == wave.wave_data.height (crest above still water).
	var span: Vector2 = WavePhysics.wave_screen_span(
		eff_h - GameManager.water_level(), dist, eye_y, horizon_px, focal, vh)
	var screen_top: float = span.x
	var screen_bot: float = span.y

	if screen_top >= screen_bot:
		return

	var tex_size: float = float(_WATER_TEX.get_width())
	var wave_h: float   = screen_bot - screen_top
	var time: float     = Time.get_ticks_msec() * 0.001

	# UV span: full width at bottom, same at top (wave is a vertical slab).
	var u_span: float = vw / tex_size
	var v_span: float = wave_h / tex_size

	# UV jitter: horizontal (U) and vertical (V) components with different phases
	# to create a gentle undulating ripple rather than a lateral sweep.
	var ju_top: float = sin(0.0 * WAVE_JITTER_FREQ + time * WAVE_JITTER_SPEED) * WAVE_JITTER_AMP
	var ju_bot: float = sin(1.0 * WAVE_JITTER_FREQ + time * WAVE_JITTER_SPEED) * WAVE_JITTER_AMP
	var jv_top: float = sin(0.0 * WAVE_JITTER_FREQ + time * WAVE_JITTER_SPEED + 1.57) * WAVE_JITTER_V_AMP
	var jv_bot: float = sin(1.0 * WAVE_JITTER_FREQ + time * WAVE_JITTER_SPEED + 1.57) * WAVE_JITTER_V_AMP

	var dist_fade: float  = clampf(t / WAVE_FADE_DIST, 0.0, 1.0)
	var far_blend: float  = (1.0 - dist_fade) * WAVE_HORIZON_BLEND
	var faded_dark: Color = WAVE_TINT.lerp(_horizon_col, far_blend)
	var faded_lite: Color = Color(1.0, 1.0, 1.0, 1.0).lerp(_horizon_col, far_blend)
	var wave_type: int = WavePhysics.wave_category(eff_h, player_h)
	# Short: transparent crest → opaque dark base filling to screen bottom (darkening effect).
	# Medium: dark crest → blue-grey base.
	# Tall: dark crest → white foam base, with animated foam band on top.
	var short_top := Color(faded_dark.r, faded_dark.g, faded_dark.b, 0.0)
	var medium_bot: Color = faded_dark.lerp(faded_lite, 0.40)
	var tint: PackedColorArray
	match wave_type:
		2:  tint = PackedColorArray([faded_dark, faded_dark, faded_lite,  faded_lite])
		1:  tint = PackedColorArray([faded_dark, faded_dark, medium_bot,  medium_bot])
		_:  tint = PackedColorArray([short_top,  short_top,  faded_dark,  faded_dark])
	var points := PackedVector2Array([
		Vector2(0.0, screen_top), Vector2(vw, screen_top),
		Vector2(vw,  screen_bot), Vector2(0.0, screen_bot),
	])
	var uvs := PackedVector2Array([
		Vector2(ju_top,          jv_top),
		Vector2(ju_top + u_span, jv_top),
		Vector2(ju_bot + u_span, jv_bot + v_span),
		Vector2(ju_bot,          jv_bot + v_span),
	])
	draw_polygon(points, tint, uvs, _WATER_TEX)
	if wave_type == 2:
		_draw_wave_foam(screen_top, screen_bot, vw, t, time)

func _draw_wave_foam(screen_top: float, screen_bot: float, vw: float,
		t: float, time: float) -> void:
	if t < FOAM_START_T:
		return
	var foam_t: float  = (t - FOAM_START_T) / (1.0 - FOAM_START_T)  # 0→1
	var alpha: float   = clampf(foam_t * 4.0, 0.0, 1.0)             # quick fade-in

	var wave_h: float  = screen_bot - screen_top
	var foam_h: float  = wave_h * FOAM_HEIGHT_FRAC
	# Band top slides from screen_top (foam_t=0) down to screen_bot−foam_h (foam_t=1)
	var band_top: float = screen_top + (foam_t * foam_t * foam_t * foam_t * foam_t * foam_t) * (wave_h - foam_h)
	var band_bot: float = band_top + foam_h

	# Dark shadow gradient below the foam band — drawn first so foam sits on top
	var shadow_bot: float = minf(band_bot + wave_h * FOAM_SHADOW_FRAC, screen_bot)
	var col_dark  := Color(FOAM_SHADOW_COL.r, FOAM_SHADOW_COL.g, FOAM_SHADOW_COL.b, FOAM_SHADOW_COL.a * alpha)
	var col_dtrans := Color(FOAM_SHADOW_COL.r, FOAM_SHADOW_COL.g, FOAM_SHADOW_COL.b, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(0.0, band_bot), Vector2(vw, band_bot),
							Vector2(vw, shadow_bot), Vector2(0.0, shadow_bot)]),
		PackedColorArray([col_dark, col_dark, col_dtrans, col_dtrans]))

	# Foam strips: transparent at straight top, opaque at the squiggly bottom edge
	for i in range(N_FOAM_STRIPS):
		var cx0: float = float(i)     / float(N_FOAM_STRIPS)
		var cx1: float = float(i + 1) / float(N_FOAM_STRIPS)
		var jb0: float = (sin(cx0 * FOAM_JITTER_FREQ  + time * FOAM_JITTER_SPEED) * 0.58 +
						  sin(cx0 * FOAM_JITTER_FREQ2  + time * FOAM_JITTER_SPEED * 1.5 + 1.1) * 0.42
						 ) * foam_h * FOAM_JITTER_AMP
		var jb1: float = (sin(cx1 * FOAM_JITTER_FREQ  + time * FOAM_JITTER_SPEED) * 0.58 +
						  sin(cx1 * FOAM_JITTER_FREQ2  + time * FOAM_JITTER_SPEED * 1.5 + 1.1) * 0.42
						 ) * foam_h * FOAM_JITTER_AMP
		var pts := PackedVector2Array([
			Vector2(vw * cx0, band_top),           Vector2(vw * cx1, band_top),
			Vector2(vw * cx1, band_bot + jb1),     Vector2(vw * cx0, band_bot + jb0),
		])
		var col_edge := Color(FOAM_COL.r, FOAM_COL.g, FOAM_COL.b, 0.0)
		var col_body := Color(FOAM_COL.r, FOAM_COL.g, FOAM_COL.b, FOAM_COL.a * alpha)
		draw_polygon(pts, PackedColorArray([col_edge, col_edge, col_body, col_body]))

# ── Rain ripples ───────────────────────────────────────────────────────────────

func _update_ripples(delta: float) -> void:
	if GameManager.is_playing and ItemManager.is_enabled(&"rainstick"):
		_ripple_timer -= delta
		if _ripple_timer <= 0.0:
			_ripple_timer = randf_range(_RIPPLE_INTERVAL_MIN, _RIPPLE_INTERVAL_MAX)
			if _ripples.size() < _RIPPLE_MAX_COUNT:
				var far: bool = randf() < _RIPPLE_FAR_CHANCE
				var d: float = randf_range(_RIPPLE_MAX_DIST, _RIPPLE_FAR_DIST) if far \
					else randf_range(_RIPPLE_MIN_DIST, _RIPPLE_MAX_DIST)
				_ripples.append({ "dist": d, "lateral": randf_range(-0.8, 0.8) * d, "age": 0.0,
					"life": _RIPPLE_LIFE, "radius": _RIPPLE_MAX_R })
	var i: int = _ripples.size() - 1
	while i >= 0:
		_ripples[i]["age"] += delta
		if _ripples[i]["age"] >= _ripples[i]["life"]:
			_ripples.remove_at(i)
		i -= 1

# Picks the screen spot first, then converts it back to a place on the water.
func _on_foot_landed(is_left: bool) -> void:
	if not GameManager.is_playing or GameManager.distance >= _STEP_MAX_DIST:
		return
	var vp: Vector2 = get_viewport_rect().size
	var focal: float = WavePhysics.focal_length(vp.y)
	var d: float = _eye_height() * focal / (vp.y * (_STEP_Y_FRAC - WavePhysics.HORIZON_Y_FRAC))
	var side: float = -1.0 if is_left else 1.0
	var lateral: float = GameManager.cam_x + side * vp.x * _STEP_SIDE_FRAC * d / focal
	_ripples.append({ "dist": d, "lateral": lateral, "age": 0.0,
		"life": _STEP_LIFE, "radius": vp.x * _STEP_RADIUS_FRAC * d / focal })

func _draw_ripples(vw: float, focal: float, horizon_px: float, eye_y: float) -> void:
	for r: Dictionary in _ripples:
		var dist: float     = r["dist"]
		var age_frac: float = r["age"] / r["life"]
		var sy: float = WavePhysics.project_screen_y(0.0, dist, eye_y, horizon_px, focal)
		var sx: float = vw * 0.5 + ((r["lateral"] - GameManager.cam_x) / dist) * focal
		var screen_r: float = (r["radius"] * age_frac) * focal / dist
		# Quick fade-in, then out across its life.
		var alpha: float = (1.0 - age_frac) * clampf(age_frac * 5.0, 0.0, 1.0) * 0.55
		if screen_r < 0.5 or alpha <= 0.01:
			continue
		var width: float = clampf(screen_r * 0.08, 1.0, 14.0)  # cap keeps footstep rings light
		var squash: float = clampf(eye_y / dist, _RIPPLE_SQUASH_MIN, _RIPPLE_SQUASH_MAX)
		var col := Color(_RIPPLE_COLOR.r, _RIPPLE_COLOR.g, _RIPPLE_COLOR.b, alpha)
		draw_set_transform(Vector2(sx, sy), 0.0, Vector2(1.0, squash))
		draw_arc(Vector2.ZERO, screen_r, 0.0, TAU, 20, col, width, true)
		var inner_r: float = screen_r * 0.55
		if inner_r > 0.5:
			var inner_col := Color(_RIPPLE_COLOR.r, _RIPPLE_COLOR.g, _RIPPLE_COLOR.b, alpha * 0.55)
			draw_arc(Vector2.ZERO, inner_r, 0.0, TAU, 16, inner_col, maxf(width * 0.7, 1.0), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _eye_height() -> float:
	return WavePhysics.eye_height_above_water(GameManager.cam_y, GameManager.water_level())
