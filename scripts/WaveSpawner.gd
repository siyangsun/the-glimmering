extends Node

const PlayerController = preload("res://scripts/PlayerController.gd")
const PLAYER_SPEED: float = 1.5  # m/s reference for Doppler calculation
const WAVE_SCENE: PackedScene = preload("res://scenes/Wave.tscn")

# Gaps between waves are shortened from the raw physics interval, most near shore.
const PACE_SHORE: float = 0.72
const PACE_DEEP: float  = 0.90
const PACE_DEEP_DIST: float = 50.0  # m
# The stopped watch slows the sea: waves travel slower and arrive further apart.
const WATCH_SPEED_MULT: float    = 0.75
const WATCH_INTERVAL_MULT: float = 1.35

const CALM_DIST: float = 10.0  # m — no Medium waves may hit a standing player closer in

var _timer: float = 2.0  # short initial delay so first wave arrives quickly

func _process(delta: float) -> void:
	if not GameManager.is_playing:
		return
	_timer -= delta
	if _timer <= 0.0:
		spawn_wave(_calm_limited(WavePhysics.rayleigh_height()))
		var pace: float = lerpf(PACE_SHORE, PACE_DEEP, clampf(GameManager.distance / PACE_DEEP_DIST, 0.0, 1.0))
		if ItemManager.is_enabled(&"stoppedwatch"):
			pace *= WATCH_INTERVAL_MULT
		_timer = maxf(WavePhysics.next_interval(GameManager.water_level(), PLAYER_SPEED) * pace,
			WavePhysics.MIN_INTERVAL)

# Caps a random wave that will arrive inside the calm stretch. Decided at spawn, so
# a wave never changes size on its way in.
func _calm_limited(height: float) -> float:
	var walk: float = PlayerController.BASE_SPEED if Input.is_action_pressed(&"walk_forward") else 0.0
	var closing: float = _travel_speed() + walk
	var hit_dist: float = GameManager.distance + walk * Wave.SPAWN_DISTANCE / closing
	if hit_dist >= CALM_DIST:
		return height
	var medium: float = WavePhysics.CAT_MEDIUM_FRAC * GameManager.STANDING_HEIGHT
	return minf(height, medium - GameManager.water_level_at(CALM_DIST) - 0.01)

func _travel_speed() -> float:
	var mult: float = WATCH_SPEED_MULT if ItemManager.is_enabled(&"stoppedwatch") else 1.0
	return WavePhysics.wave_speed(GameManager.water_level()) * mult

func spawn_wave(height: float) -> void:
	var wave := WaveData.new()
	wave.height = clampf(height, 0.0, WavePhysics.HEIGHT_CAP)
	wave.force  = WavePhysics.wave_force(wave.height)
	wave.size   = WavePhysics.wave_size(wave.height)
	var speed: float    = _travel_speed()
	var player_z: float = -GameManager.distance
	var wave_inst: Wave = WAVE_SCENE.instantiate() as Wave
	add_child(wave_inst)
	wave_inst.setup(wave, player_z, speed)

# Spawn a wave whose eff_h (wave_height + water_level) equals eff_h_frac * player_h.
# Clamps wave height to [0, HEIGHT_CAP] so the category may not be reachable at depth.
func spawn_wave_eff_frac(eff_h_frac: float) -> void:
	var target_eff_h: float = eff_h_frac * GameManager.player_height()
	spawn_wave(target_eff_h - GameManager.water_level())
