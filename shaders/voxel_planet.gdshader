// Planeta em voxels: crosta (superfície do planeta por composição), manto (rocha com veios de lava)
// e núcleo externo/interno (metal fundido incandescente). A camada vem em COLOR.r (0..1 = camada/3),
// uma variação por voxel em COLOR.g e o UV de cada face (0..1) faz o chanfro das arestas.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/noise.gdshaderinc"

uniform float radius = 1.0;
uniform float seed = 0.0;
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

varying vec3 opos;
varying vec3 onrm;
varying float layer;
varying float vrand;

void vertex() {
	opos = VERTEX / radius;
	onrm = NORMAL;
	layer = COLOR.r * 3.0;
	vrand = COLOR.g;
}

void fragment() {
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float bevel = smoothstep(0.0, 0.14, edge);
	vec3 sp = opos + vec3(seed);
	vec3 col;
	vec3 emit = vec3(0.0);
	float rough = 0.85;
	float metal = 0.0;
	float t = TIME;
	if (layer < 0.5) {
		// Crosta: continentes por fbm, oceano abaixo do nível, montanhas e calotas polares.
		float h = fbm(sp * 2.3);
		float detail = fbm(sp * 9.0);
		vec3 land = mix(land_a, land_b, smoothstep(0.35, 0.65, h + 0.15 * detail));
		land = mix(land, peak, smoothstep(0.66, 0.8, h + 0.1 * detail));
		col = land * (0.8 + 0.35 * detail);
		if (h < water_level) {
			float depth = clamp((water_level - h) * 5.0, 0.0, 1.0);
			col = mix(water * 1.4, water * 0.55, depth) * (0.9 + 0.2 * vnoise(sp * 14.0 + t * 0.05));
			rough = 0.2;
		}
		float pole = abs(normalize(opos).y);
		if (pole > 1.0 - ice_caps - 0.06 * detail) {
			col = mix(col, vec3(0.92, 0.96, 1.0), 0.9);
			rough = 0.4;
		}
		if (lava_surface > 0.0) {
			float crack = ridged(sp * 5.0);
			float glow = smoothstep(0.9, 0.98, crack) * lava_surface;
			emit += magma * glow * 2.5;
			col = mix(col, magma * 0.4, glow);
		}
		metal = metallic_surface;
		rough = mix(rough, 0.35, metallic_surface);
		// Paredes de cratera mostram estratos.
		float radial = abs(dot(normalize(onrm), normalize(opos)));
		if (radial < 0.6) {
			float strata = 0.5 + 0.5 * sin(length(opos) * 70.0 + detail * 4.0);
			col = mix(col * 0.55, land_b * 0.7, 0.35 * strata);
		}
	} else if (layer < 1.5) {
		// Manto: rocha escura com veios de magma que pulsam.
		float n = fbm(sp * 4.0);
		float vein = ridged(sp * 6.0 + vec3(0.0, t * 0.02, 0.0));
		col = mantle * (0.5 + 0.7 * n);
		float g = smoothstep(0.82, 0.97, vein);
		emit = magma * g * (1.1 + 0.4 * sin(t * 2.0 + n * 6.0)) * heat;
		rough = 0.95;
	} else if (layer < 2.5) {
		// Núcleo externo: ferro fundido em convecção.
		float flow = fbm(sp * 5.0 + vec3(t * 0.15, 0.0, -t * 0.1));
		col = core_outer * 0.6;
		emit = mix(magma, core_outer, flow) * (0.9 + 0.6 * flow) * heat;
		rough = 0.6;
	} else {
		// Núcleo interno: sólido incandescente.
		float n = vnoise(sp * 12.0 + t * 0.3);
		col = core_inner;
		emit = core_inner * (1.2 + 0.4 * n) * heat;
		rough = 0.4;
	}
	float shade = (0.62 + 0.38 * bevel) * (0.88 + 0.24 * vrand);
	ALBEDO = col * shade;
	// Luz de borda suave (espalhamento atmosférico) para o lado noturno não sumir no fundo.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = emit * (0.75 + 0.25 * bevel) + col * (0.06 + 0.22 * rim) * step(layer, 0.5);
	ROUGHNESS = rough;
	METALLIC = metal;
}
