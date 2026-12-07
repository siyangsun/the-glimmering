extends Node

const STAGGER_PER_FORCE: float = 0.225  # stagger added per effective-force unit
const STAGGER_DRAIN_RATE: float = 0.08  # per second while standing

var value: float = 0.0
const RECOVERY_TIME: float = 1.0  # seconds after standing: no stagger gain, no walking

var is_knocked_down: bool = false
var recovery_left: float = 0.0

# Knocked down with the water above our reduced height: fully under.
func is_underwater_down() -> bool:
	return is_knocked_down and GameManager.player_height() < GameManager.water_level()

func is_recovering() -> bool:
	return recovery_left > 0.0

func _process(delta: float) -> void:
	recovery_left = maxf(recovery_left - delta, 0.0)
	if not GameManager.is_playing or is_knocked_down:
		return
	value = maxf(value - STAGGER_DRAIN_RATE * delta, 0.0)

func add_stagger(effective_force: float) -> void:
	if is_knocked_down or is_recovering():
		return
	value = minf(value + effective_force * STAGGER_PER_FORCE, 1.0)
	if value >= 1.0:
		_knock_down()

func stand_up() -> void:
	is_knocked_down = false
	value = 0.0
	recovery_left = RECOVERY_TIME

func _ready() -> void:
	SignalBus.game_reset.connect(reset)

func reset() -> void:
	value = 0.0
	recovery_left = 0.0
	is_knocked_down = false

func _knock_down() -> void:
	is_knocked_down = true
	SignalBus.knocked_down.emit()
