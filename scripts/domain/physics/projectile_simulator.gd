class_name ProjectileSimulator
extends RefCounted
## Simulador determinístico único: usado pela prévia, pela resolução real e pela IA.
## RK4 com passo fixo de 1/60 s, gravidade somada de todos os corpos, posições dos corpos
## avaliadas nos subinstantes, e colisão contínua contra corpos em movimento.

enum Step { CONTINUE, HIT, OUT_OF_BOUNDS, EXPIRED }

var body_ids: Array[StringName] = []
var _gm: PackedFloat64Array = PackedFloat64Array()
var _radius: PackedFloat64Array = PackedFloat64Array()
var _orbits: Array[OrbitState] = []  # null para corpo estático
var _static_pos: PackedVector2Array = PackedVector2Array()
var _parent_pos: PackedVector2Array = PackedVector2Array()
var region_radius_uw: float = 1400.0

# Cache das posições dos corpos nos subinstantes RK4 de um tick (função pura do tick).
var _cache_tick: int = -1
var _pos0: PackedVector2Array = PackedVector2Array()
var _posh: PackedVector2Array = PackedVector2Array()
var _pos1: PackedVector2Array = PackedVector2Array()

# Detalhes do último passo que terminou em colisão.
var hit_body_index: int = -1
var hit_fraction: float = 0.0
var hit_position: Vector2 = Vector2.ZERO
var hit_velocity: Vector2 = Vector2.ZERO


static func from_match(state: MatchState, g: float, region_radius: float) -> ProjectileSimulator:
	var sim := ProjectileSimulator.new()
	sim.region_radius_uw = region_radius
	# Ordem estável por ID; a estrela é estática e serve de pai das órbitas.
	var bodies := []
	bodies.append({"id": state.star.entity_id, "gm": g * state.star.mass_um, "r": state.star.radius_uw,
		"orbit": null, "pos": state.star.position_uw})
	for p in state.planets:
		bodies.append({"id": p.entity_id, "gm": g * p.mass_um, "r": p.radius_uw,
			"orbit": state.get_orbit(p.orbit_id), "pos": Vector2.ZERO})
	bodies.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
	for b in bodies:
		sim.body_ids.append(b["id"])
		sim._gm.append(b["gm"])
		sim._radius.append(b["r"])
		sim._orbits.append(b["orbit"])
		sim._static_pos.append(b["pos"])
		sim._parent_pos.append(state.star.position_uw)
	return sim


func body_index(id: StringName) -> int:
	return body_ids.find(id)


func body_radius(index: int) -> float:
	return _radius[index]


func body_position(index: int, tick: int, frac: float) -> Vector2:
	var orbit := _orbits[index]
	if orbit == null:
		return _static_pos[index]
	return OrbitalModel.position_at(orbit, _parent_pos[index], tick, frac)


func acceleration(pos: Vector2, tick: int, frac: float) -> Vector2:
	var acc := Vector2.ZERO
	for i in body_ids.size():
		var d := body_position(i, tick, frac) - pos
		var r2 := d.length_squared()
		var rmin := _radius[i]
		# Nunca avaliar dentro do raio sólido; protege contra singularidade.
		if r2 < rmin * rmin:
			r2 = rmin * rmin
		if r2 <= 0.0:
			continue
		var r := sqrt(r2)
		acc += d * (_gm[i] / (r2 * r))
	return acc


func _ensure_frame(tick: int) -> void:
	if tick == _cache_tick:
		return
	var n := body_ids.size()
	_pos0.resize(n)
	_posh.resize(n)
	_pos1.resize(n)
	for i in n:
		_pos0[i] = body_position(i, tick, 0.0)
		_posh[i] = body_position(i, tick, 0.5)
		_pos1[i] = body_position(i, tick, 1.0)
	_cache_tick = tick


## Mesma fórmula de acceleration(), com posições de corpos já avaliadas no subinstante.
func _accel(pos: Vector2, frame: PackedVector2Array) -> Vector2:
	var acc := Vector2.ZERO
	for i in frame.size():
		var d := frame[i] - pos
		var r2 := d.length_squared()
		var rmin := _radius[i]
		if r2 < rmin * rmin:
			r2 = rmin * rmin
		if r2 <= 0.0:
			continue
		var r := sqrt(r2)
		acc += d * (_gm[i] / (r2 * r))
	return acc


static func _thrust(v: Vector2, accel: float) -> Vector2:
	if accel <= 0.0:
		return Vector2.ZERO
	var l := v.length()
	return v * (accel / l) if l > 0.0 else Vector2.ZERO


