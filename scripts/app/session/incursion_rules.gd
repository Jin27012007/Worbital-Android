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
const STATUS_DESTROYED: String = "destroyed" # núcleo destruído pelas armas (estilhaça)
const STATUS_IMPACT: String = "impact"       # atingiu o alvo
const STATUS_CRASHED: String = "crashed"     # desviado contra outro planeta ou a estrela
const STATUS_TARGET_LOST: String = "target_lost" # o alvo caiu antes por outra mão: o intruso para
const STATUS_CAPTURED: String = "captured"   # freado até chegar devagar: vira lua do alvo
const STATUS_LOST: String = "lost"           # saiu da região (estilhaço ou errante repelido)

## Tipos de corpo errante.
const KIND_MAIN: String = "main"         # o intruso (participante IA) do modo Incursão
const KIND_ESCORT: String = "escort"     # errantes extras da Incursão tripla
const KIND_EVENT: String = "event"       # fenda cósmica aleatória numa partida comum
const KIND_FRAGMENT: String = "fragment" # estilhaço de um errante destruído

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

## Propulsores (1 UW/s cada; medido em tests/tools/incursion_sim.gd para manter ~5/8 repelidos pela IA): estrutura instalada nos errantes que, a cada `THRUST_EVERY_ROUNDS` rodadas,
## corrige a rota de volta para o alvo (até `thruster_dv_uw_s` de cada propulsor operante).
## Destruí-los (acertando o slot) é o contrajogo; na última rodada antes do choque não corrigem.
const THRUSTER_ID: StringName = &"structure.rogue_thruster"
const THRUST_EVERY_ROUNDS: int = 3
## Captura: chegando ao alvo devagar (velocidade relativa abaixo desta fração da inicial), o
## errante é capturado e vira lua do alvo, que ganha recursos e pontos.
const CAPTURE_SPEED_FRAC: float = 0.5
const SCORE_CAPTURED: int = 200
const CAPTURE_METAL: int = 160
const CAPTURE_CRYSTAL: int = 45
const CAPTURE_ORBIT_K: float = 1.25 # raio da órbita de captura em múltiplos do contato
const CAPTURE_ORBIT_ROUNDS: int = 3 # rodadas por volta da lua capturada
## Estilhaçamento: núcleo zerado pelas armas parte o errante em pedaços que seguem a rota,
## mais leves (fáceis de desviar) e com dano parcial no choque.
const FRAGMENT_COUNT: int = 3
const FRAGMENT_MASS_K: float = 0.15
const FRAGMENT_RADIUS_K: float = 0.45
const FRAGMENT_IMPACT_FRAC: float = 0.22
const FRAGMENT_SPREAD_UW_S: float = 9.0
## Errantes menores: escoltas da Incursão tripla e fenda aleatória (fração do dano de um choque
## pleno: perde essa fração do núcleo máximo de quem for atingido).
const ESCORT_IMPACT_FRAC: float = 0.6
const EVENT_IMPACT_FRAC: float = 0.5
const EVENT_ETA_ROUNDS: int = 8
const MINOR_MASS_K: float = 0.55
const MINOR_RADIUS_K: float = 0.75
const MINOR_CORE_K: float = 0.6


# ---------------------------------------------------------------- Consultas

static func entries(state: MatchState) -> Array:
	return state.incursions


## Em voo (ativo ou já repelido): ainda pode colidir.
static func is_tracking(e: Dictionary) -> bool:
	var st := String(e.get("status", ""))
	return st == STATUS_ACTIVE or st == STATUS_REPELLED


static func entry_active(e: Dictionary) -> bool:
	return String(e.get("status", "")) == STATUS_ACTIVE


## O intruso principal (modo Incursão) segue ativo.
static func is_active(state: MatchState) -> bool:
	return entry_active(state.incursion)


static func any_active(state: MatchState) -> bool:
	for e in state.incursions:
		if entry_active(e):
			return true
	return false


static func entry_for_planet(state: MatchState, planet_id: StringName) -> Dictionary:
	for e in state.incursions:
		if StringName(e.get("planet", "")) == planet_id:
			return e
	return {}


## Errantes ativos rumo a um planeta.
static func threats_to(state: MatchState, planet_id: StringName) -> Array:
	var out := []
	for e in state.incursions:
		if entry_active(e) and StringName(e["target"]) == planet_id:
			out.append(e)
	return out


static func invader_planet_id(state: MatchState) -> StringName:
	return StringName(state.incursion.get("planet", ""))


static func target_planet_id(state: MatchState) -> StringName:
	return StringName(state.incursion.get("target", ""))


