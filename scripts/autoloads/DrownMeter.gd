extends Node

const FILL_RATE: float = 0.020       # per second while nose is clogged
const DRAIN_RATE: float = 0.125      # per second while nose is clear
const WAVE_HIT_AMOUNT: float = 0.06  # burst per wave hit, scaled by wave size
const WAVE_HIT_CEILING: float = 0.70 # a wave hit can't push the meter past this
const STAGGER_MULT: float = 1.5      # faster fill while knocked down

var value: float = 0.0

func reset() -> void:
	value = 0.0

func _ready() -> void:
	SignalBus.wave_hit.connect(_on_wave_hit)
	SignalBus.game_reset.connect(reset)

func _process(delta: float) -> void:
	if not GameManager.is_playing:
		return
	var shield: float = ImpairmentSystem.SHIELD_FACTOR if ImpairmentSystem.nose_shielded else 1.0
	var stagger: float = STAGGER_MULT if StaggerSystem.is_knocked_down else 1.0
	if ImpairmentSystem.nose_impaired:
		value = minf(value + FILL_RATE * shield * stagger * delta, 1.0)
		if value >= 1.0:
			SignalBus.game_ended.emit(&"drown")
	else:
		value = maxf(value - DRAIN_RATE * delta, 0.0)

func _on_wave_hit(wave_data: WaveData) -> void:
	if not GameManager.is_playing:
		return
	var shield: float = ImpairmentSystem.SHIELD_FACTOR if ImpairmentSystem.nose_shielded else 1.0
	if value >= WAVE_HIT_CEILING:
		return
	value = minf(value + wave_data.size * WAVE_HIT_AMOUNT * shield, WAVE_HIT_CEILING)
