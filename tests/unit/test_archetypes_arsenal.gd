extends TestCase
## Arquétipos planetários, armas como estruturas, defesas automáticas, habilidades exclusivas,
## eventos dinâmicos, reciclagem e rendição.

const IND: StringName = &"faction.archetype.industrial"
const ENE: StringName = &"faction.archetype.energetic"
const BEL: StringName = &"faction.archetype.belligerent"
const FORT: StringName = &"faction.archetype.fortified"
const SCI: StringName = &"faction.archetype.scientific"
const LOG: StringName = &"faction.archetype.logistics"


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _build(session: MatchSession, sid: StringName) -> CommandResult:
	var p := _me(session)
	return session.submit(cmd(session, GameCommand.BUILD, {"planet_id": String(p.entity_id),
		"structure_definition_id": String(sid), "slot_id": p.free_slot_index()}))


func _rich(p: PlanetState) -> void:
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 500


func test_all_archetypes_build_valid_matches_and_not_all_start_armed() -> void:
	var armed := 0
	var unarmed := 0
	for aid in catalog.archetype_ids():
		var session := new_session(7, {0: aid, 1: aid})
		var v := MatchStateValidator.validate(session.state, catalog)
		check(v.is_valid(), "%s válido: %s" % [aid, v.describe()])
		var p := session.state.planets[0]
		var arch := catalog.faction(aid)
		check_eq(p.structures.size(), arch.starting_structure_ids.size(), "%s estruturas iniciais" % aid)
		if session.state.weapons_of_planet(p.entity_id).is_empty():
			unarmed += 1
		else:
			armed += 1
	check_eq(catalog.archetype_ids().size(), 10, "dez especializações (seis documentadas + quatro novas)")
	check(armed > 0 and unarmed > 0, "há arquétipos com e sem arma inicial")


func test_unarmed_planet_cannot_fire_until_it_builds_a_weapon() -> void:
	var session := new_session(7, {0: FORT, 1: FORT})
	var p := _me(session)
	check(session.preview_fire(p.entity_id, 0.0, 0.5) == null, "sem arma não há prévia")
	var r := session.submit(cmd(session, GameCommand.FIRE, {"weapon_instance_id": "ent_999999",
		"origin_entity_id": String(p.entity_id), "angle_rad": 0.0, "power": 0.5}))
	check_eq(r.error_code, &"ERR_ENTITY_NOT_FOUND", "disparo sem arma rejeitado")
	r = _build(session, &"structure.weapon.kinetic_battery")
	check(r.accepted, "bateria construída")
	var w := session.state.weapon_of_planet(p.entity_id)
	check(w != null and p.get_structure(w.structure_id) != null, "arma ligada à estrutura")
	session.submit(cmd(session, GameCommand.PASS))
	r = session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.3, 0.5)))
	check(r.accepted, "dispara após construir")


func test_modifiers_are_additive_and_rounded() -> void:
	check_eq(EconomyRules.apply_pct(8, 15), 9, "+15% de 8")
	check_eq(EconomyRules.apply_pct(4, -15), 3, "-15% de 4")
	check_eq(EconomyRules.apply_pct(0, 20), 0, "zero permanece zero")
	var ind := new_session(3, {0: IND, 1: BEL})
	var pi := ind.state.planets[0]
	var pb := ind.state.planets[1]
	var base := ind.scenario.base_metal_per_round
	# Industrial começa com Mina (+20%); Bélica não tem mina: compara a contribuição de uma mina.
	check_eq(int(EconomyRules.production_for(catalog, ind.state, pi, ind.scenario)[EconomyRules.METAL]) - base, 10, "mina industrial (8 +20%)")
	var wdef := catalog.weapon(&"weapon.kinetic_cannon")
	check_eq(int(EconomyRules.fire_costs(catalog, ind.state, pb, wdef)[EconomyRules.METAL]), 3, "munição bélica mais barata")
	check_eq(int(EconomyRules.fire_costs(catalog, ind.state, pi, wdef)[EconomyRules.METAL]), 4, "munição industrial normal")
	var heavy := catalog.structure(&"structure.weapon.heavy_cannon_battery")
	check_eq(int(EconomyRules.structure_costs(catalog, ind.state, pi, heavy)[EconomyRules.METAL]), EconomyRules.apply_pct(heavy.metal_cost, 10), "arma avançada mais cara para Industrial")
	for aid in catalog.archetype_ids():
		for k in catalog.faction(aid).modifiers:
			check(absi(int(catalog.faction(aid).modifiers[k])) <= FactionArchetype.MAX_ABS_MODIFIER, "modificador limitado")


