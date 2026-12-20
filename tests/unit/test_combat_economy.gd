extends TestCase


func test_damage_shield_then_core() -> void:
	var c := PlanetCombatState.new()
	c.core = 100
	c.core_max = 100
	c.shield = 10
	c.shield_max = 40
	var r := CombatRules.apply_damage(c, 25, 3)
	check_eq(r["shield"], 10, "escudo absorve primeiro")
	check_eq(r["core"], 15, "excedente no núcleo")
	check_eq(c.core, 85, "núcleo")
	check_eq(c.last_damaged_round, 3, "marca rodada de dano")


func test_shield_recharge_rules() -> void:
	var c := PlanetCombatState.new()
	c.shield = 0
	c.shield_max = 40
	c.last_damaged_round = 5
	check(not CombatRules.shield_recharge_eligible(c, 5), "não recarrega na rodada do dano")
	check(CombatRules.shield_recharge_eligible(c, 6), "recarrega após rodada completa sem dano")


func test_shield_recharge_consumes_energy_and_no_core_regen() -> void:
	var session := new_session()
	var s := session.state
	var p := s.planets[0]
	p.combat.shield = 0
	p.combat.core = 50
	p.combat.last_damaged_round = 0
	var e0 := p.wallet.get_balance(EconomyRules.ENERGY)
	session.submit(cmd(session, GameCommand.PASS))
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(p.combat.shield, session.scenario.shield_recharge_per_round, "escudo recarregou")
	check_eq(p.wallet.get_balance(EconomyRules.ENERGY),
		e0 + session.scenario.base_energy_per_round + session.scenario.base_metal_per_round - session.scenario.shield_recharge_energy_cost, "energia consumida")
	check_eq(p.combat.core, 50, "núcleo sem regeneração passiva")


func test_repair_cost_limit_and_cooldown() -> void:
	var session := new_session()
	var s := session.state
	var p := s.home_planet(s.active_participant().entity_id)
	p.combat.core = p.combat.core_max - 10
	var m0 := p.wallet.get_balance(EconomyRules.ENERGY)
	var res := session.submit(cmd(session, GameCommand.REPAIR, {"planet_id": String(p.entity_id)}))
	check(res.accepted, "reparo aceito")
	check_eq(p.combat.core, p.combat.core_max, "não ultrapassa máximo")
	check_eq(p.wallet.get_balance(EconomyRules.METAL), m0 - int(ResourceWalletState.fold(CombatRules.repair_costs(session.scenario))[EconomyRules.ENERGY]), "custo do reparo debitado")
	session.submit(cmd(session, GameCommand.PASS))
	p.combat.core = 50
	var r2 := session.submit(cmd(session, GameCommand.REPAIR, {"planet_id": String(p.entity_id)}))
	check_eq(r2.error_code, &"ERR_COOLDOWN", "intervalo de reutilização")


func test_repair_rejected_at_full_core() -> void:
	var session := new_session()
	var p := session.state.home_planet(session.state.active_participant().entity_id)
	var r := session.submit(cmd(session, GameCommand.REPAIR, {"planet_id": String(p.entity_id)}))
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "núcleo cheio")


func test_build_structure_and_production() -> void:
	var session := new_session()
	var s := session.state
	var p := s.home_planet(s.active_participant().entity_id)
	var m0 := p.wallet.get_balance(EconomyRules.ENERGY)
	var n0 := p.structures.size()
	var prod0 := EconomyRules.production_for(catalog, s, p, session.scenario)
	var cost := session.build_costs(p.entity_id, &"structure.basic_mine")
	var res := session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id),
		"structure_definition_id": "structure.basic_mine", "slot_id": p.free_slot_index()}))
	check(res.accepted, "construção aceita")
	check_eq(p.structures.size(), n0 + 1, "estrutura instalada")
	var prod := EconomyRules.production_for(catalog, s, p, session.scenario)
	check(int(prod[EconomyRules.METAL]) > int(prod0[EconomyRules.METAL]), "mina aumenta a produção")
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(p.wallet.get_balance(EconomyRules.ENERGY), m0 - int(ResourceWalletState.fold(cost)[EconomyRules.ENERGY]) + int(ResourceWalletState.fold(prod)[EconomyRules.ENERGY]), "mina produz")


func test_build_occupied_slot_rejected() -> void:
	var session := new_session()
	var s := session.state
	var p := s.home_planet(s.active_participant().entity_id)
	var slot := p.free_slot_index()
	session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id), "structure_definition_id": "structure.basic_mine", "slot_id": slot}))
	session.submit(cmd(session, GameCommand.PASS))
	var r := session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id), "structure_definition_id": "structure.basic_reactor", "slot_id": slot}))
	check_eq(r.error_code, &"ERR_LIMIT_REACHED", "slot ocupado")


