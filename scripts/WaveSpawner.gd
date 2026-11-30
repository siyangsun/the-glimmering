extends Node

const PlayerController = preload("res://scripts/PlayerController.gd")
const PLAYER_SPEED: float = 1.5  # m/s reference for Doppler calculation
const WAVE_SCENE: PackedScene = preload("res://scenes/Wave.tscn")

const CALM_DIST: float = 10.0  # m — no Medium waves may hit a standing player closer in

var _timer: float = 2.0  # short initial delay so first wave arrives quickly

func _process(delta: float) -> void:
	if not GameManager.is_playing:
		return
	_timer -= delta
	if _timer <= 0.0:
		spawn_wave(_calm_limited(WavePhysics.rayleigh_height()))
		_timer = WavePhysics.next_interval(GameManager.water_level(), PLAYER_SPEED)

# Caps a random wave that will arrive inside the calm stretch. Decided at spawn, so
# a wave never changes size on its way in.
func _calm_limited(height: float) -> float:
	var walk: float = PlayerController.BASE_SPEED if Input.is_action_pressed(&"walk_forward") else 0.0
	var closing: float = WavePhysics.wave_speed(GameManager.water_level()) + walk
	var hit_dist: float = GameManager.distance + walk * Wave.SPAWN_DISTANCE / closing
	if hit_dist >= CALM_DIST:
		return height
	var medium: float = WavePhysics.CAT_MEDIUM_FRAC * GameManager.STANDING_HEIGHT
	return minf(height, medium - GameManager.water_level_at(CALM_DIST) - 0.01)

func spawn_wave(height: float) -> void:
	var wave := WaveData.new()
	wave.height = clampf(height, 0.0, WavePhysics.HEIGHT_CAP)
	wave.force  = WavePhysics.wave_force(wave.height)
	wave.size   = WavePhysics.wave_size(wave.height)
	var speed: float    = WavePhysics.wave_speed(GameManager.water_level())
	var player_z: float = -GameManager.distance
	var wave_inst: Wave = WAVE_SCENE.instantiate() as Wave
	add_child(wave_inst)
	wave_inst.setup(wave, player_z, speed)

# Spawn a wave whose eff_h (wave_height + water_level) equals eff_h_frac * player_h.
# Clamps wave height to [0, HEIGHT_CAP] so the category may not be reachable at depth.
func spawn_wave_eff_frac(eff_h_frac: float) -> void:
	var target_eff_h: float = eff_h_frac * GameManager.player_height()
	spawn_wave(target_eff_h - GameManager.water_level())
