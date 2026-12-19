// Sombra do horizonte de eventos: disco preto em billboard com borda suave, puxado para a frente
// (na direção da câmera) para cobrir a parte do disco de acreção que passa diante do buraco negro.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float lift = 0.0;   // deslocamento para a câmera (unidades do mundo)

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(INV_VIEW_MATRIX[3].xyz - center);
	mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(center + to_cam * lift, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * bb * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.86, r);
}
