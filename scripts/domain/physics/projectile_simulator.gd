class_name ProjectileSimulator
extends RefCounted
## Simulador determinístico único: usado pela prévia, pela resolução real e pela IA.
## RK4 com passo fixo de 1/60 s, gravidade somada de todos os corpos (estrela, planetas,
## luas e corpos menores com massa), arrasto atmosférico dos planetas com atmosfera,
## posições dos corpos avaliadas nos subinstantes e colisão contínua contra corpos em movimento.
## Órbitas hierárquicas: luas orbitam planetas, que orbitam a estrela.

enum Step { CONTINUE, HIT, OUT_OF_BOUNDS, EXPIRED }

## Coeficiente de arrasto do jogo (UW⁻¹), calibrado para que um rasante numa atmosfera
## moderada desvie a trajetória de forma visível, sem impedir o tiro.
const DRAG_K: float = 0.006

var body_ids: Array[StringName] = []
var _gm: PackedFloat64Array = PackedFloat64Array()
var _radius: PackedFloat64Array = PackedFloat64Array()
var _orbits: Array[OrbitState] = []  # null para corpo estático
var _parent: PackedInt32Array = PackedInt32Array()  # índice do corpo pai ou -1
var _static_pos: PackedVector2Array = PackedVector2Array()
var _atm_pressure: PackedFloat64Array = PackedFloat64Array()
var _atm_height: PackedFloat64Array = PackedFloat64Array()
var _has_atmosphere: bool = false
var _is_planet: PackedByteArray = PackedByteArray()  # alvos válidos de espoleta de proximidade
var region_radius_uw: float = 1400.0
## Massas temporárias de eventos (anomalia gravitacional parada, cometa em linha reta):
## só gravidade, sem colisão. Posição = p0 + v·(tick − t0) / 60. Definidas pela sessão a partir do estado.
var _x_gm: PackedFloat64Array = PackedFloat64Array()
var _x_soft: PackedFloat64Array = PackedFloat64Array()
var _x_p0: PackedVector2Array = PackedVector2Array()
var _x_v: PackedVector2Array = PackedVector2Array()
var _x_t0: PackedInt32Array = PackedInt32Array()
## Massa presa a um corpo (índice; -1 = livre): a lente gravitacional acompanha o planeta.
var _x_body := PackedInt32Array()
var _xpos0: PackedVector2Array = PackedVector2Array()
var _xposh: PackedVector2Array = PackedVector2Array()
var _xpos1: PackedVector2Array = PackedVector2Array()

# Cache das posições dos corpos nos subinstantes RK4 de um tick (função pura do tick).
var _cache_tick: int = -1
const FRAME_CACHE_MAX := 4096
var _frame_cache: Dictionary = {}
var _x_sig := "<none>"
var _pos0: PackedVector2Array = PackedVector2Array()
var _posh: PackedVector2Array = PackedVector2Array()
var _pos1: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()

# Detalhes do último passo que terminou em colisão.
var hit_body_index: int = -1
var hit_fraction: float = 0.0
var hit_position: Vector2 = Vector2.ZERO
var hit_velocity: Vector2 = Vector2.ZERO


static func from_match(state: MatchState, catalog: ContentCatalog, g: float, region_radius: float) -> ProjectileSimulator:
	var sim := ProjectileSimulator.new()
	sim.region_radius_uw = region_radius
	# Ordem estável por ID; a estrela é estática.
	var bodies := []
	bodies.append({"id": state.star.entity_id, "gm": g * state.star.mass_um, "r": state.star.radius_uw,
		"orbit": null, "pos": state.star.position_uw, "atm": 0.0})
	for p in state.planets:
		var pdef: PlanetDefinition = catalog.planet(p.definition_id) if catalog != null else null
		bodies.append({"id": p.entity_id, "gm": g * p.mass_um, "r": p.radius_uw,
			"orbit": state.orbit_of_body(p.entity_id), "pos": Vector2.ZERO,
			"atm": pdef.atmosphere_pressure_atm if pdef != null else 0.0, "planet": true})
	for b in state.minor_bodies:
		bodies.append({"id": b.entity_id, "gm": g * b.mass_um, "r": b.radius_uw,
			"orbit": state.orbit_of_body(b.entity_id), "pos": Vector2.ZERO, "atm": 0.0})
	bodies.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
	# Corpos engolidos pelo buraco negro ficam no centro sem massa nem raio.
	for b in bodies:
		if state.star.is_consumed(b["id"]):
			b["gm"] = 0.0
			b["r"] = 0.0
			b["atm"] = 0.0
			b["planet"] = false
	for b in bodies:
		sim.body_ids.append(b["id"])
		sim._gm.append(b["gm"])
		sim._radius.append(b["r"])
		sim._orbits.append(b["orbit"])
		sim._static_pos.append(b["pos"])
		sim._atm_pressure.append(b["atm"])
		sim._atm_height.append(float(b["r"]) * PlanetDefinition.ATMOSPHERE_HEIGHT_FRACTION)
		sim._is_planet.append(1 if b.get("planet", false) else 0)
		if float(b["atm"]) > 0.0:
			sim._has_atmosphere = true
	for b in bodies:
		var o: OrbitState = b["orbit"]
		sim._parent.append(sim.body_ids.find(o.parent_body_id) if o != null else -1)
	return sim


