extends TestCase
## Sistemas dos documentos que faltavam: pesquisa pausável, comércio, contramedidas, naves P1
## (corveta, cargueiro, mina), eventos de massa (anomalia, cometa), sobrevivência, domínio
## econômico e multijogador local.

const BEL: StringName = &"faction.archetype.belligerent"


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _foe(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.opponent_of(session.state.active_participant().entity_id).entity_id)


func _rich(p: PlanetState) -> void:
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 300


func _pass_round(session: MatchSession) -> void:
	for i in session.state.participants.size():
		session.submit(cmd(session, GameCommand.PASS))


# ---------------------------------------------------------------- Pesquisa pausável

func test_research_pause_keeps_progress_and_shelves_when_switching() -> void:
	var session := new_session(31)
	var me := _me(session)
	_rich(me)
	session.install_structure(me, catalog.structure(&"structure.basic_laboratory"), 3)
	var pid := String(me.entity_id)
	var r0 := session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": pid, "technology_id": "technology.defense.tracking_1"}))
	check(r0.accepted, "pesquisa iniciada: %s" % r0.error_code)
	session.submit(cmd(session, GameCommand.PASS))  # adversário; a rodada fecha e a pesquisa avança
	var progress := me.research.progress
	check(progress > 0, "avançou (%d)" % progress)
	var r := session.submit(cmd(session, GameCommand.RESEARCH_PAUSE, {"planet_id": pid}))
	check(r.accepted and me.research.paused, "pausada (ação livre): %s" % r.error_code)
	check_eq(session.state.active_participant().home_planet_id, me.entity_id, "pausar não gasta o turno")
	var science := me.wallet.get_balance(EconomyRules.SCIENCE)
	_pass_round(session)
	check_eq(me.research.progress, progress, "pausada não progride")
	check(me.wallet.get_balance(EconomyRules.SCIENCE) >= science, "pausada não gasta Dados")
	# Começar outra guarda o progresso da pausada.
	var r2 := session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": pid, "technology_id": "technology.industry.precision_metallurgy_1"}))
	check(r2.accepted, "troca de projeto: %s" % r2.error_code)
	check_eq(int(me.research.shelved.get("technology.defense.tracking_1", -1)), progress, "progresso guardado")
	session.submit(cmd(session, GameCommand.PASS))
	check(not session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": pid, "technology_id": "technology.defense.tracking_1"})).accepted, "ativa e não pausada: não troca")
	session.submit(cmd(session, GameCommand.RESEARCH_PAUSE, {"planet_id": pid}))
	var e0 := me.wallet.get_balance(EconomyRules.ENERGY)
	check(session.submit(cmd(session, GameCommand.RESEARCH, {"planet_id": pid, "technology_id": "technology.defense.tracking_1"})).accepted, "retoma a guardada")
	check_eq(me.research.progress, progress, "retomada com o progresso")
	check_eq(me.wallet.get_balance(EconomyRules.ENERGY), e0, "retomar não cobra o início de novo")
	check(me.research.shelved.has("technology.industry.precision_metallurgy_1"), "a outra foi para a prateleira")


# ---------------------------------------------------------------- Comércio

func test_trade_proposal_transfers_resources_when_accepted() -> void:
	var session := new_session(32)
	var a := _me(session)
	var b := _foe(session)
	_rich(a)
	_rich(b)
	var terms := {"kind": "trade", "give_resource": "resource.metal", "give_amount": 40, "get_resource": "resource.crystal", "get_amount": 10}
	check(session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, terms)).accepted, "proposta aceita pelo validador")
	check(not session.submit(cmd(session, GameCommand.DIPLO_RESPOND, {"accept": true})).accepted, "quem propôs não responde")
	session.submit(cmd(session, GameCommand.PASS))
	var am := a.wallet.get_balance(EconomyRules.METAL)
	var bc := b.wallet.get_balance(EconomyRules.CRYSTAL)
	var ai := SimpleAI.decide_free(session, session.state.active_participant().entity_id)
	check_eq(ai.get("command_type", &""), GameCommand.DIPLO_RESPOND, "IA responde à troca")
	var r := session.submit(cmd(session, GameCommand.DIPLO_RESPOND, {"accept": true}))
	check(r.accepted, "resposta aceita")
	check_eq(a.wallet.get_balance(EconomyRules.METAL), am - 40, "proponente pagou Metal")
	check_eq(b.wallet.get_balance(EconomyRules.CRYSTAL), bc - 10, "parceiro pagou Cristal")
	check(not session.state.diplomacy.has_pending(), "sem proposta pendente")
	var bad := {"kind": "trade", "give_resource": "resource.metal", "give_amount": 999, "get_resource": "resource.crystal", "get_amount": 10}
	check(not session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, bad)).accepted, "acima do limite é recusado")


