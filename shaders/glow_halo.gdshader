// Halo de brilho em 3D: uma esfera translúcida, forte no centro visto e sumindo para a borda.
// Fica em volta de impactos, brasas e projéteis. Sem teste de profundidade: o brilho é luz
// espalhada, então não é cortado pela superfície. Mistura em vez de soma: somar estourava para
// branco nas regiões claras do planeta e deixava à mostra as bordas duras das cores cartoon.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.4);
uniform float intensity = 1.0;
uniform float falloff = 2.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float g = pow(facing, falloff);
	ALBEDO = mix(color, vec3(1.0), pow(facing, 6.0) * 0.6);
	ALPHA = clamp(g * intensity * 0.75, 0.0, 0.9);
}