## Qualquer corpo errante (intruso, escolta, fenda ou estilhaço).
static func is_invader_planet(state: MatchState, planet_id: StringName) -> bool:
	return not entry_for_planet(state, planet_id).is_empty()


static func is_rogue_planet(state: MatchState, planet_id: StringName) -> bool:
	return is_invader_planet(state, planet_id)


## Errantes que seguram o fim da partida (Incursão: o alvo só vence quando todos se resolverem).
static func blocking_active(state: MatchState) -> bool:
	for e in state.incursions:
		if entry_active(e) and bool(e.get("blocking", false)):
			var t := state.get_planet(StringName(e["target"]))
			if t != null and t.combat.core > 0:
				return true
	return false


## Planetas criados durante a partida (fora da arena gerada).
static func spawned_count(state: MatchState) -> int:
	var n := 0
	for e in state.incursions:
		if bool(e.get("spawned", false)):
			n += 1
	return n


static func contact_distance(a: float, b: float) -> float:
	return (a + b) * CONTACT_SCALE


static func ticks_per_round(state: MatchState) -> int:
	return maxi(1, state.participants.size()) * state.turn_physics_ticks


static func _new_entry(kind: String, planet_id: StringName, invader: StringName, target: StringName, rift: Vector2,
		eta_tick: int, impact_frac: float, blocking: bool, spawned: bool) -> Dictionary:
	return {
		"id": String(planet_id), "kind": kind, "planet": String(planet_id), "invader": String(invader),
		"target": String(target), "status": STATUS_ACTIVE, "rift": [roundf(rift.x), roundf(rift.y)], "eta_tick": eta_tick,
		"deflection_uw_s": 0.0, "end_round": -1, "end_tick": -1, "other": "", "impact_frac": impact_frac,
		"spawned": spawned, "blocking": blocking, "thrust_next_round": -1,
	}


# ---------------------------------------------------------------- Criação

