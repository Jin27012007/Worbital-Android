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

void fragment() {
	float t = TIME * (0.05 + 0.2 * fury);
	vec3 p = opos * 3.0 + vec3(seed);
	vec3 warp = vec3(fbm(p + vec3(t, 0.0, 0.0)), fbm(p + vec3(0.0, t, 5.2)), fbm(p + vec3(3.1, 0.0, t)));
	// Grânulos: células claras separadas por canais escuros (cristas invertidas).
	float cells = ridged(p * 11.0 + warp * 2.0 + vec3(0.0, 0.0, t * 2.0));
	float gran = smoothstep(0.4, 0.9, cells);
	float super_g = fbm(p * 1.6 + warp * 1.5);
	float fine = vnoise(p * 30.0 + warp * 4.0 + t * 3.0);
	float spots = smoothstep(0.7, 0.78, fbm(p * 1.3 + vec3(t * 0.2))) * smoothstep(0.75, 0.2, abs(opos.y));
	float penumbra = smoothstep(0.62, 0.72, fbm(p * 1.3 + vec3(t * 0.2))) * smoothstep(0.75, 0.2, abs(opos.y));
	float fac = smoothstep(0.82, 0.96, ridged(p * 2.5 + warp));
	float limb = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float darkening = 0.28 + 0.72 * pow(limb, 0.6);
	vec3 deep = core_color * 0.62;
	vec3 base = mix(deep, core_color, gran);
	base = mix(base, hot_color, smoothstep(0.55, 0.85, super_g) * 0.6 + 0.15 * fine * gran);
	base = mix(base, core_color * vec3(1.0, 0.5, 0.35), fury * 0.5);
	base *= 1.0 - 0.35 * penumbra - 0.5 * spots;
	base += hot_color * fac * 0.3;
	// Borda avermelhada (cromosfera).
	base = mix(core_color * 0.6, base, smoothstep(0.0, 0.3, limb));
	// Saturação acima da cor de catálogo (estrelas pálidas ficavam cinzentas) e brilho quente no centro.
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	base = max(mix(vec3(luma), base, 1.7), vec3(0.0));
	vec3 col = base * darkening * intensity;
	col += hot_color * pow(limb, 3.0) * 0.18;
	ALBEDO = col;
}
