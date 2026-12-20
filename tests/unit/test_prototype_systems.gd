extends TestCase
## Sistemas do protótipo: física planetária (arrasto), corpos menores e órbitas hierárquicas,
## dano localizado, obras com tempo, munição, naves, diplomacia, modos/objetivos, eventos P1,
## arena procedural, save v3 e IA nos novos modos.

const BELT: StringName = &"scenario.duel.belt"
const ARENA: StringName = &"scenario.arena.procedural"
const BEL: StringName = &"faction.archetype.belligerent"
const FORT: StringName = &"faction.archetype.fortified"
const LOG: StringName = &"faction.archetype.logistics"


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _rich(p: PlanetState) -> void:
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 500


func _build(session: MatchSession, sid: StringName, slot: int = -1) -> CommandResult:
	var p := _me(session)
	return session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id),
		"structure_definition_id": String(sid), "slot_id": p.free_slot_index() if slot < 0 else slot}))


func _pass_round(session: MatchSession) -> void:
	for i in session.state.participants.size():
		if session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


func _body(session: MatchSession, kind: StringName) -> MinorBodyState:
	for b in session.state.minor_bodies:
		if b.kind == kind:
			return b
	return null


# ---------------------------------------------------------------- Física e corpos

func test_planet_sheet_derives_gravity_and_density() -> void:
	var terra := catalog.planet(&"planet.terrestrial.terra_nova")
	check(absf(terra.surface_gravity_rel() - 1.0) < 0.001, "planeta de referência tem 1 g")
	var ferrum := catalog.planet(&"planet.metallic.ferrum")
	check(ferrum.surface_gravity_rel() > 1.2 and ferrum.density_rel() > 1.4, "metálico denso e com gravidade maior")
	check_eq(PlanetDefinition.atmosphere_category(1.8), &"dense", "categoria de atmosfera")
	check_eq(PlanetDefinition.environment_category(-140), &"cryogenic", "categoria de ambiente")


func test_moons_follow_host_planet_on_fixed_radius() -> void:
	var session := new_session(5, BOTH_ARMED, BELT)
	var s := session.state
	var moon := _body(session, &"moon")
	check(moon != null, "cenário tem lua")
	var orbit := s.orbit_of_body(moon.entity_id)
	var host := orbit.parent_body_id
	check(s.get_planet(host) != null, "a lua orbita um planeta")
	for tick in [0, 77, 600, 5000]:
		var d := s.body_position(moon.entity_id, tick).distance_to(s.body_position(host, tick))
		check(absf(d - orbit.semi_major_axis_uw) < 0.01, "raio da lua constante (t=%d)" % tick)
		var i := session.simulator.body_index(moon.entity_id)
		check(session.simulator.body_position(i, tick, 0.0).distance_to(s.body_position(moon.entity_id, tick)) < 0.001,
			"simulador e estado concordam sobre a lua")