## Converte o último participante em intruso: planeta errante saindo da fenda, mirado para chegar
## à posição do alvo depois de `eta_rounds` rodadas. `escorts` > 0 (Incursão tripla): errantes
## neutros extras, de fendas em outros ângulos, chegando antes e depois do intruso.
static func setup(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition, eta_rounds: int, escorts: int = 0) -> void:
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
	var t_hit := eta_rounds * ticks_per_round(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("incursion:%d" % s.root_seed)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var aim := _aim(s, planet, target_planet, scenario, 0, t_hit, side, [0.62, 0.52, 0.72, 0.44, 0.8])
	orbit.orbit_model = OrbitState.MODEL_INCURSION
	orbit.parent_body_id = s.star.entity_id
	orbit.track_p0 = aim[0]
	orbit.track_v = aim[1]
	orbit.track_t0 = 0
	orbit.impulses = []
	var e := _new_entry(KIND_MAIN, planet.entity_id, invader.entity_id, target_planet.entity_id,
		aim[0] + s.star.position_uw, t_hit, 1.0, true, false)
	s.incursion = e
	_set_rel_speed0(s, e)
	_install_thrusters(s, catalog, scenario, planet, e, 2)
	# Escoltas: uma do outro lado da fenda chega antes, outra depois do intruso.
	var etas := [maxi(4, eta_rounds - 3), eta_rounds + 3]
	for i in escorts:
		var eta_i: int = etas[i % etas.size()] + 3 * (i / etas.size())
		spawn_rogue(s, catalog, scenario, {"kind": KIND_ESCORT, "target": target_planet.entity_id,
			"eta_rounds": eta_i, "side": -side if i % 2 == 0 else side,
			"offsets": [0.9, 0.34, 1.05, 0.28] if i % 2 == 0 else [1.15, 0.95, 0.3, 1.3],
			"impact_frac": ESCORT_IMPACT_FRAC, "blocking": true, "thrusters": 1, "seed_key": "escort:%d" % i})


## Cria um planeta errante neutro numa fenda, rumo a `opt.target`. Opções: kind, target,
## eta_rounds, side, offsets, impact_frac, blocking, thrusters, seed_key; ou p0/v/t0 (estilhaço),
## mass_um, radius_uw, core e definition_id. Devolve a entrada criada.
static func spawn_rogue(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition, opt: Dictionary) -> Dictionary:
	var rogue := catalog.planet(StringName(opt.get("definition_id", String(ROGUE_PLANET_ID))))
	var target := s.get_planet(StringName(opt.get("target", "")))
	var planet := PlanetState.new()
	planet.entity_id = s.allocate_entity_id()
	planet.definition_id = rogue.definition_id
	planet.system_id = s.system.entity_id
	planet.mass_um = float(opt.get("mass_um", rogue.base_mass_um * MINOR_MASS_K))
	planet.radius_uw = float(opt.get("radius_uw", rogue.base_radius_uw * MINOR_RADIUS_K))
	planet.build_slots = rogue.build_slots
	var core := int(opt.get("core", int(round(float(scenario.core_max) * MINOR_CORE_K))))
	planet.combat.core = maxi(1, core)
	planet.combat.core_max = planet.combat.core
	planet.wallet.entity_id = s.allocate_entity_id()
	planet.wallet.holder_entity_id = planet.entity_id
	planet.wallet.capacity = EconomyRules.base_capacity(scenario)
	var orbit := OrbitState.new()
	orbit.entity_id = s.allocate_entity_id()
	orbit.parent_body_id = s.star.entity_id
	orbit.orbiter_body_id = planet.entity_id
	orbit.orbit_model = OrbitState.MODEL_INCURSION
	orbit.period_ticks = 1
	orbit.semi_major_axis_uw = scenario.region_radius_uw * RIFT_DISTANCE_FRAC  # só referência (rota é retilínea)
	planet.orbit_id = orbit.entity_id
	var now := s.simulation_tick
	var t_hit := now + int(opt.get("eta_rounds", EVENT_ETA_ROUNDS)) * ticks_per_round(s)
	if opt.has("p0"):
		orbit.track_p0 = opt["p0"]
		orbit.track_v = opt["v"]
		orbit.track_t0 = int(opt.get("t0", now))
		t_hit = int(opt.get("eta_tick", t_hit))
	else:
		var aim := _aim(s, planet, target, scenario, now, t_hit, float(opt.get("side", 1.0)),
			opt.get("offsets", [0.62, 0.52, 0.72, 0.44, 0.8]))
		orbit.track_p0 = aim[0]
		orbit.track_v = aim[1]
		orbit.track_t0 = now
	s.planets.append(planet)
	s.orbits.append(orbit)
	s.system.body_ids.append(planet.entity_id)
	var rift: Vector2 = orbit.track_p0 + s.star.position_uw
	var e := _new_entry(String(opt.get("kind", KIND_EVENT)), planet.entity_id, &"",
		target.entity_id if target != null else &"", rift, t_hit,
		float(opt.get("impact_frac", EVENT_IMPACT_FRAC)), bool(opt.get("blocking", false)), true)
	s.incursions.append(e)
	_set_rel_speed0(s, e)
	_install_thrusters(s, catalog, scenario, planet, e, int(opt.get("thrusters", 0)))
	# Errante neutro: sem escudo (só armadura de rocha e o núcleo).
	planet.combat.shield = 0
	planet.combat.shield_max = 0
	return e


## Escolhe o ponto da fenda (na borda) e a velocidade para chegar ao alvo em `t_hit`, preferindo
## rotas que não passem perto da estrela nem de outros planetas. Devolve [p0 relativo à estrela, v].
static func _aim(s: MatchState, planet: PlanetState, target: PlanetState, scenario: ScenarioDefinition,
		t_now: int, t_hit: int, side: float, offsets: Array) -> Array:
	var star_pos := s.star.position_uw
	var p_hit := s.body_position(target.entity_id, t_hit) - star_pos
	var rift_r := scenario.region_radius_uw * RIFT_DISTANCE_FRAC
	var best := [Vector2.ZERO, Vector2.ZERO]
	var best_score := -INF
	for k in offsets.size() * 2:
		var ang := p_hit.angle() + PI * float(offsets[k >> 1]) * (side if k % 2 == 0 else -side)
		var p0 := Vector2.from_angle(ang) * rift_r
		var v := (p_hit - p0) / (float(t_hit - t_now) * SimConstants.DT)
		var clearance := _nominal_clearance(s, planet, target, p0, v, t_now, t_hit)
		if clearance > best_score:
			best_score = clearance
			best = [p0, v]
		if clearance >= 0.0:
			break
	return best


## Velocidade relativa nominal na chegada (referência da captura).
static func _set_rel_speed0(s: MatchState, e: Dictionary) -> void:
	var t := int(e["eta_tick"])
	var pid := StringName(e["planet"])
	var tid := StringName(e["target"])
	if s.get_planet(tid) == null:
		return
	e["rel_speed0"] = snappedf((s.body_velocity(pid, t) - s.body_velocity(tid, t)).length(), 0.001)


static func _install_thrusters(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition, planet: PlanetState, e: Dictionary, n: int) -> void:
	var sdef := catalog.structure(THRUSTER_ID)
	if sdef == null or n <= 0:
		return
	# Lados opostos do planeta: acertar um não derruba o outro.
	var want := [1, 5, 3, 7]
	var placed := 0
	for slot in want:
		if placed >= n or slot >= planet.build_slots:
			break
		if planet.structure_at_slot(slot) != null:
			continue
		ScenarioBuilder.install_structure(s, catalog, scenario, planet, sdef, slot)
		placed += 1
	while placed < n and planet.free_slot_index() >= 0:
		ScenarioBuilder.install_structure(s, catalog, scenario, planet, sdef, planet.free_slot_index())
		placed += 1
	e["thrust_next_round"] = s.round_number + THRUST_EVERY_ROUNDS


## Menor folga da rota nominal (antes da chegada) para a estrela e os outros planetas.
static func _nominal_clearance(s: MatchState, planet: PlanetState, target: PlanetState, p0: Vector2, v: Vector2, t_now: int, t_hit: int) -> float:
	var best := INF
	var star_pos := s.star.position_uw
	var t := t_now
	while t < t_hit - 30:
		var pos := star_pos + p0 + v * (float(t - t_now) * SimConstants.DT)
		best = minf(best, pos.distance_to(star_pos) - (s.star.radius_uw + STAR_CLEARANCE_UW))
		for other in s.planets:
			if other == planet or other == target or other.combat.core <= 0:
				continue
			var d := pos.distance_to(s.body_position(other.entity_id, t))
			best = minf(best, d - contact_distance(planet.radius_uw, other.radius_uw) - PATH_CLEARANCE_UW)
		t += 20
	return best


## Previsão da aproximação ao alvo com a rota atual: menor distância, quando, e se há colisão.
static func forecast(state: MatchState, entry: Dictionary = {}) -> Dictionary:
	var e := entry if not entry.is_empty() else state.incursion
	if not entry_active(e):
		return {}
	var pid := StringName(e["planet"])
	var tid := StringName(e["target"])
	var a := state.get_planet(pid)
	var b := state.get_planet(tid)
	if a == null or b == null:
		return {}
	var contact := contact_distance(a.radius_uw, b.radius_uw)
	var now := state.simulation_tick
	var min_d := INF
	var min_t := now
	var contact_t := -1
	# Horizonte: até bem depois da chegada nominal (a distância pode subir antes de descer, porque o
	# alvo anda na órbita), para "afastando" só valer quando não há aproximação nenhuma pela frente.
	var horizon := maxi(FORECAST_MIN_HORIZON_TICKS, int(e["eta_tick"]) + FORECAST_PAST_ETA_TICKS - now)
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
		"rounds_left": int(ceil(float(when - now) / float(tpr))), "receding": min_t == now,
		"rel_speed_uw_s": (state.body_velocity(pid, now) - state.body_velocity(tid, now)).length()}


