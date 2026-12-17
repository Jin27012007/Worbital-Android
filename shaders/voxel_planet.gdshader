// Planeta em voxels (superfície suave por Marching Cubes): a camada sai da profundidade do
// fragmento: crosta (superfície por composição), manto (rocha com veios de magma) e núcleo
// externo/interno (metal fundido incandescente). Iluminação estilizada: as texturas ficam
// sempre legíveis e o lado da estrela só um pouco mais claro.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/noise.gdshaderinc"

uniform float radius = 1.0;
uniform float seed = 0.0;
uniform vec3 light_pos = vec3(0.0);
uniform vec3 land_a : source_color = vec3(0.3, 0.5, 0.25);
uniform vec3 land_b : source_color = vec3(0.55, 0.45, 0.3);
uniform vec3 peak : source_color = vec3(0.85, 0.85, 0.85);
uniform vec3 water : source_color = vec3(0.08, 0.25, 0.55);
uniform float water_level = 0.0;     // 0 = sem oceano; 0.5 ~ metade coberta
uniform float ice_caps = 0.12;       // fração polar coberta de gelo
uniform float metallic_surface = 0.0;
uniform float lava_surface = 0.0;    // superfície vulcânica (rachaduras incandescentes)
uniform vec3 mantle : source_color = vec3(0.45, 0.16, 0.08);
uniform vec3 magma : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 core_outer : source_color = vec3(1.0, 0.62, 0.15);
uniform vec3 core_inner : source_color = vec3(1.0, 0.95, 0.75);
uniform float heat = 1.0;            // brilho do interior (cresce quando o planeta é ferido)
// Aparência procedural (VoxelPlanet.palette): sorteada por seed dentro da família da composição.
uniform vec3 land_c : source_color = vec3(0.4, 0.4, 0.3);
uniform float cont_scale = 2.3;      // tamanho dos continentes (maior = mais fragmentado)
uniform float detail_scale = 9.0;
uniform float warp = 0.5;            // distorção do ruído (redemoinhos, litorais recortados)
uniform float bands = 0.0;           // faixas por latitude
uniform float band_freq = 8.0;
uniform float impact_marks = 0.0;    // crateras antigas decorativas
uniform float clouds = 0.0;
uniform vec3 cloud_color : source_color = vec3(1.0);

const float CRUST = 0.78;
const float MANTLE = 0.42;
const float OUTER_CORE = 0.2;

varying vec3 opos;
varying vec3 onrm;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	opos = VERTEX / radius;
	onrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Crateras antigas (só textura): uma por célula, contida na própria célula (1 consulta).
float impacts(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	float h = hash13(cell + 17.0);
	if (h < 0.55) return 0.0;
	vec3 c = vec3(hash13(cell + 1.3), hash13(cell + 7.9), hash13(cell + 4.1)) * 0.4 + 0.3;
	float r = 0.08 + 0.12 * hash13(cell + 9.7);
	float d = length(f - c) / r;
	float bowl = smoothstep(1.0, 0.6, d);
	float rim = smoothstep(0.75, 1.0, d) * smoothstep(1.35, 1.0, d);
	return rim - 0.6 * bowl;   // >0 borda clara, <0 fundo escuro
}

