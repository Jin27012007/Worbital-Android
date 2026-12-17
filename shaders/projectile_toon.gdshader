// Projéteis 3D em estilo cartoon: luz em bandas vinda de cima (vista superior), brilho recortado
// e partes incandescentes (glow) sem sombreamento. Sem contorno.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 color : source_color = vec3(1.0);
uniform float glow = 0.0;

float hard(float e, float x) { float w = max(fwidth(x) * 0.75, 0.002); return smoothstep(e - w, e + w, x); }

void fragment() {
	vec3 L = normalize(vec3(-0.35, 0.55, 0.75));
	float lam = dot(normalize(NORMAL), L);
	float light = mix(0.58, 0.9, hard(-0.15, lam));
	light = mix(light, 1.12, hard(0.5, lam));
	vec3 col = color * light;
	col = mix(col, vec3(1.0), hard(0.88, lam) * 0.55);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 hot = mix(color * 1.25, vec3(1.0), smoothstep(0.35, 0.95, facing) * 0.8);
	ALBEDO = mix(col, hot, glow);
}
