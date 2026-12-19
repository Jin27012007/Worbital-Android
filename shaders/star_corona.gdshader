// Coroa estelar em billboard: halo radial, raios finos que giram devagar e uma auréola difusa.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/noise.gdshaderinc"

uniform vec4 glow : source_color = vec4(1.0, 0.6, 0.2, 0.35);
uniform float inner = 0.25;   // raio do disco estelar na textura (0..0.5)
uniform float fury = 0.0;
uniform float seed = 0.0;

void vertex() {
	// Billboard esférico.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float t = TIME;
	float x = max(r - inner, 0.0) / (0.5 - inner);
	float halo = exp(-x * (5.0 - 2.0 * fury)) * smoothstep(0.5, 0.35, r);
	float rays = 0.0;
	rays += pow(vnoise(vec3(a * 6.0, t * 0.15, seed)), 3.0);
	rays += 0.6 * pow(vnoise(vec3(a * 17.0, t * 0.25 + 4.0, seed)), 4.0);
	rays *= exp(-x * 3.0) * smoothstep(0.5, 0.3, r) * smoothstep(inner * 0.8, inner * 1.05, r);
	float wisps = fbm3(vec3(uv * 6.0, t * 0.05 + seed)) * exp(-x * 4.0) * 0.5;
	float v = halo * 0.9 + rays * (0.9 + 1.2 * fury) + wisps * smoothstep(inner, inner * 1.3, r);
	vec3 c = glow.rgb * v * (glow.a * 2.4 + 0.3);
	ALBEDO = c;
	ALPHA = clamp(v, 0.0, 1.0);
}