## Atualiza massa e raio de um corpo (colapso da estrela, corpo engolido) sem refazer o simulador.
func set_body(id: StringName, gm: float, radius: float) -> void:
	var i := body_ids.find(id)
	if i < 0:
		return
	_gm[i] = gm
	_radius[i] = radius
	if radius <= 0.0:
		_atm_pressure[i] = 0.0
		_is_planet[i] = 0
	invalidate_frames()


## Substitui as massas temporárias. `masses`: [{gm, soft_r, p0, v, t0, body?}] em ordem estável.
## gm < 0 repele (lente gravitacional); `body` prende a massa à posição de um corpo.
func set_extra_masses(masses: Array) -> void:
	# Mesmas massas de antes: as posições guardadas continuam válidas.
	var sig := str(masses)
	if sig == _x_sig:
		return
	_x_sig = sig
	_x_gm = PackedFloat64Array()
	_x_soft = PackedFloat64Array()
	_x_p0 = PackedVector2Array()
	_x_v = PackedVector2Array()
	_x_t0 = PackedInt32Array()
	_x_body = PackedInt32Array()
	for m in masses:
		_x_body.append(int(m.get("body", -1)))
		_x_gm.append(float(m["gm"]))
		_x_soft.append(float(m["soft_r"]))
		_x_p0.append(m["p0"])
		_x_v.append(m["v"])
		_x_t0.append(int(m["t0"]))
	invalidate_frames()


func extra_gm(i: int) -> float:
	return _x_gm[i]


func extra_body(i: int) -> int:
	return _x_body[i]


func extra_mass_count() -> int:
	return _x_gm.size()


func extra_position(i: int, tick: int, frac: float = 0.0) -> Vector2:
	if _x_body[i] >= 0:
		return body_position(_x_body[i], tick, frac)
	return _x_p0[i] + _x_v[i] * ((float(tick - _x_t0[i]) + frac) * SimConstants.DT)


func _extra_accel(pos: Vector2, xframe: PackedVector2Array) -> Vector2:
	var acc := Vector2.ZERO
	for i in xframe.size():
		var d := xframe[i] - pos
		var r2 := maxf(d.length_squared(), _x_soft[i] * _x_soft[i])
		acc += d * (_x_gm[i] / (r2 * sqrt(r2)))
	return acc


func body_index(id: StringName) -> int:
	return body_ids.find(id)


func body_radius(index: int) -> float:
	return _radius[index]


func body_position(index: int, tick: int, frac: float) -> Vector2:
	var orbit := _orbits[index]
	if orbit == null:
		return _static_pos[index]
	var parent := _parent[index]
	var parent_pos := body_position(parent, tick, frac) if parent >= 0 else Vector2.ZERO
	return OrbitalModel.position_at(orbit, parent_pos, tick, frac)


func acceleration(pos: Vector2, tick: int, frac: float) -> Vector2:
	var acc := Vector2.ZERO
	for i in body_ids.size():
		if _gm[i] <= 0.0:
			continue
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
	for i in _x_gm.size():
		var d := extra_position(i, tick, frac) - pos
		var r2 := maxf(d.length_squared(), _x_soft[i] * _x_soft[i])
		acc += d * (_x_gm[i] / (r2 * sqrt(r2)))
	return acc