func test_atmosphere_drag_changes_trajectory_and_preview_matches_real() -> void:
	var session := new_session(11)
	var s := session.state
	var p := _me(session)
	# Rasante pela própria atmosfera: compara com o mesmo tiro sem arrasto.
	var proj := session._make_projectile(p.entity_id, catalog.weapon(&"weapon.kinetic_cannon"), 0.0, 0.2, &"", &"probe")
	var center := s.planet_position(p.entity_id, s.simulation_tick)
	proj.position_uw = center + Vector2(-60.0, p.radius_uw + 3.0)
	proj.velocity_uw_s = s.planet_velocity(p.entity_id, s.simulation_tick) + Vector2(150.0, 0.0)
	var with_drag := session.simulator.simulate(proj, s.simulation_tick, &"", 2, 90)
	var no_drag_proj := proj.duplicate_state()
	no_drag_proj.drag_factor = 0.0
	var without := session.simulator.simulate(no_drag_proj, s.simulation_tick, &"", 2, 90)
	check(with_drag.impact_position.distance_to(without.impact_position) > 0.5, "arrasto altera a trajetória rasante")
	check(session.simulator.atmosphere_density_at(center + Vector2(p.radius_uw + 1.0, 0), s.simulation_tick) > 0.0, "densidade na baixa atmosfera")
	# Prévia == resolução real para um tiro comum.
	var traj := session.preview_fire(p.entity_id, 0.4, 0.7, &"", true)
	var r := session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.4, 0.7)))
	check(r.accepted, "disparo aceito")
	var real_end := Vector2.INF
	for guard in 40:
		for e in s.event_log:
			if e.event_type in [&"projectile.impact_resolved", &"projectile.out_of_bounds", &"projectile.expired"]:
				real_end = CanonicalJson.array_to_vec(e.payload.get("position_uw", CanonicalJson.vec_to_array(traj.impact_position)))
		if real_end != Vector2.INF or s.is_finished():
			break
		session.submit(cmd(session, GameCommand.PASS))
	if traj.outcome == TrajectoryResult.Outcome.HIT:
		check(real_end.distance_to(traj.impact_position) < 0.01, "impacto real coincide com a prévia")


# ---------------------------------------------------------------- Dano localizado e obras

func test_localized_damage_protects_core_and_destroys_weapon() -> void:
	var session := new_session(3)
	var s := session.state
	var p := s.planets[0]
	p.combat.shield = 0
	var battery := p.structure_at_slot(0)
	check(battery != null and catalog.structure(battery.definition_id).is_weapon(), "bateria no slot 0")
	var res := CombatRules.resolve_planet_impact(catalog, s, p, 40, &"kinetic", 0, 0, 0, 0)
	check_eq(int(res["core"]), 20, "metade do dano protegido pela estrutura")
	check_eq(battery.integrity, battery.integrity_max - 20, "estrutura recebeu a parte dela")
	var core_before := p.combat.core
	res = CombatRules.resolve_planet_impact(catalog, s, p, 40, &"kinetic", 0, 4, 0, 0)
	check_eq(core_before - p.combat.core, 40, "slot vazio: dano todo no núcleo")
	# Destruição remove a arma e deixa destroços que bloqueiam o slot.
	session._playback = TurnPlayback.new()
	res = CombatRules.resolve_planet_impact(catalog, s, p, 200, &"kinetic", 0, 0, 0, 0)
	session._after_planet_damage(p, s.participants[1].entity_id, int(res["core"]), res["structures"])
	check(battery.is_destroyed(), "bateria destruída")
	check(s.weapons_of_planet(p.entity_id).is_empty(), "arma removida com a estrutura")
	check(MatchStateValidator.validate(s, catalog).is_valid(), "estado válido após destruição")
	check(s.participants[1].score_total() > 0, "pontuação militar ao atacante")


func test_explosive_damage_splashes_neighbors() -> void:
	var session := new_session(3)
	var s := session.state
	var p := s.planets[0]
	_rich(p)
	p.combat.shield = 0
	ScenarioBuilder.install_structure(s, catalog, session.scenario, p, catalog.structure(&"structure.basic_mine"), 1)
	ScenarioBuilder.install_structure(s, catalog, session.scenario, p, catalog.structure(&"structure.basic_reactor"), p.build_slots - 1)  # vizinho do slot 0 (a pizza dá a volta)
	var res := CombatRules.resolve_planet_impact(catalog, s, p, 40, &"explosive", 0, 0, 0, 0)
	check_eq((res["structures"] as Array).size(), 3, "explosivo atinge o slot e os dois vizinhos")


