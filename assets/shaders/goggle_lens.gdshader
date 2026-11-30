shader_type canvas_item;

// Goggle lens: radial shear in the corners only. Everything inside the ellipse that
// touches the four screen edges is untouched; outside it the image twists around the
// centre, more the farther out.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float twist      : hint_range(-0.5, 0.5) = 0.35;  // radians at the corners
uniform float pull       : hint_range(0.0, 0.4)  = 0.22;  // inward sample; keeps the twist on-screen
uniform float warp_start : hint_range(0.0, 1.4)  = 1.0;   // 1.0 = ellipse touching the screen edges

void fragment() {
	vec2 p = SCREEN_UV * 2.0 - 1.0;  // -1..1 on both axes, so length(p) is elliptical
	// Linear ramp so the ellipse boundary reads: 0 inside it, 1 at the corners (1.414).
	float k = clamp((length(p) - warp_start) / (1.414 - warp_start), 0.0, 1.0);
	// Mirrored on the right half. No seam: k is already 0 along x = 0.
	float a = twist * k * (p.x > 0.0 ? -1.0 : 1.0);
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p * (1.0 - pull * k);
	COLOR = vec4(texture(screen_texture, q * 0.5 + 0.5).rgb, 1.0);
}