## Velocidade relativa ao alvo abaixo da qual o errante é capturado ao chegar.
static func capture_speed(e: Dictionary) -> float:
	return float(e.get("rel_speed0", 0.0)) * CAPTURE_SPEED_FRAC


## Eficiência de cada direção de empurrão agora: quanto 1 UW/s lateral (perpendicular à
## aproximação) ou de frenagem (contra ela) aumenta a menor distância ao alvo. Testa no próprio
## estado e desfaz o impulso. {lateral, brake, ratio, lateral_dir, brake_dir}.
static func push_efficiency(state: MatchState, entry: Dictionary = {}) -> Dictionary:
	var e := entry if not entry.is_empty() else state.incursion
	var base := forecast(state, e)
	if base.is_empty():
		return {}
	var pid := StringName(e["planet"])
	var tid := StringName(e["target"])
	var now := state.simulation_tick
	var rel := state.body_velocity(pid, now) - state.body_velocity(tid, now)
	if rel.length_squared() < 0.0001:
		return {}
	var brake_dir := -rel.normalized()
	var lat := Vector2(-brake_dir.y, brake_dir.x)
	var o := state.orbit_of_body(pid)
	var out := {}
	var best_lat := -INF
	for d in [lat, -lat, brake_dir]:
		o.add_impulse(now, d)
		var f := forecast(state, e)
		o.impulses.pop_back()
		var gain := float(f["min_distance_uw"]) - float(base["min_distance_uw"]) if not f.is_empty() else 0.0
		if d == brake_dir:
			out["brake"] = gain
		elif gain > best_lat:
			best_lat = gain
			out["lateral"] = gain
			out["lateral_dir"] = d
	out["brake_dir"] = brake_dir
	out["ratio"] = float(out["lateral"]) / maxf(absf(float(out["brake"])), 0.01)
	return out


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
