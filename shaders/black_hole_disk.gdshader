// Disco de acreção / redemoinho do buraco negro: plano horizontal com braços em espiral que giram
// (mais rápido perto do horizonte), quente e branco por dentro, alaranjado e violeta por fora.
// O mesmo shader faz o redemoinho grande e tênue que cobre as órbitas.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/noise.gdshaderinc"

uniform float inner = 0.08;      // raio do horizonte no UV (0..0.5)
uniform vec3 hot : source_color = vec3(1.0, 0.92, 0.7);
uniform vec3 warm : source_color = vec3(1.0, 0.45, 0.12);
uniform vec3 cool : source_color = vec3(0.55, 0.25, 0.95);
uniform float intensity = 1.0;
uniform float arms = 3.0;
uniform float twist = 5.0;       // quanto os braços enrolam
uniform float speed = 1.2;
uniform float falloff = 3.0;
uniform float fade = 1.0;        // 0..1: entrada do disco no colapso

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv) * 2.0;              // 0 no centro, 1 na borda
	float ri = inner * 2.0;
	if (r < ri * 0.98 || r > 1.0) { discard; }
	float a = atan(uv.y, uv.x);
	float x = (r - ri) / (1.0 - ri);         // 0 no horizonte, 1 na borda
	float t = TIME;
	// Rotação diferencial: o miolo gira bem mais rápido que a borda (aparência de redemoinho).
	// Duas camadas defasadas que reiniciam em ciclos evitam que os braços enrolem sem fim.
	float cyc = 7.0;
	float w = speed / (0.15 + x);
	float arm = 0.0;
	float spin = 0.0;
	for (int i = 0; i < 2; i++) {
		float ph = fract(t / cyc + float(i) * 0.5);
		float sp = (ph - 0.5) * cyc * w + t * speed * 0.6;
		float wt = 1.0 - abs(2.0 * ph - 1.0);
		arm += wt * pow(0.5 + 0.5 * sin(arms * a + twist * log(r + 0.02) * 2.0 + sp), 2.2);
		spin += wt * sp;
	}
	float grain = fbm3(vec3(cos(a + spin * 0.3) * r * 6.0, sin(a + spin * 0.3) * r * 6.0, t * 0.1));
	float body = exp(-x * falloff) * (0.35 + 0.9 * arm) * (0.75 + 0.5 * grain);
	float rim = exp(-pow((r - ri) / (0.05 + ri * 0.15), 2.0)) * 0.9;
	float edge = smoothstep(1.0, 0.75, r) * smoothstep(ri * 0.98, ri * 1.08, r);
	vec3 col = mix(cool, warm, exp(-x * 2.2));
	col = mix(col, hot, exp(-x * 7.0));
	float v = (body + rim) * edge * intensity * fade;
	ALBEDO = col * v;
	ALPHA = clamp(v, 0.0, 1.0);
}
