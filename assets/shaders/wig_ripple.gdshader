shader_type canvas_item;

// Sideways ripple travelling down the wig after a head pat. Roots stay put.
uniform float strength = 0.0;  // 1 on pat, tweened back to 0

varying vec4 tint;

void vertex() {
	tint = COLOR;  // node modulate, before the texture is mixed in
}

void fragment() {
	vec2 uv = UV;
	uv.x += sin(UV.y * 18.0 - TIME * 22.0) * 0.025 * UV.y * strength;
	COLOR = texture(TEXTURE, uv) * tint;
}
