// Peças 3D da explosão no ar, estilo cartoon: bolhas de fogo com três faixas de luz chapadas
// (sombra, base e brilho, vindas de uma luz fixa no mundo), casca da onda de choque (só a borda
// aparece) e peças de cor pura (clarão, faíscas e brasas).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.3);
uniform float alpha = 1.0;
uniform int mode = 0;  // 0 = bolha, 1 = casca de onda, 2 = cor pura
uniform vec3 light_dir = vec3(-0.5, 0.75, -0.45);

void fragment() {
	vec3 c = color;
	float a = alpha;
	if (mode == 0) {
		vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float l = dot(nw, normalize(light_dir));
		float w = fwidth(l);
		c = color * 0.66;
		c = mix(c, color, smoothstep(-0.2 - w, -0.2 + w, l));
		c = mix(c, mix(color, vec3(1.0), 0.45), smoothstep(0.55 - w, 0.55 + w, l));
	} else if (mode == 1) {
		float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		a *= pow(rim, 2.2) + 0.06;
	}
	ALBEDO = c;
	ALPHA = a;
}
