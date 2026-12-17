// Escudo planetário: casca de energia com borda de Fresnel e padrão hexagonal suave que corre.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec4 color : source_color = vec4(0.4, 0.85, 1.0, 0.3);

varying vec3 opos;

void vertex() {
	opos = VERTEX;
}

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(f, 3.0);
	vec3 p = normalize(opos) * 18.0;
	float hex = abs(sin(p.x + TIME * 0.6) * sin(p.y * 0.866 + p.z * 0.5) * sin(p.z - TIME * 0.4));
	float lines = smoothstep(0.92, 1.0, 1.0 - hex) * 0.35;
	float a = color.a * (rim * 1.4 + lines * rim + 0.04);
	ALBEDO = color.rgb * a * 2.0;
	ALPHA = clamp(a, 0.0, 1.0);
}