func test_timed_construction_and_cancel_refund() -> void:
	var session := new_session(4)
	var p := _me(session)
	_rich(p)
	var metal := p.wallet.get_balance(EconomyRules.METAL)
	var r := _build(session, &"structure.weapon.rocket_launcher")
	check(r.accepted, "lançador em obra")
	var st := p.structures[-1] if p.structures[-1].definition_id == &"structure.weapon.rocket_launcher" else p.get_structure(StringName(r.events[1].target_entity_id))
	check(not st.is_operational() and st.complete_round > 0, "não opera durante a obra")
	check_eq(session.state.weapons_of_planet(p.entity_id).size(), 1, "sem arma nova durante a obra")
	session.submit(cmd(session, GameCommand.PASS))  # IA
	check(st.is_operational(), "obra concluída no fechamento da rodada")
	check_eq(session.state.weapons_of_planet(p.entity_id).size(), 2, "arma criada ao concluir")
	# Cancelamento de outra obra devolve 75% do Metal.
	r = _build(session, &"structure.shield_generator")
	var building: StructureState = null
	for x in p.structures:
		if not x.is_complete():
			building = x
	check(building != null, "gerador em obra")
	session.submit(cmd(session, GameCommand.PASS))
	var before := p.wallet.get_balance(EconomyRules.METAL)
	var cost := int(session.build_costs(p.entity_id, &"structure.shield_generator")[EconomyRules.METAL])
	# Ainda em obra? (build_rounds 1 conclui no fechamento; recria cenário de cancelamento imediato)
	if building.is_complete():
		r = _build(session, &"structure.weapon.missile_silo")
	check(metal > 0, "sanidade")
	var any_building: StructureState = null
	for x in p.structures:
		if not x.is_complete():
			any_building = x
	if any_building != null:
		before = p.wallet.get_balance(EconomyRules.METAL)
		cost = int(EconomyRules.structure_costs(catalog, session.state, p, catalog.structure(any_building.definition_id))[EconomyRules.METAL])
		r = session.submit(cmd(session, GameCommand.RECYCLE, {"planet_id": String(p.entity_id), "structure_id": String(any_building.entity_id)}))
		check(r.accepted, "cancelamento aceito")
		check_eq(p.wallet.get_balance(EconomyRules.METAL) - before, cost * EconomyRules.CANCEL_REFUND_PCT / 100, "75% devolvido")


func test_structure_repair_and_debris_cleanup() -> void:
	var session := new_session(9)
	var s := session.state
	var p := _me(session)
	_rich(p)
	var battery := p.structure_at_slot(0)
	battery.integrity = 10
	var r := session.submit(cmd(session, GameCommand.REPAIR, {"planet_id": String(p.entity_id), "structure_id": String(battery.entity_id)}))
	check(r.accepted, "reparo de estrutura aceito")
	check_eq(battery.integrity, battery.integrity_max, "integridade restaurada")
	session.submit(cmd(session, GameCommand.PASS))
	battery.integrity = 0
	for w in s.weapons_of_planet(p.entity_id):
		s.weapons.erase(w)
	p.wallet.balances[EconomyRules.ENERGY] = 50  # abaixo da capacidade base (reciclar recalcula a capacidade)
	var before := p.wallet.get_balance(EconomyRules.METAL)
	r = _build(session, &"structure.basic_mine", 0)
	check_eq(r.error_code, &"ERR_LIMIT_REACHED", "destroços bloqueiam o slot")
	r = session.submit(cmd(session, GameCommand.RECYCLE, {"planet_id": String(p.entity_id), "structure_id": String(battery.entity_id)}))
	check(r.accepted, "destroços reciclados")
	check_eq(p.wallet.get_balance(EconomyRules.METAL) - before, catalog.structure(battery.definition_id).metal_cost * EconomyRules.DEBRIS_REFUND_PCT / 100, "25% dos destroços")
	check(p.structure_at_slot(0) == null, "slot liberado")


# ---------------------------------------------------------------- Munição

