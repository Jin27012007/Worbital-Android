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

vec3 crust_color(vec3 sp, vec3 dir, inout vec3 emit) {
	float h = fbm(sp * 2.3);
	float detail = fbm(sp * 9.0);
	float grain = vnoise(sp * 38.0);
	vec3 land = mix(land_a, land_b, smoothstep(0.38, 0.62, h + 0.15 * detail));
	land = mix(land, peak, smoothstep(0.64, 0.76, h + 0.1 * detail));
	vec3 col = land * (0.75 + 0.45 * detail) * (0.9 + 0.2 * grain);
	if (h < water_level) {
		float depth = clamp((water_level - h) * 6.0, 0.0, 1.0);
		col = mix(water * 1.7 + vec3(0.05, 0.12, 0.12), water * 0.8, depth) * (0.92 + 0.16 * vnoise(sp * 16.0 + TIME * 0.05));
		// costa clara
		col = mix(col, land_b * 1.3, smoothstep(0.02, 0.0, water_level - h) * 0.6);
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