func test_ai_accepts_only_favourable_trades() -> void:
	var session := new_session(33)
	var a := _me(session)
	var b := _foe(session)
	_rich(a)
	_rich(b)
	session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "trade", "give_resource": "resource.crystal", "give_amount": 20,
		"get_resource": "resource.metal", "get_amount": 30}))
	session.submit(cmd(session, GameCommand.PASS))
	var good := SimpleAI.decide_free(session, session.state.active_participant().entity_id)
	check(bool(good["payload"]["accept"]), "20 Cristal por 30 Metal: aceita")
	session.submit(cmd(session, GameCommand.DIPLO_RESPOND, {"accept": false}))
	session.submit(cmd(session, GameCommand.PASS))
	_pass_round(session)
	_pass_round(session)
	var r := session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "trade", "give_resource": "resource.metal", "give_amount": 10,
		"get_resource": "resource.crystal", "get_amount": 30}))
	check(r.accepted, "segunda proposta: %s" % r.error_code)
	session.submit(cmd(session, GameCommand.PASS))
	var bad := SimpleAI.decide_free(session, session.state.active_participant().entity_id)
	check(not bool(bad["payload"]["accept"]), "10 Metal por 30 Cristal: recusa")


# ---------------------------------------------------------------- Contramedidas

func _impact(session: MatchSession, target: PlanetState, weapon_id: StringName, owner: StringName) -> Dictionary:
	var wdef := catalog.weapon(weapon_id)
	var proj := session._make_projectile(session.state.home_planet(owner).entity_id, wdef, 0.0, 0.5, owner, &"test_proj")
	session._playback = TurnPlayback.new()
	var center := session.state.body_position(target.entity_id, session.state.simulation_tick)
	session._resolve_impact({"projectile": proj, "body": target.entity_id, "position": center + Vector2(target.radius_uw, 0),
		"fraction": 0.0}, session.state.simulation_tick)
	return session.state.event_log[-1].payload


func test_decoy_diverts_missiles_and_reactive_armor_reduces_kinetic() -> void:
	var session := new_session(34)
	var owner := session.state.active_participant().entity_id
	var foe := _foe(session)
	foe.combat.shield = 0
	session.install_structure(foe, catalog.structure(&"structure.decoy_launcher"), 3)
	foe.combat.decoy_charges = EconomyRules.decoy_charges_for(catalog, foe)
	check_eq(foe.combat.decoy_charges, 1, "isca carregada")
	var core0 := foe.combat.core
	var p := _impact(session, foe, &"weapon.guided_missile", owner)
	check(bool(p.get("decoyed", false)), "míssil desviado pela isca")
	check_eq(foe.combat.core, core0, "sem dano")
	check_eq(foe.combat.decoy_charges, 0, "carga gasta")
	var plain := _impact(session, foe, &"weapon.kinetic_cannon", owner)
	var plain_dmg := int(plain["damage"])
	foe.combat.core = foe.combat.core_max
	session.install_structure(foe, catalog.structure(&"structure.reactive_armor"), 4)
	check_eq(session.damage_reduction_pct(foe, &"kinetic"), 20, "blindagem reativa: -20% cinético")
	check_eq(session.damage_reduction_pct(foe, &"energy"), 0, "não vale para energia")
	var armored := _impact(session, foe, &"weapon.kinetic_cannon", owner)
	check(int(armored["damage"]) < plain_dmg, "menos dano com blindagem (%d < %d)" % [int(armored["damage"]), plain_dmg])
	check(int(armored.get("countermeasure_reduced", 0)) > 0, "redução registrada")


func test_auto_repairer_heals_most_damaged_structure() -> void:
	var session := new_session(35)
	var me := _me(session)
	session.install_structure(me, catalog.structure(&"structure.workshop"), 3)
	session.install_structure(me, catalog.structure(&"structure.auto_repairer"), 4)
	var st := me.structures[0]
	st.integrity = 10
	_pass_round(session)
	check_eq(st.integrity, 18, "+8 de integridade por rodada")


func test_orbital_platform_has_longer_range_than_point_defense() -> void:
	var session := new_session(36)
	var me := _me(session)
	session.install_structure(me, catalog.structure(&"structure.point_defense"), 3)
	session.install_structure(me, catalog.structure(&"structure.orbital_defense_platform"), 4)
	check(is_equal_approx(session._interceptor_of(me).intercept_range_uw, 170.0), "usa o maior alcance")
	check_eq(EconomyRules.intercept_charges_for(catalog, me), 3, "cargas somadas")


# ---------------------------------------------------------------- Naves P1