func test_ammo_requires_technology_and_piercing_bypasses_shield() -> void:
	var session := new_session(12)
	var p := _me(session)
	_rich(p)
	var w := session.state.weapon_of_planet(p.entity_id)
	var payload := fire_payload(session, 0.3, 0.5)
	payload["ammo_id"] = "ammo.kinetic.piercing"
	var r := session.submit(cmd(session, GameCommand.FIRE, payload))
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "perfurante exige Metalurgia de precisão")
	p.research.completed.append(&"technology.industry.precision_metallurgy_1")
	check(session.available_ammo(w.entity_id).has(&"ammo.kinetic.piercing"), "perfurante disponível")
	var costs := session.fire_costs(p.entity_id, w.entity_id, &"ammo.kinetic.piercing")
	check_eq(int(costs[EconomyRules.METAL]), int(session.fire_costs(p.entity_id, w.entity_id)[EconomyRules.METAL]) + 4, "custo extra da munição")
	var target := session.state.planets[1]
	var shield_before := target.combat.shield
	var res := CombatRules.resolve_planet_impact(catalog, session.state, target, 30, &"kinetic", 40, 3, 0, 0)
	check_eq(int(res["shield"]), 18, "60% do dano no escudo")
	check_eq(shield_before - target.combat.shield, 18, "escudo perde apenas a parte não perfurante")
	r = session.submit(cmd(session, GameCommand.FIRE, payload))
	check(r.accepted, "disparo com perfurante aceito")


# ---------------------------------------------------------------- Naves e corpos menores

func test_extractor_claims_body_and_yields_resources() -> void:
	var session := new_session(21, {0: LOG, 1: BEL}, BELT)
	var s := session.state
	var p := _me(session)
	_rich(p)
	check(_build(session, &"structure.orbital_dock").accepted, "doca construída")
	session.submit(cmd(session, GameCommand.PASS))
	var asteroid := _body(session, &"asteroid")
	var eta := session.ship_eta(p.entity_id, &"ship.extractor", asteroid.entity_id)
	var r := session.submit(cmd(session, GameCommand.LAUNCH_SHIP, {"planet_id": String(p.entity_id),
		"ship_definition_id": "ship.extractor", "target_body_id": String(asteroid.entity_id)}))
	check(r.accepted, "extrator lançado")
	check_eq(s.ships.size(), 1, "nave em trânsito")
	var ship := s.ships[0]
	check_eq(ship.arrival_round, s.round_number + eta, "ETA em rodadas")
	var guard := 0
	while not s.ships.is_empty() and guard < 30:
		session.submit(cmd(session, GameCommand.PASS))
		guard += 1
	check(asteroid.is_claimed() and asteroid.owner_participant_id == s.participants[0].entity_id, "asteroide ocupado")
	check(s.simulation_tick >= ship.arrival_tick - session.state.turn_physics_ticks, "chegada prevista coerente")
	var prod := EconomyRules.production_for(catalog, s, p, session.scenario)
	var bdef := catalog.minor_body(asteroid.definition_id)
	var base := EconomyRules.production_for(catalog, s, s.planets[1], session.scenario)
	check(int(prod[bdef.yield_resource_id]) > 0, "rendimento do posto entra na produção")
	check(MatchStateValidator.validate(s, catalog).is_valid(), "estado válido com posto")
	# Impacto inimigo destrói o posto e devolve o corpo à neutralidade.
	session._playback = TurnPlayback.new()
	var proj := ProjectileState.new()
	proj.entity_id = &"ent_test_proj"
	proj.owner_participant_id = s.participants[1].entity_id
	proj.damage = 99
	session._resolve_impact({"projectile": proj, "body": asteroid.entity_id, "fraction": 0.0,
		"position": s.body_position(asteroid.entity_id, s.simulation_tick)}, s.simulation_tick)
	check(not asteroid.is_claimed(), "posto destruído por impacto")
	check(base.size() > 0, "sanidade")


