shader_type spatial;
// Fenda cósmica do modo Incursão: rasgo vertical com borda serrilhada brilhante, interior escuro
// com redemoinho de energia e estrelas do outro lado. Sempre de frente para a câmera.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform vec3 edge_color : source_color = vec3(0.92, 0.5, 1.0);
uniform vec3 energy_color : source_color = vec3(0.35, 0.9, 1.0);
uniform float seed = 0.0;

float h1(float n) { return fract(sin(n) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb * mat4(vec4(sx, 0, 0, 0), vec4(0, sy, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = TIME;
	float y = p.y;
	float env = pow(max(1.0 - y * y, 0.0), 0.75);
	// Largura do rasgo: estreita, serrilhada e pulsando.
	float jag = 0.55 + 0.3 * n1(y * 7.0 + seed + t * 0.6) + 0.15 * n1(y * 23.0 - t * 1.3 + seed * 3.0);
	float w = 0.5 * env * jag * open;
	float xo = 0.06 * sin(y * 5.0 + t * 0.8 + seed) * open;
	float d = abs(p.x - xo) / max(w, 0.0001);
	float aa = min(fwidth(d), 0.5);
	float inside = (1.0 - smoothstep(1.0 - aa, 1.0 + aa, d)) * smoothstep(0.0, 0.08, env);
	// Interior: escuro, redemoinho e estrelas.
	vec2 q = vec2((p.x - xo) / max(w, 0.0001), y);
	float swirl = n1(q.y * 6.0 + q.x * 2.0 - t * 2.4 + seed) * n1(q.y * 3.0 - t * 1.1);
	float stars = step(0.985, h2(floor((p + vec2(0.0, t * 0.05)) * 90.0)));
	vec3 inner = mix(vec3(0.04, 0.0, 0.1), mix(energy_color, edge_color, 0.5 + 0.5 * sin(q.y * 4.0 + t)) * 0.8,
		smoothstep(0.3, 0.85, swirl) * 0.75) + stars * 0.9;
	// Borda incandescente e brilho em volta.
	float rim = inside * smoothstep(0.5, 1.0, d);
	float glow = exp(-max(d - 1.0, 0.0) * 1.1) * (1.0 - inside) * env * open;
	vec3 col = mix(inner, mix(energy_color, vec3(1.0), 0.5), rim);
	col = mix(col, edge_color, glow * (1.0 - inside));
	ALBEDO = col;
	ALPHA = clamp(inside * 0.97 + glow * 0.75, 0.0, 1.0);
}
