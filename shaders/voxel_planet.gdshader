// Planeta em voxels, em estilo cartoon (superfície suave por Marching Cubes): a camada sai da profundidade do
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
// Impactos ativos (até 4): xyz = direção no referencial do planeta, w = idade em s (< 0 = livre);
// imp_col: rgb = cor da arma, a = força. A superfície reage: clarão no hemisfério, calor no
// ponto atingido e uma onda de choque que percorre o planeta deformando a malha.
uniform vec4 imp_dir[4];
uniform vec4 imp_col[4];
// imp_par: x = alcance da onda (rad pela superfície; 0 = sem onda), y = velocidade (rad/s),
// z = deformação da malha, w = comprimento das rachaduras sísmicas (rad; 0 = sem rachaduras). Cada arma tem a sua: um canhão leve mexe só em volta da cratera,
// a carga sísmica percorre o planeta inteiro, o laser não tem onda mecânica.
uniform vec4 imp_par[4];

const float CRUST = 0.78;
const float MANTLE = 0.42;
const float OUTER_CORE = 0.2;

varying vec3 opos;
varying vec3 onrm;
varying vec3 wpos;
varying vec3 wnrm;

float ripple(vec3 d, vec4 imp, vec4 par, float strength) {
	if (imp.w < 0.0 || par.x <= 0.0) return 0.0;
	float front = imp.w * par.y;
	if (front > par.x * 1.05) return 0.0;
	float ang = acos(clamp(dot(d, imp.xyz), -1.0, 1.0));
	float x = (ang - front) / (0.035 + 0.035 * min(par.x, 1.5));
	// Perde força ao se afastar e morre ao chegar no alcance da arma.
	float life = (1.0 - smoothstep(par.x * 0.45, par.x, front)) * exp(-imp.w * 1.2);
	return exp(-x * x) * life * strength;
}