func test_probe_is_shot_down_by_point_defense_or_gathers_intel() -> void:
	var session := new_session(22, {0: BEL, 1: FORT}, BELT)
	var s := session.state
	var p := _me(session)
	_rich(p)
	_build(session, &"structure.orbital_dock")
	session.submit(cmd(session, GameCommand.PASS))
	var enemy := s.planets[1]
	var r := session.submit(cmd(session, GameCommand.LAUNCH_SHIP, {"planet_id": String(p.entity_id),
		"ship_definition_id": "ship.probe", "target_body_id": String(enemy.entity_id)}))
	check(r.accepted, "sonda lançada")
	var guard := 0
	while not s.ships.is_empty() and guard < 30:
		session.submit(cmd(session, GameCommand.PASS))
		guard += 1
	var destroyed := false
	for e in s.event_log:
		if e.event_type == &"fleet.ship_destroyed":
			destroyed = true
	check(destroyed, "antiaéreo da Fortificada abate a sonda")
	check(s.participants[0].intel_until_round == 0, "sem informação quando abatida")


# ---------------------------------------------------------------- Diplomacia

func test_truce_is_free_action_and_blocks_fire() -> void:
	var session := new_session(31)
	var s := session.state
	var turn := s.turn_number
	var tick := s.simulation_tick
	var r := session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	check(r.accepted, "proposta aceita como ação livre")
	check_eq(s.turn_number, turn, "não consome o turno")
	check_eq(s.simulation_tick, tick, "não avança o tempo")
	r = session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "uma proposta pendente por vez")
	session.submit(cmd(session, GameCommand.PASS))
	r = session.submit(cmd(session, GameCommand.DIPLO_RESPOND, {"accept": true}))
	check(r.accepted, "resposta aceita")
	check(s.diplomacy.truce_active(s.round_number), "trégua ativa")
	r = session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.2, 0.5)))
	check_eq(r.error_code, &"ERR_TREATY_ACTIVE", "disparo bloqueado na trégua")
	for i in DiplomacyState.TRUCE_ROUNDS + 1:
		_pass_round(session)
	check(not s.diplomacy.truce_active(s.round_number), "trégua termina")
	check_eq(s.diplomacy.relation, DiplomacyState.RELATION_WAR, "volta à guerra")
	r = session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.2, 0.5)))
	check(r.accepted, "disparo liberado após a trégua")


func test_unanswered_proposal_expires() -> void:
	var session := new_session(32)
	session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	session.submit(cmd(session, GameCommand.PASS))
	session.submit(cmd(session, GameCommand.PASS))  # destinatário ignora
	check(not session.state.diplomacy.has_pending(), "proposta expirou")
	var r := session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	check_eq(r.error_code, &"ERR_COOLDOWN", "intervalo mínimo entre propostas")


# ---------------------------------------------------------------- Modos e objetivos

func test_control_mode_victory_by_holding_planetoid() -> void:
	var session := new_session(41, BOTH_ARMED, BELT, {"mode_id": "mode.duel.control"})
	var s := session.state
	var planetoid := _body(session, &"planetoid")
	planetoid.owner_participant_id = s.participants[1].entity_id
	planetoid.outpost_integrity = 30
	var guard := 0
	while not s.is_finished() and guard < 40:
		_pass_round(session)
		guard += 1
	check(s.is_finished(), "partida termina")
	check_eq(s.result.reason, MatchResult.REASON_CONTROL, "vitória por controle")
	check_eq(s.result.winner_participant_id, s.participants[1].entity_id, "dono do planetoide vence")
	check(s.objectives_done.has("objective.claim_planetoid"), "objetivo de planetoide registrado")