vec3 crust_color(vec3 sp, vec3 dir, inout vec3 emit) {
	vec3 q = sp + warp * vec3(fbm(sp * 1.7 + 3.1), fbm(sp * 1.7 + 8.3), fbm(sp * 1.7 + 1.7)) - warp * 0.5;
	float h = fbm(q * cont_scale);
	float detail = fbm(q * detail_scale);
	float grain = vnoise(sp * 38.0);
	float moist = fbm(sp * cont_scale * 0.7 + 11.0);
	vec3 land = mix(land_a, land_c, smoothstep(0.35, 0.65, moist));
	land = mix(land, land_b, smoothstep(0.42, 0.64, h + 0.15 * detail));
	land = mix(land, peak, smoothstep(0.64, 0.76, h + 0.1 * detail));
	// Faixas por latitude, onduladas pelo ruído.
	float lat = dir.y + 0.08 * (detail - 0.5) + 0.05 * sin(dir.x * 6.0 + dir.z * 4.0);
	float band = 0.5 + 0.5 * sin(lat * band_freq * 3.14159);
	land = mix(land, mix(land_b, land_c, band) * (0.8 + 0.4 * band), bands * 0.8);
	vec3 col = land * (0.75 + 0.45 * detail) * (0.9 + 0.2 * grain);
	if (h < water_level) {
		float depth = clamp((water_level - h) * 6.0, 0.0, 1.0);
		col = mix(water * 1.7 + vec3(0.05, 0.12, 0.12), water * 0.8, depth) * (0.92 + 0.16 * vnoise(sp * 16.0 + TIME * 0.05));
		col = mix(col, land_b * 1.3, smoothstep(0.02, 0.0, water_level - h) * 0.6);
	} else if (impact_marks > 0.0) {
		float im = impacts(sp * 6.0) * 0.7 + impacts(sp * 13.0 + 5.0) * 0.5;
		col *= 1.0 + im * impact_marks * 0.6;
	}
	float pole = abs(dir.y);
	if (pole > 1.0 - ice_caps * 0.7 - 0.08 * (detail - 0.5)) {
		col = mix(col, vec3(0.93, 0.97, 1.0), 0.92);
	}
	if (lava_surface > 0.0) {
		float crack = ridged(sp * 5.0);
		float glow = smoothstep(0.86, 0.97, crack) * lava_surface;
		emit += magma * glow * 1.8;
		col = mix(col, magma * 0.5, glow);
	}
	col = mix(col, col * vec3(0.85, 0.9, 1.0) + vec3(0.08), metallic_surface * 0.5);
	// Nuvens: deriva lenta, recortadas por fbm.
	if (clouds > 0.0) {
		vec3 cp = dir * 3.0 + vec3(TIME * 0.01, 0.0, -TIME * 0.006) + vec3(seed * 0.7);
		float cl = smoothstep(0.55 - clouds * 0.25, 0.85, fbm(cp + 0.6 * vec3(fbm(cp * 2.0))));
		col = mix(col, cloud_color, cl * 0.85);
	}
	return col;
}

void fragment() {
	vec3 sp = opos + vec3(seed);
	vec3 dir = normalize(opos);
	float d = length(opos);
	float t = TIME;
	vec3 emit = vec3(0.0);
	// Camadas por profundidade, com transições suaves.
	vec3 c_crust = crust_color(sp, dir, emit);
	// Paredes de cratera e encostas internas: estratos de rocha.
	float radial = abs(dot(normalize(onrm), dir));
	float strata = 0.5 + 0.5 * sin(d * 90.0 + fbm(sp * 6.0) * 5.0);
	vec3 rock = mix(land_b * 0.75, land_b * 0.45 + mantle * 0.3, strata);
	c_crust = mix(rock, c_crust, smoothstep(0.45, 0.8, radial) * smoothstep(CRUST + 0.02, CRUST + 0.1, d));
	float n = fbm(sp * 4.0);
	float vein = ridged(sp * 6.0 + vec3(0.0, t * 0.02, 0.0));
	vec3 c_mantle = mantle * (0.7 + 0.8 * n);
	vec3 e_mantle = magma * smoothstep(0.8, 0.96, vein) * (0.9 + 0.35 * sin(t * 2.0 + n * 6.0)) * heat;
	float flow = fbm(sp * 5.0 + vec3(t * 0.15, 0.0, -t * 0.1));
	vec3 e_outer = mix(magma, core_outer, flow) * (0.55 + 0.4 * flow) * heat;
	vec3 e_inner = core_inner * (0.6 + 0.2 * vnoise(sp * 12.0 + t * 0.3)) * heat;
	float w_crust = smoothstep(CRUST - 0.03, CRUST + 0.03, d);
	float w_mantle = smoothstep(MANTLE - 0.03, MANTLE + 0.03, d) * (1.0 - w_crust);
	float w_outer = smoothstep(OUTER_CORE - 0.03, OUTER_CORE + 0.03, d) * (1.0 - w_crust - w_mantle);
	float w_inner = max(1.0 - w_crust - w_mantle - w_outer, 0.0);
	vec3 albedo = c_crust * w_crust + c_mantle * w_mantle + (core_outer * 0.5) * w_outer + core_inner * 0.6 * w_inner;
	emit = emit * w_crust + e_mantle * w_mantle + e_outer * w_outer + e_inner * w_inner;
	// Luz estilizada: base alta (texturas sempre visíveis) e lado da estrela levemente mais claro.
	vec3 L = normalize(light_pos - wpos);
	float lam = dot(normalize(wnrm), L);
	float light = 0.78 + 0.32 * smoothstep(-0.5, 1.0, lam);
	// Contorno de relevo: realça o volume sem sombra realista.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 col = albedo * light * (1.0 - 0.25 * rim) + albedo * vec3(0.5, 0.7, 1.0) * rim * 0.35 * w_crust;
	ALBEDO = col + emit;
}
