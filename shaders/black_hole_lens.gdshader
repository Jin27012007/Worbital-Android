// Anel de fótons e lente gravitacional em billboard: aro fino e brilhante em volta do horizonte,
// halo violeta e um leve escurecimento do fundo perto do buraco negro.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float inner = 0.2;  // raio do horizonte no UV (0..0.5)
uniform vec3 ring_color : source_color = vec3(1.0, 0.8, 0.55);
uniform vec3 halo_color : source_color = vec3(0.6, 0.3, 1.0);
uniform float intensity = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float d = (r - inner) / inner;
	float ring = exp(-pow(d / 0.06, 2.0)) * (0.85 + 0.15 * sin(a * 3.0 + TIME * 2.0));
	float halo = exp(-max(d, 0.0) * 3.5) * smoothstep(0.5, 0.3, r) * step(inner, r) * 0.45;
	vec3 c = ring_color * ring * 1.6 + halo_color * halo;
	ALBEDO = c * intensity;
	ALPHA = clamp((ring + halo) * intensity, 0.0, 1.0);
}
