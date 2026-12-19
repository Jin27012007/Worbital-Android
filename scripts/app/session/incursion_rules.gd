class_name IncursionRules
extends RefCounted
## Modo Incursão: uma fenda cósmica se abre na borda do sistema e dela sai um planeta errante
## (o último participante, uma IA) em linha reta, em rota de colisão com o planeta do jogador.
## Só há duas saídas: repelir o intruso (desviar a rota com impactos, poços gravitacionais e
## lentes) ou vencer a guerra destruindo o núcleo dele. Se ele chegar, os dois planetas se
## despedaçam e o alvo perde.
##
## A trajetória é analítica (OrbitState.MODEL_INCURSION): p0 + v·t + Σ Δv·(t − tᵢ). Cada impulso é
## gravado no estado, então prévia, IA, save e reprodução continuam determinísticos.

const STATUS_ACTIVE: String = "active"
const STATUS_REPELLED: String = "repelled"   # passou longe do alvo
const STATUS_DESTROYED: String = "destroyed" # núcleo destruído pelas armas
const STATUS_IMPACT: String = "impact"       # atingiu o alvo
const STATUS_CRASHED: String = "crashed"     # desviado contra outro planeta ou a estrela
const STATUS_TARGET_LOST: String = "target_lost" # o alvo caiu antes por outra mão: o intruso para

## Planeta errante usado pelo intruso (fora do sorteio das arenas).
const ROGUE_PLANET_ID: StringName = &"planet.rogue.erebus"
## Distância da fenda à estrela, em fração do raio da região.
const RIFT_DISTANCE_FRAC: float = 0.72
## Contato entre planetas: soma dos raios × este fator (limite de Roche do jogo). Bate com o
## contato visual, em que os planetas são desenhados 3,6× maiores e as órbitas 1,75× afastadas.
const CONTACT_SCALE: float = 2.0
## Folga exigida da rota nominal para os outros planetas e para a estrela (UW).
const PATH_CLEARANCE_UW: float = 40.0
const STAR_CLEARANCE_UW: float = 260.0
## Desvio por impacto: UW/s por ponto de dano, para a massa de referência.
const DEFLECT_PER_DAMAGE: float = 0.09
const REFERENCE_MASS_UM: float = 30000.0
## Puxão de poços gravitacionais e empurrão de lentes sobre o planeta, por turno (fração da física
## dos projéteis: o planeta é muito mais difícil de mover).
const FIELD_PULL_SCALE: float = 0.15
## Passos e horizonte da previsão de aproximação (ticks).
const FORECAST_STEP_TICKS: int = 4
const FORECAST_MIN_HORIZON_TICKS: int = 1800
const FORECAST_PAST_ETA_TICKS: int = 1200
const SCORE_REPELLED: int = 120


static func is_active(state: MatchState) -> bool:
	return not state.incursion.is_empty() and String(state.incursion.get("status", "")) == STATUS_ACTIVE


static func invader_planet_id(state: MatchState) -> StringName:
	return StringName(state.incursion.get("planet", ""))


static func target_planet_id(state: MatchState) -> StringName:
	return StringName(state.incursion.get("target", ""))


static func is_invader_planet(state: MatchState, planet_id: StringName) -> bool:
	return not state.incursion.is_empty() and planet_id == invader_planet_id(state)


static func contact_distance(a: float, b: float) -> float:
	return (a + b) * CONTACT_SCALE


static func ticks_per_round(state: MatchState) -> int:
	return maxi(1, state.participants.size()) * state.turn_physics_ticks


## Converte o último participante em intruso: planeta errante saindo da fenda, mirado para chegar
## à posição do alvo depois de `eta_rounds` rodadas.
static func setup(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition, eta_rounds: int) -> void:
	if s.participants.size() < 2 or eta_rounds <= 0:
		return
	var invader: ParticipantState = s.participants[-1]
	var target_planet := s.home_planet(s.participants[0].entity_id)
	var planet := s.home_planet(invader.entity_id)
	var rogue := catalog.planet(ROGUE_PLANET_ID)
	if rogue != null:
		planet.definition_id = rogue.definition_id
		planet.mass_um = rogue.base_mass_um
		planet.radius_uw = rogue.base_radius_uw
		planet.build_slots = maxi(planet.build_slots, rogue.build_slots)
		EconomyRules.recompute_derived(catalog, s, planet, scenario)
		planet.combat.shield = planet.combat.shield_max
	# Planeta errante: núcleo 20% mais resistente que o dos planetas do sistema.
	planet.combat.core_max = int(round(float(scenario.core_max) * 1.2))
	planet.combat.core = planet.combat.core_max
	var orbit := s.orbit_of_body(planet.entity_id)
	# As luas do planeta, se houver, viajam com ele.
	var t_hit := eta_rounds * ticks_per_round(s)
	var star_pos := s.star.position_uw
	var p_hit := s.body_position(target_planet.entity_id, t_hit) - star_pos
	var rift_r := scenario.region_radius_uw * RIFT_DISTANCE_FRAC
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("incursion:%d" % s.root_seed)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var offsets := [0.62, 0.52, 0.72, 0.44, 0.8]
	var best_p0 := Vector2.ZERO
	var best_v := Vector2.ZERO
	var best_score := -INF
	for k in offsets.size() * 2:
		var ang := p_hit.angle() + PI * float(offsets[k >> 1]) * (side if k % 2 == 0 else -side)
		var p0 := Vector2.from_angle(ang) * rift_r
		var v := (p_hit - p0) / (float(t_hit) * SimConstants.DT)
		var clearance := _nominal_clearance(s, planet, target_planet, p0, v, t_hit)
		if clearance > best_score:
			best_score = clearance
			best_p0 = p0
			best_v = v
		if clearance >= 0.0:
			break
	orbit.orbit_model = OrbitState.MODEL_INCURSION
	orbit.parent_body_id = s.star.entity_id
	orbit.track_p0 = best_p0
	orbit.track_v = best_v
	orbit.track_t0 = 0
	orbit.impulses = []
	s.incursion = {
		"planet": String(planet.entity_id), "invader": String(invader.entity_id),
		"target": String(target_planet.entity_id), "status": STATUS_ACTIVE,
		"rift": [best_p0.x + star_pos.x, best_p0.y + star_pos.y], "eta_tick": t_hit,
		"deflection_uw_s": 0.0, "end_round": -1, "end_tick": -1, "other": "",
	}