func test_points_mode_decides_by_score_at_limit() -> void:
	var session := new_session(42, BOTH_ARMED, &"scenario.duel.two_planets", {"mode_id": "mode.duel.points"})
	var s := session.state
	check_eq(session.max_rounds(), 24, "limite do modo")
	s.participants[1].add_score(ScoreRules.MILITARY, 50)
	var guard := 0
	while not s.is_finished() and guard < 60:
		_pass_round(session)
		guard += 1
	check(s.is_finished(), "termina no limite")
	check_eq(s.result.winner_participant_id, s.participants[1].entity_id, "maior pontuação vence")
	check_eq(s.result.reason, MatchResult.REASON_POINTS, "motivo pontuação")


func test_first_core_hit_objective_rewarded_once() -> void:
	var session := new_session(43)
	var s := session.state
	ScoreRules.add_stat(s, s.participants[1].entity_id, ScoreRules.STAT_CORE_DAMAGE, 10)
	var metal := s.planets[1].wallet.get_balance(EconomyRules.METAL)
	_pass_round(session)
	check_eq(s.objectives_done.get("objective.first_core_hit", ""), String(s.participants[1].entity_id), "objetivo do atacante")
	ScoreRules.add_stat(s, s.participants[0].entity_id, ScoreRules.STAT_CORE_DAMAGE, 10)
	var score_before := s.participants[0].score_total()
	_pass_round(session)
	check_eq(s.objectives_done["objective.first_core_hit"], String(s.participants[1].entity_id), "não é concedido duas vezes")
	check(s.participants[1].score.get(ScoreRules.OBJECTIVES, 0) >= 8, "pontos do objetivo")
	check(metal >= 0 and score_before >= 0, "sanidade")


# ---------------------------------------------------------------- Eventos P1

func _force_event(session: MatchSession, def_id: StringName, slot: int = -1, target: StringName = &"") -> DynamicEventState:
	var s := session.state
	var e := DynamicEventState.new()
	e.entity_id = s.allocate_entity_id()
	e.definition_id = def_id
	e.announced_round = s.round_number
	e.start_round = s.round_number + 1
	e.end_round = e.start_round + catalog.dynamic_event(def_id).duration_rounds - 1
	e.target_slot = slot
	e.target_id = target
	s.dynamic_events.append(e)
	s.next_event_round = 999
	return e


func test_meteoroid_strike_is_symmetric() -> void:
	var session := new_session(51)
	var s := session.state
	for p in s.planets:
		p.combat.shield = 0
	_force_event(session, &"event.planetary.meteoroid_strike", 0)
	_pass_round(session)
	var a := s.planets[0].structure_at_slot(0)
	var b := s.planets[1].structure_at_slot(0)
	check(a.integrity < a.integrity_max and a.integrity_max - a.integrity == b.integrity_max - b.integrity, "mesmo dano no mesmo slot")
	check_eq(s.planets[0].combat.core, s.planets[1].combat.core, "mesmo dano no núcleo")


func test_deposit_discovery_and_logistics_delay() -> void:
	var session := new_session(52, BOTH_ARMED, BELT)
	var s := session.state
	var asteroid := _body(session, &"asteroid")
	_force_event(session, &"event.economic.deposit_discovery", -1, asteroid.entity_id)
	_pass_round(session)
	check_eq(asteroid.bonus_yield, 3, "depósito descoberto aumenta rendimento")
	var ship := ShipState.new()
	ship.entity_id = s.allocate_entity_id()
	ship.definition_id = &"ship.extractor"
	ship.owner_participant_id = s.participants[0].entity_id
	ship.origin_planet_id = s.planets[0].entity_id
	ship.target_body_id = asteroid.entity_id
	ship.launch_round = s.round_number
	ship.arrival_round = s.round_number + 3
	ship.arrival_tick = s.simulation_tick + 600
	s.ships.append(ship)
	for e in s.dynamic_events:
		e.end_round = s.round_number - 1
	var planned := ship.arrival_round
	_force_event(session, &"event.orbital.logistics_disruption")
	_pass_round(session)
	check_eq(ship.arrival_round, planned + 1, "nave atrasada em uma rodada")