void vertex() {
	// Onda de choque: a superfície sobe e desce quando a frente passa; no ponto atingido, afunda.
	vec3 d0 = normalize(VERTEX);
	float disp = 0.0;
	for (int i = 0; i < 4; i++) {
		if (imp_dir[i].w < 0.0) continue;
		disp += ripple(d0, imp_dir[i], imp_par[i], imp_col[i].a) * 0.05 * imp_par[i].z;
		float ang = acos(clamp(dot(d0, imp_dir[i].xyz), -1.0, 1.0));
		disp -= exp(-ang * ang / 0.03) * exp(-imp_dir[i].w * 2.5) * imp_col[i].a * 0.08 * min(imp_dir[i].w * 8.0, 1.0) * min(imp_par[i].z + 0.3, 1.2);
	}
	VERTEX += d0 * disp * radius;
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

// Estilo cartoon: regiões de cor chapadas com bordas nítidas (poucos tons por bioma), litoral
// com faixa de espuma, nuvens recortadas com sombra e gelo liso.
// Borda nítida sem serrilhado: a largura da transição acompanha a derivada em tela (fwidth),
// ficando com ~1 pixel em qualquer zoom.
float hard(float e, float x) { float w = max(fwidth(x) * 0.75, 0.002); return smoothstep(e - w, e + w, x); }

vec3 crust_color(vec3 sp, vec3 dir, inout vec3 emit) {
	vec3 q = sp + warp * vec3(fbm3(sp * 1.7 + 3.1), fbm3(sp * 1.7 + 8.3), fbm3(sp * 1.7 + 1.7)) - warp * 0.5;
	float h = fbm(q * cont_scale);
	float detail = fbm(q * detail_scale);
	float moist = fbm3(sp * cont_scale * 0.7 + 11.0);
	float hh = h + 0.06 * detail;
	vec3 land = mix(land_a, land_c, hard(0.5, moist));
	land = mix(land, land_b, hard(0.56, hh));
	land = mix(land, peak, hard(0.68, hh));
	// Manchas de dois tons dentro de cada região (textura de desenho, não ruído fino).
	land *= 0.93 + 0.12 * hard(0.55, detail);
	// Faixas por latitude, onduladas e chapadas.
	float lat = dir.y + 0.08 * (detail - 0.5) + 0.05 * sin(dir.x * 6.0 + dir.z * 4.0);
	float band = hard(0.5, 0.5 + 0.5 * sin(lat * band_freq * 3.14159));
	land = mix(land, mix(land_b, land_c, band), bands * 0.85);
	vec3 col = land;
	if (h < water_level) {
		// Água em dois tons (raso/fundo) com ondinhas claras e espuma na costa.
		float depth = water_level - h;
		vec3 shallow = water * 1.35 + vec3(0.06, 0.16, 0.18);
		col = mix(shallow, water, hard(0.06, depth));
		float ripple = hard(0.78, vnoise(sp * 14.0 + vec3(TIME * 0.08, 0.0, 0.0)));
		col = mix(col, shallow * 1.25 + 0.08, ripple * 0.35 * hard(0.06, depth));
		col = mix(col, vec3(0.95, 1.0, 1.0), 1.0 - smoothstep(0.008, 0.02, depth));
	} else if (impact_marks > 0.0) {
		float im = impacts(sp * 6.0) * 0.7 + impacts(sp * 13.0 + 5.0) * 0.5;
		col *= 1.0 + (step(0.15, im) * 0.25 - step(im, -0.15) * 0.3) * impact_marks;
	}
	float pole = abs(dir.y);
	float ice = hard(1.0 - ice_caps * 0.7 - 0.08 * (detail - 0.5), pole);
	col = mix(col, vec3(0.92, 0.97, 1.0), ice);
	if (lava_surface > 0.0) {
		float crack = ridged(sp * 5.0);
		float glow = hard(0.9, crack) * lava_surface;
		emit += magma * glow * 1.6;
		col = mix(col, magma * 0.6, glow);
	}
	col = mix(col, col * vec3(0.85, 0.92, 1.05) + vec3(0.1), metallic_surface * 0.5);
	// Nuvens: blocos brancos recortados com uma sombra deslocada embaixo.
	if (clouds > 0.0) {
		vec3 cp = dir * 3.0 + vec3(TIME * 0.01, 0.0, -TIME * 0.006) + vec3(seed * 0.7);
		float th = 0.73 - clouds * 0.14;
		vec3 cw = 0.6 * vec3(fbm3(cp * 2.0));
		float shade = hard(th, fbm(cp + vec3(0.12, 0.0, 0.1) + cw));
		float cl = hard(th, fbm(cp + cw));
		col *= 1.0 - 0.25 * shade * (1.0 - cl);
		col = mix(col, cloud_color, cl * 0.95);
	}
	return col;
}

void fragment() {
	vec3 sp = opos + vec3(seed);
	vec3 dir = normalize(opos);
	float d = length(opos);
	float t = TIME;
	vec3 emit = vec3(0.0);
	// Camadas por profundidade, com transições suaves. Só calcula a camada que aparece neste
	// fragmento: a superfície intacta (quase tudo na tela) paga apenas a crosta.
	float w_crust = smoothstep(CRUST - 0.03, CRUST + 0.03, d);
	float w_mantle = smoothstep(MANTLE - 0.03, MANTLE + 0.03, d) * (1.0 - w_crust);
	float w_outer = smoothstep(OUTER_CORE - 0.03, OUTER_CORE + 0.03, d) * (1.0 - w_crust - w_mantle);
	float w_inner = max(1.0 - w_crust - w_mantle - w_outer, 0.0);
	vec3 albedo = vec3(0.0);
	vec3 e_in = vec3(0.0);
	if (w_crust > 0.0) {
		vec3 c_crust = crust_color(sp, dir, emit);
		// Paredes de cratera e encostas internas: estratos de rocha.
		float radial = abs(dot(normalize(onrm), dir));
		float wall = smoothstep(0.45, 0.8, radial) * smoothstep(CRUST + 0.02, CRUST + 0.1, d);
		if (wall < 1.0) {
			float strata = 0.5 + 0.5 * sin(d * 90.0 + fbm3(sp * 6.0) * 5.0);
			vec3 rock = mix(land_b * 0.75, land_b * 0.45 + mantle * 0.3, strata);
			c_crust = mix(rock, c_crust, wall);
		}
		albedo += c_crust * w_crust;
	}
	if (w_mantle > 0.0) {
		float n = fbm(sp * 4.0);
		float vein = ridged(sp * 6.0 + vec3(0.0, t * 0.02, 0.0));
		albedo += mantle * (0.7 + 0.8 * n) * w_mantle;
		e_in += magma * smoothstep(0.8, 0.96, vein) * (0.9 + 0.35 * sin(t * 2.0 + n * 6.0)) * heat * w_mantle;
	}
	if (w_outer > 0.0) {
		float flow = fbm(sp * 5.0 + vec3(t * 0.15, 0.0, -t * 0.1));
		albedo += core_outer * 0.5 * w_outer;
		e_in += mix(magma, core_outer, flow) * (0.55 + 0.4 * flow) * heat * w_outer;
	}
	if (w_inner > 0.0) {
		albedo += core_inner * 0.6 * w_inner;
		e_in += core_inner * (0.6 + 0.2 * vnoise(sp * 12.0 + t * 0.3)) * heat * w_inner;
	}
	emit = emit * w_crust + e_in;
	// Luz em bandas (toon): três tons chapados e um brilho recortado do lado da estrela.
	vec3 L = normalize(light_pos - wpos);
	float lam = dot(normalize(wnrm), L);
	float light = mix(0.68, 0.9, hard(-0.3, lam));
	light = mix(light, 1.08, hard(0.45, lam));
	vec3 col = albedo * light;
	// Saturação acima do catálogo: cores vivas de desenho.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = max(mix(vec3(luma), col, 1.35), vec3(0.0));
	float spec = hard(0.93, lam) * w_crust;
	col = mix(col, col * 1.25 + vec3(0.12), spec * 0.5);
	// Volume sem contorno: a borda escurece suavemente (sombra de esfera), sem traço.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col *= mix(0.78, 1.0, smoothstep(0.0, 0.45, facing));
	// Reação ao impacto (emissiva, por cima de tudo).
	vec3 dn = normalize(opos);
	for (int i = 0; i < 4; i++) {
		vec4 id = imp_dir[i];
		if (id.w < 0.0) continue;
		vec3 ic = imp_col[i].rgb;
		float st = imp_col[i].a;
		float ang = acos(clamp(dot(dn, id.xyz), -1.0, 1.0));
		float spr = 0.02 + 0.08 * min(id.w, 0.6);
		float iheat = exp(-ang * ang / spr) * exp(-id.w * 1.1) * st;
		// Clarão em volta do ponto, do tamanho da onda da arma (não o hemisfério inteiro).
		float fr = 0.12 + 0.5 * min(imp_par[i].x, 1.6);
		float flash = exp(-ang * ang / (fr * fr)) * exp(-id.w * 7.0) * st;
		float ring = ripple(dn, id, imp_par[i], st);
		// Calor: branco no centro, cor da arma em volta, esfriando para brasa.
		vec3 hot = mix(ic, vec3(1.0, 0.97, 0.9), exp(-id.w * 4.0));
		emit += hot * iheat * 1.8 + mix(ic, vec3(1.0), 0.6) * ring * 0.9 + vec3(1.0, 0.97, 0.92) * flash * 0.45;
		// Rachaduras sísmicas: sete fendas que saem do ponto atingido, serpenteiam pela superfície,
		// crescem e esfriam de laranja para brasa.
		if (imp_par[i].w > 0.0) {
			vec3 n0 = id.xyz;
			vec3 t1 = normalize(cross(n0, abs(n0.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 t2 = cross(n0, t1);
			vec3 pr = dn - n0 * dot(dn, n0);
			float phi = atan(dot(pr, t2), dot(pr, t1));
			float reach = imp_par[i].w * clamp(id.w / 0.45, 0.0, 1.0);
			float seg = 6.2831853 / 7.0;
			// Fenda mais próxima: ângulo-base com desvio próprio e zigue-zague ao longo do caminho.
			float j = floor((phi + 3.1415927) / seg + 0.5);
			float hj = fract(sin(j * 17.13 + float(i) * 5.7) * 43758.55);
			float lj = reach * (0.55 + 0.45 * hj);
			float zz = 0.22 * sin(ang * 38.0 + j * 2.3) + 0.12 * sin(ang * 91.0 + j * 5.1);
			float phj = j * seg - 3.1415927 + (hj - 0.5) * 0.5 + zz;
			float m = abs(mod(phi - phj + 3.1415927, 6.2831853) - 3.1415927);
			float lateral = m * sin(max(ang, 0.001));
			float taper = clamp(1.0 - ang / max(lj, 0.001), 0.0, 1.0);
			float w = 0.01 + 0.03 * taper;
			float aa = fwidth(lateral);
			float inside = step(ang, lj) * smoothstep(0.03, 0.06, ang);
			float crack = (1.0 - smoothstep(w - aa, w + aa, lateral)) * inside;
			float rim = (1.0 - smoothstep(w * 2.2 - aa, w * 2.2 + aa, lateral)) * inside;
			float cool = clamp((id.w - 0.6) / 1.6, 0.0, 1.0);
			vec3 lava = mix(vec3(1.0, 0.78, 0.3), vec3(0.85, 0.2, 0.06), cool);
			col *= 1.0 - 0.55 * rim * (1.0 - cool * 0.5);
			emit += lava * crack * (1.0 - smoothstep(2.0, 3.0, id.w)) * 1.6;
		}
	}
	ALBEDO = col + emit;
}
