// Fotosfera estelar: granulação em convecção com contraste alto, supergrânulos, manchas,
// filamentos brilhantes e escurecimento de borda. A saída fica perto de 1 para o brilho (glow)
// não estourar a cor e apagar os detalhes.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 hot_color : source_color = vec3(1.0, 0.97, 0.85);
uniform float intensity = 0.9;
uniform float fury = 0.0;     // 0..1, fúria solar: superfície mais agitada e avermelhada
uniform float seed = 0.0;

varying vec3 opos;

void vertex() {
	opos = normalize(VERTEX);
}

// Borda nítida sem serrilhado: a largura da transição acompanha a derivada em tela (fwidth),
// ficando com ~1 pixel em qualquer zoom.
float hard(float e, float x) { float w = max(fwidth(x) * 0.75, 0.002); return smoothstep(e - w, e + w, x); }

void fragment() {
	float t = TIME * (0.05 + 0.2 * fury);
	vec3 p = opos * 3.0 + vec3(seed);
	vec3 warp = vec3(fbm3(p + vec3(t, 0.0, 0.0)), fbm3(p + vec3(0.0, t, 5.2)), fbm3(p + vec3(3.1, 0.0, t)));
	// Estilo cartoon: disco em tons chapados, redemoinhos claros recortados, manchas escuras de
	// borda nítida e um anel externo mais quente; sem granulação fina.
	float swirl = fbm(p * 1.8 + warp * 1.6);
	float cells = ridged(p * 6.0 + warp * 2.0 + vec3(0.0, 0.0, t * 2.0));
	float spot_n = fbm3(p * 1.3 + vec3(t * 0.2));
	float lat_ok = smoothstep(0.75, 0.2, abs(opos.y));
	float limb = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 deep = core_color * 0.68;
	vec3 base = mix(core_color * 0.84, core_color, hard(0.44, swirl));
	base = mix(base, mix(core_color, hot_color, 0.55), hard(0.6, swirl));
	base = mix(base, mix(core_color, hot_color, 0.7), hard(0.9, cells) * 0.5);
	base = mix(deep, base, hard(0.42, limb));
	base = mix(base, core_color * vec3(1.0, 0.45, 0.3), fury * 0.5);
	base = mix(base, deep * 0.8, hard(0.72, spot_n) * lat_ok * 0.8);
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	base = max(mix(vec3(luma), base, 2.1), vec3(0.0));
	ALBEDO = base * intensity * 0.82;
}
