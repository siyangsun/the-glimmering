extends Node

const EAR_SPEED_MODIFIER: float = 0.55
const SHIELD_FACTOR: float = 0.2  # damage multiplier when eye/nose is shielded (shared by DrownMeter)

const EAR_NOSE_THRESHOLD: float = 0.90
const EYE_DAMAGE_PER_FORCE: float = 10.5
const EYE_TALL_BONUS: float = 1.0  # extra eye damage scaling with wave height / player height
const EYE_STAGGER_MULT: float = 1.5  # extra eye damage while knocked down
const EYE_SPRAY_PER_METRE: float = 9.5  # light eye damage from waves too small for a full splash
const EYE_MAX: float = 100.0
# Splash damage eases in with distance from shore.
const EYE_EARLY_MULT: float = 0.35  # share of full splash damage at the shoreline
const EYE_FULL_DIST: float  = 40.0  # metres; full damage from here out
const EYE_RECOVERY_RATE: float = 1.5  # points/s — only active when below threshold
const EYE_RECOVERY_MAX: float = 60.0  # stops auto-recovering at or above this value

const EYE_WIPE_RATE: float = 30.0  # points removed per second while wiping

var eyes_value: float = 0.0
var eyes_shielded: bool = false
var eyes_wiping: bool = false
var nose_shielded: bool = false
# Shut tight: fully damaged, or knocked down under the water. The second case ends the
# moment we stand; eyes_value itself isn't touched by it.
var eyes_shut: bool:
	get:
		return eyes_value >= EYE_MAX or StaggerSystem.is_underwater_down()
var eyes_impaired: bool:
	get:
		return eyes_value > 0.0

var left_ear_impaired: bool  = false
var right_ear_impaired: bool = false
var ears_impaired: bool:
	get:
		return left_ear_impaired or right_ear_impaired

var nose_impaired: bool = false

func _ready() -> void:
	SignalBus.wave_hit.connect(_on_wave_hit)
	SignalBus.action_performed.connect(_on_action_performed)
	SignalBus.action_held_changed.connect(_on_action_held_changed)
	SignalBus.action_hovered.connect(_on_action_hovered)
	SignalBus.game_reset.connect(reset)

func _process(delta: float) -> void:
	# Knocked down fully under: eyes shut and ears and nose clogged (the nose starts
	# the drown fill) until we stand up. Rubbing and clearing can't help here.
	if StaggerSystem.is_underwater_down():
		if not left_ear_impaired:  _set_impairment(&"left_ear", true)
		if not right_ear_impaired: _set_impairment(&"right_ear", true)
		if not nose_impaired:      _set_impairment(&"nose", true)
		return
	if eyes_wiping and eyes_value > 0.0:
		eyes_value = maxf(eyes_value - EYE_WIPE_RATE * delta, 0.0)
	# Rain keeps the eyes wet — no passive recovery while the rainstick is out.
	elif eyes_value > 0.0 and eyes_value < EYE_RECOVERY_MAX and not ItemManager.is_enabled(&"rainstick"):
		eyes_value = maxf(eyes_value - EYE_RECOVERY_RATE * delta, 0.0)

func get_speed_modifier() -> float:
	return EAR_SPEED_MODIFIER if ears_impaired else 1.0

func reset() -> void:
	eyes_value = 0.0
	# eyes_shielded / eyes_wiping / nose_shielded mirror live mouse input, not run
	# state, so they deliberately survive a reset.
	_set_impairment(&"left_ear", false)
	_set_impairment(&"right_ear", false)
	_set_impairment(&"nose", false)

func _on_wave_hit(wave_data: WaveData) -> void:
	var player_h: float = GameManager.player_height()
	var unsubmerged_h: float = GameManager.unsubmerged_height()
	var effective_height: float = WavePhysics.effective_height(wave_data.height, GameManager.water_level())

	if wave_data.height >= 0.5 * unsubmerged_h:
		var goggle_factor: float = 0.1 if ItemManager.is_enabled(&"goggles") else 1.0
		# Taller waves splash more into the eyes; more still while knocked down.
		var tall_mult: float = 1.0 + EYE_TALL_BONUS * clampf(effective_height / player_h, 0.0, 1.0)
		var stagger_mult: float = EYE_STAGGER_MULT if StaggerSystem.is_knocked_down else 1.0
		var early_mult: float = lerpf(EYE_EARLY_MULT, 1.0, clampf(GameManager.distance / EYE_FULL_DIST, 0.0, 1.0))
		var eye_dmg: float = wave_data.force * EYE_DAMAGE_PER_FORCE * tall_mult * stagger_mult * (SHIELD_FACTOR if eyes_shielded else 1.0) * goggle_factor * early_mult
		eyes_value = minf(eyes_value + eye_dmg, EYE_MAX)
	else:
		# Sea spray: small waves still flick a little water in the eyes. Light enough
		# that the passive recovery (below EYE_RECOVERY_MAX) clears it.
		var spray: float = wave_data.height * EYE_SPRAY_PER_METRE * (SHIELD_FACTOR if eyes_shielded else 1.0)
		if ItemManager.is_enabled(&"goggles"):
			spray *= 0.1
		eyes_value = minf(eyes_value + spray, EYE_MAX)

	if effective_height >= EAR_NOSE_THRESHOLD * player_h:
		_set_impairment(&"nose", true)
		var which: int = randi() % 3  # 0=left, 1=right, 2=both
		if which == 0 or which == 2:
			_set_impairment(&"left_ear", true)
		if which == 1 or which == 2:
			_set_impairment(&"right_ear", true)

func _on_action_performed(action: StringName) -> void:
	if StaggerSystem.is_underwater_down():
		return
	match action:
		&"wipe_eyes": pass  # drains gradually via eyes_wiping in _process
		&"blow_nose":  _set_impairment(&"nose", false)
		&"clear_left_ear":  _set_impairment(&"left_ear", false)
		&"clear_right_ear": _set_impairment(&"right_ear", false)
		&"clear_ears":
			_set_impairment(&"left_ear", false)
			_set_impairment(&"right_ear", false)

func _on_action_held_changed(action: StringName, held: bool) -> void:
	match action:
		&"wipe_eyes": eyes_wiping = held
		&"blow_nose": nose_shielded = held

func _on_action_hovered(action: StringName, over: bool) -> void:
	if action == &"wipe_eyes":
		eyes_shielded = over

func _set_impairment(type: StringName, state: bool) -> void:
	match type:
		&"left_ear":  left_ear_impaired = state
		&"right_ear": right_ear_impaired = state
		&"nose":      nose_impaired = state
	SignalBus.impairment_changed.emit(type, state)