## Avança um projétil um passo físico a partir de `tick`. Muta o projétil.
## Gravidade escalada por `gravity_scale`; propulsão ao longo da velocidade enquanto
## `age_ticks < thrust_ticks`; guiagem gira a velocidade em direção ao alvo, limitada por passo.
func step(p: ProjectileState, tick: int) -> Step:
	var dt := SimConstants.DT
	var p0 := p.position_uw
	var v0 := p.velocity_uw_s
	var g := p.gravity_scale
	var thrust := p.thrust_accel_uw_s2 if p.age_ticks < p.thrust_ticks else 0.0
	_ensure_frame(tick)
	var k1p := v0
	var k1v := _accel(p0, _pos0) * g + _thrust(k1p, thrust)
	var k2p := v0 + k1v * (dt * 0.5)
	var k2v := _accel(p0 + k1p * (dt * 0.5), _posh) * g + _thrust(k2p, thrust)
	var k3p := v0 + k2v * (dt * 0.5)
	var k3v := _accel(p0 + k2p * (dt * 0.5), _posh) * g + _thrust(k3p, thrust)
	var k4p := v0 + k3v * dt
	var k4v := _accel(p0 + k3p * dt, _pos1) * g + _thrust(k4p, thrust)
	var p1 := p0 + (k1p + k2p * 2.0 + k3p * 2.0 + k4p) * (dt / 6.0)
	var v1 := v0 + (k1v + k2v * 2.0 + k3v * 2.0 + k4v) * (dt / 6.0)
	if p.guidance_turn_rate_rad_s > 0.0 and not String(p.guidance_target_id).is_empty():
		var ti := body_index(p.guidance_target_id)
		if ti >= 0 and v1.length_squared() > 0.0:
			var want := (_pos1[ti] - p1).angle()
			var turn := clampf(angle_difference(v1.angle(), want), -p.guidance_turn_rate_rad_s * dt, p.guidance_turn_rate_rad_s * dt)
			v1 = v1.rotated(turn)

	var best_s := 2.0
	var best_i := -1
	var seg := p1 - p0
	for i in body_ids.size():
		var c0 := _pos0[i]
		var c1 := _pos1[i]
		var d0 := p0 - c0
		var dd := seg - (c1 - c0)
		var r := _radius[i]
		var c := d0.dot(d0) - r * r
		var s := -1.0
		if c <= 0.0:
			s = 0.0
		else:
			var a := dd.dot(dd)
			if a > 0.0:
				var b := 2.0 * d0.dot(dd)
				var disc := b * b - 4.0 * a * c
				if disc >= 0.0:
					s = (-b - sqrt(disc)) / (2.0 * a)
		if s >= 0.0 and s <= 1.0 and s < best_s:
			best_s = s
			best_i = i
	if best_i >= 0:
		hit_body_index = best_i
		hit_fraction = best_s
		hit_position = p0 + seg * best_s
		hit_velocity = v0.lerp(v1, best_s)
		p.position_uw = hit_position
		p.velocity_uw_s = hit_velocity
		p.age_ticks += 1
		return Step.HIT
	p.position_uw = p1
	p.velocity_uw_s = v1
	p.age_ticks += 1
	if p1.length() > region_radius_uw:
		return Step.OUT_OF_BOUNDS
	if p.age_ticks >= p.lifetime_ticks:
		return Step.EXPIRED
	return Step.CONTINUE


## Prévia: simula sem commit até colisão, saída da região ou fim da vida útil.
## `max_ticks` > 0 limita o horizonte (resultado HORIZON se nada ocorrer antes).
func simulate(projectile: ProjectileState, start_tick: int, target_body_id: StringName = &"", sample_every: int = 2, max_ticks: int = 0) -> TrajectoryResult:
	var p := projectile.duplicate_state()
	var result := TrajectoryResult.new()
	var target := body_index(target_body_id) if not String(target_body_id).is_empty() else -1
	result.points.append(p.position_uw)
	var tick := start_tick
	while true:
		var outcome := step(p, tick)
		if target >= 0:
			var dist := p.position_uw.distance_to(body_position(target, tick, 1.0)) - _radius[target]
			result.closest_target_distance_uw = minf(result.closest_target_distance_uw, maxf(dist, 0.0))
		result.flight_ticks += 1
		if outcome == Step.CONTINUE and max_ticks > 0 and result.flight_ticks >= max_ticks:
			result.points.append(p.position_uw)
			result.outcome = TrajectoryResult.Outcome.HORIZON
			result.end_tick = tick
			result.end_fraction = 1.0
			result.impact_position = p.position_uw
			result.impact_velocity = p.velocity_uw_s
			break
		if outcome == Step.CONTINUE:
			if result.flight_ticks % sample_every == 0:
				result.points.append(p.position_uw)
			tick += 1
			continue
		result.points.append(p.position_uw)
		result.end_tick = tick
		if outcome == Step.HIT:
			result.outcome = TrajectoryResult.Outcome.HIT
			result.hit_body_id = body_ids[hit_body_index]
			result.end_fraction = hit_fraction
			result.impact_position = hit_position
			result.impact_velocity = hit_velocity
			if hit_body_index == target:
				result.closest_target_distance_uw = 0.0
		else:
			result.outcome = TrajectoryResult.Outcome.OUT_OF_BOUNDS if outcome == Step.OUT_OF_BOUNDS else TrajectoryResult.Outcome.EXPIRED
			result.end_fraction = 1.0
			result.impact_position = p.position_uw
		break
	return result
