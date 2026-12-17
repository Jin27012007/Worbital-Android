// Fotosfera estelar: granulação em convecção, manchas, filamentos brilhantes e escurecimento de borda.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 hot_color : source_color = vec3(1.0, 0.97, 0.85);
uniform float intensity = 1.0;
uniform float fury = 0.0;     // 0..1, fúria solar: superfície mais agitada e avermelhada
uniform float seed = 0.0;

varying vec3 opos;

void vertex() {
	opos = normalize(VERTEX);
}

void fragment() {
	float t = TIME * (0.06 + 0.2 * fury);
	vec3 p = opos * 3.0 + vec3(seed);
	// Granulação: células que fervem (fbm deslocado por outro fbm).
	vec3 warp = vec3(fbm(p + vec3(t, 0.0, 0.0)), fbm(p + vec3(0.0, t, 5.2)), fbm(p + vec3(3.1, 0.0, t)));
	float gran = fbm(p * 4.0 + warp * 2.5);
	float fine = vnoise(p * 22.0 + warp * 4.0 + t * 3.0);
	// Manchas solares em latitudes médias.
	float spots = smoothstep(0.72, 0.8, fbm(p * 1.3 + vec3(t * 0.2))) * smoothstep(0.75, 0.2, abs(opos.y));
	// Fáculas/filamentos brilhantes.
	float fac = smoothstep(0.78, 0.95, ridged(p * 2.5 + warp));
	float limb = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float darkening = 0.35 + 0.65 * pow(limb, 0.55);
	vec3 base = mix(core_color, hot_color, smoothstep(0.35, 0.75, gran + 0.15 * fine));
	base = mix(base, core_color * vec3(1.0, 0.55, 0.4), fury * 0.5);
	base *= 1.0 - 0.6 * spots;
	base += hot_color * fac * 0.35;
	// Borda avermelhada (cromosfera).
	base = mix(core_color * vec3(1.0, 0.6, 0.45), base, smoothstep(0.0, 0.35, limb));
	ALBEDO = base * darkening * intensity;
}