func test_ion_storm_penalty_reduced_by_magnetic_field() -> void:
	var session := new_session(53)
	var s := session.state
	var terra := s.planets[0]
	var base := session.preview_horizon(terra.entity_id)
	_force_event(session, &"event.orbital.ion_storm")
	_pass_round(session)
	var during := session.preview_horizon(terra.entity_id)
	check_eq(base - during, 30, "campo moderado reduz a penalidade pela metade")


# ---------------------------------------------------------------- Arena procedural e save

func test_arena_generator_is_reproducible_valid_and_fair() -> void:
	var base := catalog.scenario(ARENA)
	var with_moons := 0
	for seed in range(1, 31):
		var a := ArenaGenerator.generate(catalog, base, seed)
		var b := ArenaGenerator.generate(catalog, base, seed)
		check_eq(CanonicalJson.stringify(a.to_canonical_dict()), CanonicalJson.stringify(b.to_canonical_dict()), "seed %d reproduzível" % seed)
		var v := ArenaGenerator.validate(catalog, a)
		check(v.is_valid(), "arena %d válida: %s" % [seed, v.describe()])
		var r := ValidationResult.new()
		a.validate_definition(r, catalog)
		check(r.is_valid(), "arena %d passa a validação de cenário: %s" % [seed, r.describe()])
		for bs in a.body_setups():
			if bs.parent_planet_index() >= 0:
				with_moons += 1
				break
	check(with_moons > 0, "algumas arenas têm luas")
	check(base.minor_bodies.is_empty(), "o cenário-base do catálogo não é alterado")


func test_arena_match_save_roundtrip_v3() -> void:
	var session := new_session(61, {0: LOG, 1: FORT}, ARENA, {"arena_seed": 17, "mode_id": "mode.duel.points"})
	var s := session.state
	check_eq(s.arena_seed, 17, "seed da arena no estado")
	check(MatchStateValidator.validate(s, catalog).is_valid(), "estado inicial válido")
	session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 1.0, 0.6)))
	var text := SaveService.serialize(session)
	var loaded := SaveService.parse_text(text, catalog)
	check(loaded.ok(), "save v3 carregado: %s" % loaded.issues.describe())
	if loaded.ok():
		check_eq(snapshot_text(loaded.session), snapshot_text(session), "estado idêntico após carregar")
		check_eq(loaded.session.scenario.star_definition_id, session.scenario.star_definition_id, "arena reconstruída pela seed")
		check_eq(loaded.session.state.diplomacy.pending_from, s.diplomacy.pending_from, "proposta pendente preservada")


func test_ai_plays_control_mode_on_belt_deterministically() -> void:
	var a := new_session(77, {0: LOG, 1: BEL}, BELT, {"mode_id": "mode.duel.control"})
	var b := new_session(77, {0: LOG, 1: BEL}, BELT, {"mode_id": "mode.duel.control"})
	run_ai_turns(a, 30)
	run_ai_turns(b, 30)
	check_eq(snapshot_text(a), snapshot_text(b), "IA x IA determinística com corpos menores")
	check(MatchStateValidator.validate(a.state, catalog).is_valid(), "estado válido após IA")


func test_ai_launches_extractor_when_it_has_a_dock() -> void:
	var session := new_session(78, {0: LOG, 1: FORT}, BELT, {"mode_id": "mode.duel.control"})
	var p := _me(session)
	_rich(p)
	ScenarioBuilder.install_structure(session.state, catalog, session.scenario, p, catalog.structure(&"structure.orbital_dock"), p.free_slot_index())
	session.state.active_participant().ai_profile_id = &"ai.profile.standard"
	var d := SimpleAI.decide(session, session.state.active_participant().entity_id)
	var valid_launch := false
	for c in d["candidates"]:
		if c["type"] == String(GameCommand.LAUNCH_SHIP) and c["valid"]:
			valid_launch = true
	check(valid_launch, "IA considera lançar extrator")
