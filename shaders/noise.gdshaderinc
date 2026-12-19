// Ruído 3D de valor + fbm, procedural (sem texturas), compartilhado pelos shaders do sistema.
float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

// fbm "rugoso" (cristas), bom para veios de lava e fendas.
float ridged(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * (1.0 - abs(vnoise(p) * 2.0 - 1.0));
		p = p * 2.1 + vec3(5.1, 1.3, 7.7);
		a *= 0.5;
	}
	return s;
}

// fbm curto (3 oitavas): para distorções e máscaras grandes, onde as oitavas finas não aparecem.
float fbm3(vec3 p) {
	float s = 0.5 * vnoise(p);
	p = p * 2.03 + vec3(1.7, 9.2, 3.1);
	s += 0.25 * vnoise(p);
	p = p * 2.03 + vec3(1.7, 9.2, 3.1);
	s += 0.125 * vnoise(p);
	return s * (0.96875 / 0.875);
}