func test_exclusive_structure_only_for_own_archetype_and_once() -> void:
	var session := new_session(5, {0: BEL, 1: FORT})
	var p := _me(session)
	_rich(p)
	var r := _build(session, &"structure.exclusive.defense_bastion")
	check_eq(r.error_code, &"ERR_NOT_OWNER", "exclusiva de outro arquétipo")
	r = _build(session, &"structure.exclusive.campaign_arsenal")
	check(r.accepted, "exclusiva própria")
	session.submit(cmd(session, GameCommand.PASS))
	r = _build(session, &"structure.exclusive.campaign_arsenal")
	check_eq(r.error_code, &"ERR_LIMIT_REACHED", "no máximo uma")


func test_tech_and_structure_requirements() -> void:
	var session := new_session(5)
	var p := _me(session)
	_rich(p)
	var r := _build(session, &"structure.weapon.missile_silo")
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "silo exige pesquisa e radar")
	r = _build(session, &"structure.weapon.heavy_cannon_battery")
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "canhão pesado exige oficina")
	r = _build(session, &"structure.workshop")
	check(r.accepted, "oficina")
	session.submit(cmd(session, GameCommand.PASS))
	r = _build(session, &"structure.weapon.heavy_cannon_battery")
	check(r.accepted, "canhão pesado após oficina")


func test_weapon_cooldown_rounds() -> void:
	var session := new_session(5)
	var p := _me(session)
	_rich(p)
	p.structures.clear()
	session.state.weapons.clear()
	var st := session.install_structure(p, catalog.structure(&"structure.weapon.heavy_cannon_battery"), 0)
	var w := session.state.weapons_of_planet(p.entity_id)[0]
	check_eq(w.structure_id, st.entity_id, "instância criada")
	var payload := {"weapon_instance_id": String(w.entity_id), "origin_entity_id": String(p.entity_id), "angle_rad": 2.0, "power": 0.3}
	check(session.submit(cmd(session, GameCommand.FIRE, payload)).accepted, "primeiro disparo")
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(session.check_command(cmd(session, GameCommand.FIRE, payload)), &"ERR_COOLDOWN", "recarga de 1 rodada")


func test_recycle_refunds_metal_and_removes_weapon() -> void:
	var session := new_session(5)
	var p := _me(session)
	var w := session.state.weapon_of_planet(p.entity_id)
	var st := p.get_structure(w.structure_id)
	var m0 := p.wallet.get_balance(EconomyRules.METAL)
	var r := session.submit(cmd(session, GameCommand.RECYCLE, {"planet_id": String(p.entity_id), "structure_id": String(st.entity_id)}))
	check(r.accepted, "reciclagem aceita")
	check(session.state.weapon_of_planet(p.entity_id) == null, "arma removida com a estrutura")
	@warning_ignore("integer_division")
	var refund := catalog.structure(st.definition_id).metal_cost * EconomyRules.BASE_RECYCLE_REFUND_PCT / 100
	check(p.wallet.get_balance(EconomyRules.METAL) >= m0 + refund, "metade do Metal devolvida")


func test_fortified_shield_absorbs_more_and_bastion_reduces_core_damage() -> void:
	var c := PlanetCombatState.new()
	c.core = 100
	c.core_max = 100
	c.shield = 20
	c.shield_max = 20
	var res := CombatRules.apply_damage(c, 22, 1, 10)
	check_eq(int(res["shield"]), 22, "20 de escudo absorvem 22 com +10%")
	check_eq(c.core, 100, "núcleo intacto")
	c.shield = 0
	res = CombatRules.apply_damage(c, 40, 2, 0, 15)
	check_eq(int(res["reduced"]), 6, "Bastião evita 15%")
	check_eq(c.core, 66, "núcleo recebe o restante")


func test_point_defense_intercepts_rockets_but_not_shells() -> void:
	for weapon_id in [&"weapon.unguided_rocket", &"weapon.kinetic_cannon"]:
		var session := new_session(11, {0: BEL, 1: FORT})
		var s := session.state
		var target := s.planets[1]
		check(target.combat.intercept_charges > 0, "Fortificada começa com antiaéreo carregado")
		var wdef := catalog.weapon(weapon_id)
		var pos := s.planet_position(target.entity_id, s.simulation_tick)
		var proj := session._make_projectile(s.planets[0].entity_id, wdef, 0.0, 0.5, s.participants[0].entity_id, s.allocate_entity_id())
		proj.position_uw = pos + Vector2(target.radius_uw + 150.0, 0.0)
		proj.velocity_uw_s = s.planet_velocity(target.entity_id, s.simulation_tick) + Vector2(-120.0, 0.0)
		proj.thrust_ticks = 0
		s.projectiles.append(proj)
		var r := session.submit(cmd(session, GameCommand.PASS))
		var intercepted := false
		var hit := false
		for e in r.events:
			intercepted = intercepted or e.event_type == &"projectile.intercepted"
			hit = hit or (e.event_type == &"projectile.impact_resolved" and e.target_entity_id == target.entity_id)
		if wdef.interceptable:
			check(intercepted and not hit, "foguete interceptado")
			check_eq(target.combat.intercept_charges, 0, "carga consumida")
		else:
			check(not intercepted and hit, "projétil cinético não é interceptável")


