// Halo de brilho dos projéteis de energia: igual ao glow_halo, mas com teste de profundidade,
// para o modelo do projétil (opaco, por dentro do halo) continuar visível.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.4);
uniform float intensity = 1.0;
uniform float falloff = 2.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float g = pow(facing, falloff);
	ALBEDO = mix(color, vec3(1.0), pow(facing, 6.0) * 0.6);
	ALPHA = clamp(g * intensity * 0.75, 0.0, 0.9);
}
