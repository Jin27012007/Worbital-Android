// Luas e asteroides em estilo cartoon: cor chapada em dois tons, crateras recortadas, luz em
// bandas e contorno escuro na silhueta.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.7);
uniform vec3 accent : source_color = vec3(0.5);
uniform vec3 light_pos = vec3(0.0);
uniform float seed = 0.0;

varying vec3 opos;
varying vec3 wpos;
varying vec3 wnrm;

// Borda nítida sem serrilhado: a largura da transição acompanha a derivada em tela (fwidth),
// ficando com ~1 pixel em qualquer zoom.
float hard(float e, float x) { float w = max(fwidth(x) * 0.75, 0.002); return smoothstep(e - w, e + w, x); }

void vertex() {
	opos = normalize(VERTEX);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = opos * 2.5 + vec3(seed);
	vec3 col = mix(base, accent, hard(0.55, fbm(p)));
	// Crateras: discos escuros com borda clara.
	float c = vnoise(p * 3.0);
	col = mix(col, col * 1.18 + 0.05, hard(0.66, c) * (1.0 - hard(0.72, c)));
	col = mix(col, col * 0.72, hard(0.72, c));
	vec3 L = normalize(light_pos - wpos);
	float lam = dot(normalize(wnrm), L);
	float light = mix(0.66, 0.9, hard(-0.3, lam));
	light = mix(light, 1.08, hard(0.45, lam));
	col *= light;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = max(mix(vec3(luma), col, 1.4), vec3(0.0));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col *= mix(0.75, 1.0, smoothstep(0.0, 0.45, facing));
	ALBEDO = col;
}