func test_guided_missile_turns_and_laser_flies_straight() -> void:
	var session := new_session(13)
	var s := session.state
	var a := s.planets[0]
	var b := s.planets[1]
	var missile := catalog.weapon(&"weapon.guided_missile")
	var guided := session._make_projectile(a.entity_id, missile, 0.0, 0.5, &"", &"g", b.entity_id)
	var free := session._make_projectile(a.entity_id, missile, 0.0, 0.5, &"", &"f", &"")
	check(guided.guidance_turn_rate_rad_s > 0.0 and free.guidance_turn_rate_rad_s == 0.0, "guiagem só com alvo")
	var rg := session.simulator.simulate(guided, s.simulation_tick, b.entity_id, 2, 0)
	var rf := session.simulator.simulate(free, s.simulation_tick, b.entity_id, 2, 0)
	check(rg.closest_target_distance_uw < rf.closest_target_distance_uw, "míssil guiado se aproxima mais do alvo")
	var laser := session._make_projectile(a.entity_id, catalog.weapon(&"weapon.pulse_laser"), 1.0, 1.0, &"", &"l")
	var p0 := laser.position_uw
	var v0 := laser.velocity_uw_s
	for i in 10:
		session.simulator.step(laser, s.simulation_tick + i)
	check(laser.position_uw.distance_to(p0 + v0 * SimConstants.ticks_to_seconds(10.0)) < 0.001, "laser ignora gravidade")


func test_radar_extends_preview_horizon() -> void:
	var session := new_session(5)
	var p := _me(session)
	var h0 := session.preview_horizon(p.entity_id)
	check(_build(session, &"structure.radar").accepted, "radar construído")
	check_eq(session.preview_horizon(p.entity_id), h0 + catalog.structure(&"structure.radar").preview_horizon_bonus_ticks, "horizonte ampliado")


func test_dynamic_events_have_warning_and_are_deterministic() -> void:
	var a := new_session(31)
	var b := new_session(31)
	var announced := {}
	var started := {}
	for i in 40:
		var id := StringName("pass_%d" % i)
		for e in a.submit(GameCommand.create(a.state, a.state.active_participant().entity_id, GameCommand.PASS, {}, id)).events:
			if e.event_type == &"dynamic_event.announced":
				announced[e.target_entity_id] = e.round_number
			elif e.event_type == &"dynamic_event.started":
				started[e.target_entity_id] = e.round_number
		b.submit(GameCommand.create(b.state, b.state.active_participant().entity_id, GameCommand.PASS, {}, id))
	check(not announced.is_empty(), "ao menos um evento anunciado em 20 rodadas")
	for id in started:
		check(announced.has(id) and announced[id] < started[id], "aviso antes da consequência")
	check_eq(snapshot_text(a), snapshot_text(b), "eventos reproduzíveis pela seed")
	var text := SaveService.serialize(a)
	var loaded := SaveService.parse_text(text, catalog)
	check(loaded.ok(), "save com eventos carrega")
	if loaded.ok():
		check_eq(snapshot_text(loaded.session), snapshot_text(a), "eventos preservados no save")


func test_surrender_gives_victory_to_opponent() -> void:
	var session := new_session(5)
	var s := session.state
	var me := s.active_participant()
	var r := session.submit(cmd(session, GameCommand.SURRENDER))
	check(r.accepted and s.is_finished(), "partida encerrada")
	check_eq(s.result.reason, MatchResult.REASON_SURRENDER, "motivo")
	check_eq(s.result.winner_participant_id, s.opponent_of(me.entity_id).entity_id, "vencedor")
	check(MatchStateValidator.validate(s, catalog).is_valid(), "estado válido")


func test_unarmed_ai_builds_weapon_and_match_terminates() -> void:
	var session := new_session(17, {0: FORT, 1: IND})
	var t0 := Time.get_ticks_msec()
	run_ai_turns(session, 4)
	for p in session.state.planets:
		check(not session.state.weapons_of_planet(p.entity_id).is_empty(), "IA sem arma constrói uma cedo")
	run_ai_turns(session, 220)
	print("        IA Fortificada x Industrial: %d ms, rodada %d, %s" % [Time.get_ticks_msec() - t0, session.state.round_number,
		session.state.result.to_dict() if session.state.result else "nenhum"])
	check(session.state.is_finished(), "partida terminou")
	check(MatchStateValidator.validate(session.state, catalog).is_valid(), "estado final válido")
