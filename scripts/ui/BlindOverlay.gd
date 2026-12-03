extends ColorRect

const _WATERY_DARK_MAX: float = 0.5  # darkness share reached just before the eyes shut
const _WOBBLE_START: float = 0.50  # eyes_value fraction where wobble begins

func _ready() -> void:
	color = Color.TRANSPARENT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/blind_overlay.gdshader")
	material = mat

var _dark: float = 0.0

func _process(delta: float) -> void:
	var eyes_pct: float = ImpairmentSystem.eyes_value / ImpairmentSystem.EYE_MAX
	# 0 below 50%, ramps to 1.0 at full blindness
	var amount: float = clampf((eyes_pct - _WOBBLE_START) / (1.0 - _WOBBLE_START), 0.0, 1.0)
	# Watery eyes darken the screen gradually (eased, capped at half darkness);
	# fully shut eyes (100%) go to full darkness.
	var shut: bool = ImpairmentSystem.eyes_value >= ImpairmentSystem.EYE_MAX
	var target: float = 1.0 if shut else _WATERY_DARK_MAX * eyes_pct * eyes_pct
	_dark = move_toward(_dark, target, 3.0 * delta)
	visible = amount > 0.001 or _dark > 0.001
	if visible:
		var m := material as ShaderMaterial
		m.set_shader_parameter(&"blind_amount", amount)
		m.set_shader_parameter(&"dark_amount", _dark)