## Menor folga da rota nominal (antes da chegada) para a estrela e os outros planetas.
static func _nominal_clearance(s: MatchState, planet: PlanetState, target: PlanetState, p0: Vector2, v: Vector2, t_hit: int) -> float:
	var best := INF
	var star_pos := s.star.position_uw
	var t := 0
	while t < t_hit - 30:
		var pos := star_pos + p0 + v * (float(t) * SimConstants.DT)
		best = minf(best, pos.distance_to(star_pos) - (s.star.radius_uw + STAR_CLEARANCE_UW))
		for other in s.planets:
			if other == planet or other == target:
				continue
			var d := pos.distance_to(s.body_position(other.entity_id, t))
			best = minf(best, d - contact_distance(planet.radius_uw, other.radius_uw) - PATH_CLEARANCE_UW)
		t += 20
	return best


## Previsão da aproximação ao alvo com a rota atual: menor distância, quando, e se há colisão.
static func forecast(state: MatchState) -> Dictionary:
	if not is_active(state):
		return {}
	var pid := invader_planet_id(state)
	var tid := target_planet_id(state)
	var a := state.get_planet(pid)
	var b := state.get_planet(tid)
	var contact := contact_distance(a.radius_uw, b.radius_uw)
	var now := state.simulation_tick
	var min_d := INF
	var min_t := now
	var contact_t := -1
	# Horizonte: até bem depois da chegada nominal (a distância pode subir antes de descer, porque o
	# alvo anda na órbita), para "afastando" só valer quando não há aproximação nenhuma pela frente.
	var horizon := maxi(FORECAST_MIN_HORIZON_TICKS, int(state.incursion["eta_tick"]) + FORECAST_PAST_ETA_TICKS - now)
	var t := now
	while t <= now + horizon:
		var d := state.body_position(pid, t).distance_to(state.body_position(tid, t))
		if d < min_d:
			min_d = d
			min_t = t
		if d < contact and contact_t < 0:
			contact_t = t
		t += FORECAST_STEP_TICKS
	var tpr := ticks_per_round(state)
	var when := contact_t if contact_t >= 0 else min_t
	return {"min_distance_uw": min_d, "min_tick": min_t, "contact_uw": contact, "contact_tick": contact_t,
		"collision": contact_t >= 0, "clearance_uw": min_d - contact,
		"distance_uw": state.body_position(pid, now).distance_to(state.body_position(tid, now)),
		"rounds_left": int(ceil(float(when - now) / float(tpr))), "receding": min_t == now}


## Desvio de um impacto (UW/s): empurra na direção do projétil. Cinético e explosivo empurram mais;
## energia quase nada; o canhão repulsor (classe gravítica) triplica; armas de desvio usam `deflection_factor`.
static func impact_delta_v(catalog: ContentCatalog, planet: PlanetState, proj: ProjectileState, proj_velocity: Vector2) -> Vector2:
	if proj_velocity.length_squared() < 0.0001:
		return Vector2.ZERO
	var wdef := catalog.weapon(proj.weapon_definition_id)
	# O tipo de dano do projétil (a munição pode trocá-lo); armas de desvio têm o próprio fator.
	var k := float(WeaponDefinition.DEFLECTION_BY_TYPE.get(proj.damage_type, 1.0))
	if wdef != null and wdef.deflection_factor >= 0.0:
		k = wdef.deflection_factor
	elif wdef != null and wdef.weapon_class == &"gravitic":
		k *= 3.0
	var mass_k := REFERENCE_MASS_UM / maxf(planet.mass_um, 1.0)
	return proj_velocity.normalized() * (float(proj.damage) * DEFLECT_PER_DAMAGE * k * mass_k)