func test_research_requires_lab_and_completes() -> void:
	var session := new_session()
	var s := session.state
	var p := s.home_planet(s.active_participant().entity_id)
	var tech := &"technology.ballistics.kinetic_artillery_1"
	var r := session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": String(p.entity_id), "technology_id": String(tech)}))
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "exige laboratório")
	session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id), "structure_definition_id": "structure.basic_laboratory", "slot_id": p.free_slot_index()}))
	session.submit(cmd(session, GameCommand.PASS))
	r = session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": String(p.entity_id), "technology_id": String(tech)}))
	check(r.accepted, "pesquisa iniciada")
	for i in 20:
		session.submit(cmd(session, GameCommand.PASS))
	check(p.research.has_completed(tech), "pesquisa concluída")
	var w := catalog.weapon(&"weapon.kinetic_cannon")
	check_eq(CombatRules.projectile_damage(w, p.research, catalog), w.base_damage + catalog.technology(tech).effect_value, "bônus de dano")


func test_insufficient_resource_rejected_without_debit() -> void:
	var session := new_session()
	var p := session.state.home_planet(session.state.active_participant().entity_id)
	p.wallet.balances[EconomyRules.ENERGY] = 0
	var r := session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.0, 0.5)))
	check_eq(r.error_code, &"ERR_INSUFFICIENT_RESOURCE", "sem energia")
	check_eq(p.wallet.get_balance(EconomyRules.ENERGY), 0, "nada debitado")


func test_core_destruction_victory() -> void:
	var session := new_session()
	var s := session.state
	var loser := s.participants[1]
	s.get_planet(loser.home_planet_id).combat.core = 0
	session._check_core_termination()
	check(s.is_finished(), "partida encerrada")
	check_eq(s.result.outcome, MatchResult.OUTCOME_VICTORY, "vitória")
	check_eq(s.result.winner_participant_id, s.participants[0].entity_id, "vencedor")


func test_simultaneous_destruction_is_draw() -> void:
	var session := new_session()
	var s := session.state
	for p in s.planets:
		p.combat.core = 0
	session._check_core_termination()
	check_eq(s.result.outcome, MatchResult.OUTCOME_DRAW, "empate")
	check_eq(s.result.reason, MatchResult.REASON_SIMULTANEOUS, "motivo")


func test_simultaneous_hits_in_same_step_are_batched() -> void:
	# Dois projéteis atingem os dois núcleos no mesmo passo: empate, independente da ordem.
	for reverse in [false, true]:
		var session := new_session()
		var s := session.state
		var made := []
		for planet in s.planets:
			planet.combat.core = 5
			planet.combat.shield = 0
			var pos := s.planet_position(planet.entity_id, s.simulation_tick)
			var pr := ProjectileState.new()
			pr.entity_id = s.allocate_entity_id()
			pr.owner_participant_id = s.participants[0].entity_id
			pr.origin_planet_id = planet.entity_id
			pr.weapon_definition_id = &"weapon.kinetic_cannon"
			pr.position_uw = pos + (pos.normalized() * (planet.radius_uw + 1.0))
			pr.velocity_uw_s = -pos.normalized() * 600.0 + s.planet_velocity(planet.entity_id, s.simulation_tick)
			pr.lifetime_ticks = 100
			pr.damage = 10
			made.append(pr)
		if reverse:
			made.reverse()
		for pr in made:
			s.projectiles.append(pr)
		session.submit(cmd(session, GameCommand.PASS))
		check(s.is_finished(), "encerrou")
		if s.is_finished():
			check_eq(s.result.outcome, MatchResult.OUTCOME_DRAW, "empate simultâneo (reverse=%s)" % reverse)


func test_round_limit_tiebreak() -> void:
	var session := new_session()
	var s := session.state
	s.round_number = session.scenario.max_rounds
	s.planets[0].combat.core = 80
	s.planets[1].combat.core = 60
	session.submit(cmd(session, GameCommand.PASS))
	session.submit(cmd(session, GameCommand.PASS))
	check(s.is_finished(), "encerrou no limite")
	check_eq(s.result.reason, MatchResult.REASON_ROUND_LIMIT_TIEBREAK, "desempate")
	check_eq(s.result.winner_participant_id, s.owner_participant_of_planet(s.planets[0].entity_id).entity_id, "mais núcleo vence")


func test_round_limit_equal_is_draw() -> void:
	var session := new_session()
	var s := session.state
	s.round_number = session.scenario.max_rounds
	session.submit(cmd(session, GameCommand.PASS))
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(s.result.outcome, MatchResult.OUTCOME_DRAW, "empate por igualdade")