func _ensure_frame(tick: int) -> void:
	if tick == _cache_tick:
		return
	# As posições dos corpos são função pura do tick: guardadas por tick, para que prévias
	# repetidas (mira arrastando, busca da IA) não recalculem as órbitas a cada simulação.
	var hit = _frame_cache.get(tick)
	if hit != null:
		_pos0 = hit[0]
		_posh = hit[1]
		_pos1 = hit[2]
		_vel = hit[3]
		_xpos0 = hit[4]
		_xposh = hit[5]
		_xpos1 = hit[6]
		_cache_tick = tick
		return
	var n := body_ids.size()
	var p0 := PackedVector2Array()
	var ph := PackedVector2Array()
	var p1 := PackedVector2Array()
	var vel := PackedVector2Array()
	p0.resize(n)
	ph.resize(n)
	p1.resize(n)
	vel.resize(n)
	for i in n:
		p0[i] = body_position(i, tick, 0.0)
		ph[i] = body_position(i, tick, 0.5)
		p1[i] = body_position(i, tick, 1.0)
		vel[i] = (p1[i] - p0[i]) / SimConstants.DT
	var xn := _x_gm.size()
	var x0 := PackedVector2Array()
	var xh := PackedVector2Array()
	var x1 := PackedVector2Array()
	x0.resize(xn)
	xh.resize(xn)
	x1.resize(xn)
	for i in xn:
		x0[i] = extra_position(i, tick, 0.0)
		xh[i] = extra_position(i, tick, 0.5)
		x1[i] = extra_position(i, tick, 1.0)
	_pos0 = p0
	_posh = ph
	_pos1 = p1
	_vel = vel
	_xpos0 = x0
	_xposh = xh
	_xpos1 = x1
	if _frame_cache.size() >= FRAME_CACHE_MAX:
		_frame_cache.clear()
	_frame_cache[tick] = [p0, ph, p1, vel, x0, xh, x1]
	_cache_tick = tick


## Esquece as posições guardadas (órbita mudou: impulso, colapso, corpo engolido).
func invalidate_frames() -> void:
	_frame_cache.clear()
	_cache_tick = -1


## Mesma fórmula de acceleration(), com posições de corpos já avaliadas no subinstante.
func _accel(pos: Vector2, frame: PackedVector2Array) -> Vector2:
	var acc := Vector2.ZERO
	for i in frame.size():
		if _gm[i] <= 0.0:
			continue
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


## Arrasto quadrático relativo à atmosfera (que acompanha o planeta). Densidade decresce
## linearmente da superfície até o topo da atmosfera.
func _drag(pos: Vector2, v: Vector2, frame: PackedVector2Array, factor: float) -> Vector2:
	if factor <= 0.0 or not _has_atmosphere:
		return Vector2.ZERO
	var acc := Vector2.ZERO
	for i in frame.size():
		var pressure := _atm_pressure[i]
		if pressure <= 0.0:
			continue
		var dist := pos.distance_to(frame[i]) - _radius[i]
		var h := _atm_height[i]
		if dist >= h:
			continue
		var density := pressure * clampf(1.0 - dist / h, 0.0, 1.0)
		var vrel := v - _vel[i]
		acc -= vrel * (DRAG_K * factor * density * vrel.length())
	return acc


## Densidade atmosférica relativa no ponto (0 fora de atmosferas). Usada pela prévia/HUD.
func atmosphere_density_at(pos: Vector2, tick: int) -> float:
	var best := 0.0
	for i in body_ids.size():
		if _atm_pressure[i] <= 0.0:
			continue
		var dist := pos.distance_to(body_position(i, tick, 0.0)) - _radius[i]
		if dist < _atm_height[i]:
			best = maxf(best, _atm_pressure[i] * clampf(1.0 - dist / _atm_height[i], 0.0, 1.0))
	return best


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
	var drag := p.drag_factor
	var k1p := v0
	var k1v := (_accel(p0, _pos0) + _extra_accel(p0, _xpos0)) * g + _thrust(k1p, thrust) + _drag(p0, k1p, _pos0, drag)
	var k2p := v0 + k1v * (dt * 0.5)
	var q2 := p0 + k1p * (dt * 0.5)
	var k2v := (_accel(q2, _posh) + _extra_accel(q2, _xposh)) * g + _thrust(k2p, thrust) + _drag(q2, k2p, _posh, drag)
	var k3p := v0 + k2v * (dt * 0.5)
	var q3 := p0 + k2p * (dt * 0.5)
	var k3v := (_accel(q3, _posh) + _extra_accel(q3, _xposh)) * g + _thrust(k3p, thrust) + _drag(q3, k3p, _posh, drag)
	var k4p := v0 + k3v * dt
	var q4 := p0 + k3p * dt
	var k4v := (_accel(q4, _pos1) + _extra_accel(q4, _xpos1)) * g + _thrust(k4p, thrust) + _drag(q4, k4p, _pos1, drag)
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
		if r <= 0.0:
			continue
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
	# Espoleta de proximidade: detona perto de um planeta que não seja o de origem.
	if p.proximity_fuse_uw > 0.0:
		for i in body_ids.size():
			if _is_planet[i] == 0 or body_ids[i] == p.origin_planet_id:
				continue
			if p1.distance_to(_pos1[i]) - _radius[i] <= p.proximity_fuse_uw:
				hit_body_index = i
				hit_fraction = 1.0
				hit_position = p1
				hit_velocity = v1
				p.position_uw = p1
				p.velocity_uw_s = v1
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
