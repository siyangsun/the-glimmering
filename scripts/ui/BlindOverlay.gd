extends ColorRect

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
	# The screen only goes dark once the eyes are completely shut (100%).
	var shut: bool = ImpairmentSystem.eyes_value >= ImpairmentSystem.EYE_MAX
	_dark = move_toward(_dark, 1.0 if shut else 0.0, 3.0 * delta)
	visible = amount > 0.001 or _dark > 0.001
	if visible:
		var m := material as ShaderMaterial
		m.set_shader_parameter(&"blind_amount", amount)
		m.set_shader_parameter(&"dark_amount", _dark)