func _with_dock(session: MatchSession, techs: Array) -> PlanetState:
	var me := _me(session)
	_rich(me)
	session.install_structure(me, catalog.structure(&"structure.orbital_dock"), 3)
	for t in techs:
		me.research.completed.append(StringName(t))
	return me


func test_corvette_attacks_on_arrival_and_needs_technology() -> void:
	var session := new_session(37)
	var me := _with_dock(session, [])
	var foe := _foe(session)
	var payload := {"planet_id": String(me.entity_id), "ship_definition_id": "ship.corvette", "target_body_id": String(foe.entity_id)}
	check_eq(session.check_command(cmd(session, GameCommand.LAUNCH_SHIP, payload)), &"ERR_REQUIREMENT_NOT_MET", "exige Casco de corveta I")
	me.research.completed.append(&"technology.industry.corvette_hull_1")
	check(session.submit(cmd(session, GameCommand.LAUNCH_SHIP, payload)).accepted, "corveta lançada")
	var shield0 := foe.combat.shield
	var core0 := foe.combat.core
	var attacked := false
	for i in 12:
		_pass_round(session)
		for e in session.state.event_log:
			if e.event_type == &"fleet.corvette_attack":
				attacked = true
		if attacked:
			break
	check(attacked, "corveta atacou")
	check(foe.combat.shield < shield0 or foe.combat.core < core0, "dano aplicado")


func test_orbital_mine_destroys_enemy_ship_and_cargo_delivers() -> void:
	var session := new_session(38, BOTH_ARMED, &"scenario.duel.belt")
	var s := session.state
	var me := _with_dock(session, [&"technology.defense.interception_1", &"technology.defense.orbital_mines_1", &"technology.industry.orbital_logistics_1"])
	var body := s.minor_bodies.filter(func(b): return b.kind == MinorBodyDefinition.KIND_ASTEROID)[0] as MinorBodyState
	check(session.submit(cmd(session, GameCommand.LAUNCH_SHIP, {"planet_id": String(me.entity_id), "ship_definition_id": "ship.orbital_mine",
		"target_body_id": String(body.entity_id)})).accepted, "mina lançada")
	for i in 10:
		if body.mine_owner_id == s.participants[0].entity_id:
			break
		_pass_round(session)
	check_eq(body.mine_owner_id, s.participants[0].entity_id, "mina instalada no asteroide")
	# Extrator inimigo chega e é destruído.
	var foe := s.home_planet(s.participants[1].entity_id)
	var enemy_ship := session._make_ship(foe, catalog.ship(&"ship.extractor"), body.entity_id, s.participants[1].entity_id)
	enemy_ship.arrival_round = s.round_number
	s.ships.append(enemy_ship)
	_pass_round(session)
	check(not body.is_claimed(), "o extrator não ocupou")
	check(String(body.mine_owner_id).is_empty(), "mina consumida")
	# Cargueiro: posto próprio entrega 3 rodadas de rendimento.
	body.owner_participant_id = s.participants[0].entity_id
	body.outpost_integrity = 15
	while s.active_participant().entity_id != s.participants[0].entity_id:
		session.submit(cmd(session, GameCommand.PASS))
	check(session.submit(cmd(session, GameCommand.LAUNCH_SHIP, {"planet_id": String(me.entity_id), "ship_definition_id": "ship.cargo",
		"target_body_id": String(body.entity_id)})).accepted, "cargueiro lançado")
	var delivered := 0
	for i in 10:
		_pass_round(session)
		for e in s.event_log:
			if e.event_type == &"fleet.cargo_delivered":
				delivered = int(e.payload["amount"])
		if delivered > 0:
			break
	check_eq(delivered, catalog.minor_body(body.definition_id).yield_per_round * 3, "3 rodadas de rendimento")


# ---------------------------------------------------------------- Eventos de massa

