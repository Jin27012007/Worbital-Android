// Fundo dos menus: campo estelar em parallax, nebulosas que derivam e um brilho de estrela distante.
shader_type canvas_item;

#include "res://shaders/noise.gdshaderinc"

uniform float seed = 3.0;
uniform vec3 neb_a : source_color = vec3(0.35, 0.12, 0.6);
uniform vec3 neb_b : source_color = vec3(0.05, 0.4, 0.7);

vec3 stars(vec2 p, float scale, float thr, float t) {
	vec2 q = p * scale;
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float h = hash13(vec3(cell, seed + scale));
	if (h < thr) return vec3(0.0);
	vec2 pos = vec2(hash13(vec3(cell, 7.1 + scale)), hash13(vec3(cell, 13.7 + scale))) * 0.7 + 0.15;
	float d = length(f - pos);
	float b = hash13(vec3(cell, 3.3));
	float tw = 0.7 + 0.3 * sin(t * (1.0 + 3.0 * b) + h * 40.0);
	vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.65), hash13(vec3(cell, 21.0)));
	return tint * (smoothstep(0.09, 0.0, d) + exp(-d * 14.0) * 0.18) * (0.4 + 1.3 * b * b) * tw;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = UV * vec2(res.x / res.y, 1.0);
	float t = TIME;
	vec2 drift = vec2(t * 0.004, t * 0.0015);
	vec3 col = mix(vec3(0.01, 0.012, 0.035), vec3(0.03, 0.02, 0.07), UV.y);
	float n = fbm(vec3((p + drift) * 1.6, seed + t * 0.01));
	float m = fbm(vec3((p - drift * 0.5) * 2.4 + 5.0, seed * 0.5));
	float neb = smoothstep(0.38, 0.85, n);
	col += mix(neb_a, neb_b, smoothstep(0.3, 0.7, m)) * neb * 0.42;
	col += mix(neb_a, neb_b, m) * pow(neb, 2.5) * 0.35 * fbm(vec3(p * 9.0, seed));
	// Estrela distante (canto superior direito) com halo.
	vec2 sun = vec2(res.x / res.y * 0.82, 0.18);
	float ds = length(p - sun);
	col += vec3(1.0, 0.75, 0.45) * (exp(-ds * 9.0) * 0.55 + smoothstep(0.012, 0.0, ds));
	col += stars(p + drift * 3.0, 60.0, 0.88, t) * 0.8;
	col += stars(p + drift * 6.0, 26.0, 0.9, t) * 1.2;
	col += stars(p + drift * 12.0, 11.0, 0.93, t) * 1.6;
	// Vinheta.
	float v = smoothstep(1.25, 0.35, length(UV - 0.5) * 1.6);
	COLOR = vec4(col * (0.55 + 0.45 * v), 1.0);
}
