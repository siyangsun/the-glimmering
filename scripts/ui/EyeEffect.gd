extends ColorRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color.TRANSPARENT  # safe fallback if shader fails to apply
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/eye_splash.gdshader")
	material = mat

# Droplets hide while the eyes are shut (above 99%) and return once we dip below.
const _HIDE_ABOVE: float = 99.0

func _process(_delta: float) -> void:
	var v: float = ImpairmentSystem.eyes_value
	(material as ShaderMaterial).set_shader_parameter(
		&"wet_amount", 0.0 if v > _HIDE_ABOVE else v / ImpairmentSystem.EYE_MAX)
