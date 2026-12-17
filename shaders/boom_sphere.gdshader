// Esfera de explosão de impacto, em 3D: cresce a partir do ponto atingido e fica meio enterrada no
// planeta (o teste de profundidade esconde a parte de dentro). Faixas chapadas, estilo cartoon:
// miolo branco, corpo na cor da arma e franja cromática (interna e externa) pela borda, que vem
// do ângulo entre a normal e a visão, e por isso funciona de qualquer ângulo de câmera.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

uniform vec3 body : source_color = vec3(0.72, 0.88, 1.0);
uniform vec3 mid : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 core : source_color = vec3(1.0);
uniform vec3 fr_out : source_color = vec3(1.0, 0.25, 0.35);
uniform vec3 fr_in : source_color = vec3(0.35, 0.95, 1.0);
uniform float alpha = 1.0;
uniform float fringe = 1.0;     // intensidade da franja (cai no fim)
uniform float core_size = 0.6;  // fração do miolo branco
uniform float seed = 0.0;
uniform float wobble = 0.03;    // ondulação da casca

float band(float edge, float x) {
	float w = fwidth(x) * 0.75;
	return smoothstep(edge - w, edge + w, x);
}

void vertex() {
	vec3 d = normalize(VERTEX);
	float w = sin(d.x * 9.0 + TIME * 11.0 + seed) * sin(d.y * 8.0 - TIME * 9.0) * sin(d.z * 10.0 + seed * 2.0);
	VERTEX += d * w * wobble;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = sqrt(1.0 - facing * facing);  // raio aparente: 0 no centro visto, 1 na silhueta
	vec3 col = core;
	col = mix(col, mid, band(core_size * 0.75, r));
	col = mix(col, body, band(0.74, r));
	col = mix(col, fr_in, band(0.84, r) * fringe);
	col = mix(col, fr_out, band(0.93, r) * fringe);
	ALBEDO = col;
	ALPHA = alpha;
}