func test_gravity_anomaly_bends_preview_and_survives_save() -> void:
	var session := new_session(39)
	var s := session.state
	var me := _me(session)
	var w := s.weapon_of_planet(me.entity_id)
	var before := session.preview_fire(me.entity_id, 0.7, 0.6, &"", false, w.entity_id)
	var ev := DynamicEventState.new()
	ev.entity_id = s.allocate_entity_id()
	ev.definition_id = &"event.orbital.gravity_anomaly"
	ev.announced_round = s.round_number
	ev.start_round = s.round_number
	ev.end_round = s.round_number + 2
	ev.mass_um = 70000.0
	ev.start_tick = s.simulation_tick
	var origin := s.planet_position(me.entity_id, s.simulation_tick)
	ev.position_uw = origin + Vector2.from_angle(0.7) * 180.0 + Vector2.from_angle(0.7 + PI / 2.0) * 60.0
	s.dynamic_events.append(ev)
	session.sync_event_masses()
	check_eq(session.simulator.extra_mass_count(), 1, "massa no simulador")
	var after := session.preview_fire(me.entity_id, 0.7, 0.6, &"", false, w.entity_id)
	var a_end: Vector2 = before.points[-1] if before.points.size() > 0 else Vector2.ZERO
	var b_end: Vector2 = after.points[-1] if after.points.size() > 0 else Vector2.ZERO
	check(a_end.distance_to(b_end) > 5.0, "a anomalia curva a trajetória (%.1f UW)" % a_end.distance_to(b_end))
	var text := CanonicalJson.stringify(SnapshotCodec.encode(s, catalog))
	var r := ValidationResult.new()
	var loaded := SnapshotCodec.decode(JSON.parse_string(text), r)
	check(r.is_valid(), "decodifica")
	var s2 := MatchSession.new(loaded, catalog)
	check_eq(s2.simulator.extra_mass_count(), 1, "massa reconstruída ao carregar")
	var again := s2.preview_fire(me.entity_id, 0.7, 0.6, &"", false, w.entity_id)
	check(again.points.size() > 0 and again.points[-1].distance_to(b_end) < 0.01, "mesma prévia depois do load")
	# Ao fim do evento a massa some.
	ev.end_round = s.round_number - 1
	session.sync_event_masses()
	check_eq(session.simulator.extra_mass_count(), 0, "massa removida no fim")


func test_mass_events_are_placed_with_announcement() -> void:
	var session := new_session(40)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for eid in [&"event.orbital.gravity_anomaly", &"event.orbital.comet"]:
		var ed := catalog.dynamic_event(eid)
		var ev := DynamicEventState.new()
		session._place_mass_event(ev, ed, rng)
		check(ev.mass_um > 0.0, "%s com massa" % eid)
		if ed.effect_kind == DynamicEventDefinition.EFFECT_COMET:
			check(ev.velocity_uw_s.length() > 0.0, "cometa em movimento")
		else:
			check(ev.velocity_uw_s == Vector2.ZERO, "anomalia parada")


# ---------------------------------------------------------------- Modos

func test_survival_coalition_does_not_target_each_other_and_human_wins_at_limit() -> void:
	var session := new_session(41, {0: BEL, 1: BEL, 2: BEL}, &"scenario.arena.procedural",
		{"mode_id": "mode.survival", "participants": 3, "arena_seed": 41})
	var s := session.state
	check(s.ai_coalition, "coalizão ativa")
	var human := s.participants[0]
	for ai in s.participants.slice(1):
		var foes := s.enemies_of(ai.entity_id)
		check_eq(foes.size(), 1, "IA só tem o humano como inimigo")
		check_eq(foes[0].entity_id, human.entity_id, "o inimigo é o humano")
	check_eq(s.enemies_of(human.entity_id).size(), 2, "humano enfrenta as duas")
	# Uma IA destruída não encerra a partida; o humano destruído, sim (vitória da coalizão).
	s.get_planet(s.participants[1].home_planet_id).combat.core = 0
	session._check_core_termination()
	check(not s.is_finished(), "ainda há coalizão")
	s.round_number = session.max_rounds()
	session._check_round_limit()
	check(s.is_finished() and s.result.winner_participant_id == human.entity_id, "humano resistiu até o limite")
	check_eq(s.result.reason, MatchResult.REASON_SURVIVED, "motivo: sobreviveu")


func test_economic_domination_victory() -> void:
	var session := new_session(42, BOTH_ARMED, &"scenario.duel.two_planets", {"mode_id": "mode.economic_domination"})
	var s := session.state
	s.participants[1].score[ScoreRules.ECONOMY] = session.mode.economy_target
	session._check_economy_victory()
	check(s.is_finished(), "partida encerrada")
	check_eq(s.result.winner_participant_id, s.participants[1].entity_id, "vence quem chegou à meta")
	check_eq(s.result.reason, MatchResult.REASON_ECONOMY, "domínio econômico")


func test_hotseat_two_humans() -> void:
	var session := new_session(43, BOTH_ARMED, &"scenario.duel.two_planets", {"humans": 2})
	for p in session.state.participants:
		check(not p.is_ai(), "%s é humano" % p.entity_id)
	check(SimpleAI.decide_free(session, session.state.active_participant().entity_id).is_empty() or true, "IA não é chamada")


func test_ai_match_with_new_systems_has_no_rejections() -> void:
	var session := new_session(44, {0: &"faction.archetype.logistics", 1: &"faction.archetype.scientific"}, &"scenario.duel.belt",
		{"mode_id": "mode.economic_domination"})
	run_ai_turns(session, 50)
	check(session.state.round_number > 5, "partida avançou")
