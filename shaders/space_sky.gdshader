// Céu do sistema: campo estelar denso em várias camadas (cores por temperatura e cintilação),
// faixa galáctica com poeira escura e nebulosas coloridas. Tudo procedural; seed varia por arena.
shader_type sky;

#include "res://shaders/noise.gdshaderinc"

uniform float seed = 0.0;
uniform vec3 nebula_a : source_color = vec3(0.35, 0.12, 0.55);
uniform vec3 nebula_b : source_color = vec3(0.05, 0.35, 0.6);
uniform vec3 band_normal = vec3(0.25, 0.92, 0.3);
uniform float nebula_strength = 1.0;
uniform float star_density = 1.0;

vec3 star_tint(float h) {
	// Azul-branco → branco → amarelo → laranja → vermelho.
	if (h < 0.15) return vec3(0.62, 0.74, 1.0);
	if (h < 0.55) return vec3(0.92, 0.95, 1.0);
	if (h < 0.78) return vec3(1.0, 0.93, 0.75);
	if (h < 0.93) return vec3(1.0, 0.75, 0.48);
	return vec3(1.0, 0.55, 0.42);
}

vec3 star_layer(vec3 dir, float scale, float threshold, float size, float t) {
	vec3 p = dir * scale + vec3(seed * 13.1);
	vec3 cell = floor(p);
	vec3 local = fract(p);
	float h = hash13(cell);
	if (h < threshold) return vec3(0.0);
	vec3 pos = vec3(hash13(cell + 11.3), hash13(cell + 27.1), hash13(cell + 41.7)) * 0.6 + 0.2;
	float d = length(local - pos);
	float b = hash13(cell + 5.5);
	float core = smoothstep(size, 0.0, d);
	float halo = exp(-d * 18.0 / (size * 10.0)) * 0.25;
	float tw = 0.75 + 0.25 * sin(t * (1.5 + 3.0 * b) + h * 60.0);
	return star_tint(hash13(cell + 3.3)) * (core + halo) * (0.35 + 1.4 * b * b) * tw;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float t = TIME;
	vec3 n = normalize(band_normal);
	float lat = dot(dir, n);
	float band = exp(-lat * lat * 14.0);
	vec3 sp = dir * 2.0 + vec3(seed);
	// Faixa galáctica: brilho difuso com bolsões de poeira escura.
	float milk = fbm(sp * 3.0);
	float dust = smoothstep(0.45, 0.75, fbm(sp * 6.0 + 4.0));
	// Fundo azul-marinho de desenho (não preto), nebulosas saturadas.
	vec3 col = vec3(0.025, 0.03, 0.09) + vec3(0.02, 0.0, 0.05) * fbm(sp * 0.8);
	col += vec3(0.55, 0.5, 0.62) * band * (0.14 + 0.3 * milk) * (1.0 - 0.75 * dust * band);
	// Nebulosas: duas cores misturadas por fbm, mais fortes perto da faixa.
	float neb = smoothstep(0.36, 0.8, fbm(sp * 1.4 + vec3(7.0, 1.0, 3.0)));
	float mixv = fbm(sp * 2.2 + 19.0);
	vec3 nebc = mix(nebula_a, nebula_b, smoothstep(0.3, 0.7, mixv));
	col += nebc * 1.3 * neb * (0.3 + 0.35 * band) * nebula_strength;
	col += nebc * pow(neb, 2.0) * 0.45 * nebula_strength * fbm(sp * 8.0);
	// Estrelas: três camadas (poucas brilhantes, muitas tênues; mais densas na faixa).
	col += star_layer(dir, 40.0, 0.9 - 0.02 * star_density, 0.12, t) * 2.0;
	col += star_layer(dir, 110.0, 0.8 - 0.12 * band * star_density, 0.14, t) * 1.1;
	col += star_layer(dir, 260.0, 0.7 - 0.25 * band * star_density, 0.18, t) * (0.45 + 0.7 * band);
	COLOR = col;
}
