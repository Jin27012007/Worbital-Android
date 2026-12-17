// Atmosfera: halo de Fresnel (borda clara, centro transparente), aditivo.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec3 tint : source_color = vec3(0.5, 0.75, 1.0);
uniform float strength = 0.6;

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(f, 2.6);
	ALBEDO = tint * rim * strength * 1.6;
	ALPHA = rim * strength;
}
