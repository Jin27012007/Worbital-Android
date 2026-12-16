extends TestCase
## Fragatas (cerco com casco), interceptadores (patrulha), alianças (3+ participantes) e armas
## gravitacionais avançadas (poço de singularidade, canhão repulsor, lente gravitacional).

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
		if session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


func _with_dock(session: MatchSession, techs: Array) -> PlanetState:
	var me := _me(session)
	_rich(me)
	session.install_structure(me, catalog.structure(&"structure.orbital_dock"), 3)
	for t in techs:
		me.research.completed.append(StringName(t))
	return me


func _events(session: MatchSession, type: StringName) -> Array:
	return session.state.event_log.filter(func(e): return e.event_type == type)


# ---------------------------------------------------------------- Fragata

func test_frigate_sieges_and_point_defense_wears_its_hull() -> void:
	var session := new_session(61)
	var s := session.state
	var me := _with_dock(session, [])
	var foe := _foe(session)
	session.install_structure(foe, catalog.structure(&"structure.point_defense"), 4)
	var payload := {"planet_id": String(me.entity_id), "ship_definition_id": "ship.frigate", "target_body_id": String(foe.entity_id)}
	check_eq(session.check_command(cmd(session, GameCommand.LAUNCH_SHIP, payload)), &"ERR_REQUIREMENT_NOT_MET", "exige Casco de fragata I")
	me.research.completed.append(&"technology.industry.frigate_hull_1")
	check(session.submit(cmd(session, GameCommand.LAUNCH_SHIP, payload)).accepted, "fragata lançada")
	var frigate := s.ships[0]
	check_eq(frigate.hull, 4, "casco cheio")
	for i in 12:
		_pass_round(session)
		if frigate.is_stationed():
			break
	check(frigate.is_stationed(), "fragata em cerco")
	check(frigate.hull < 4, "o antiaéreo desgastou o casco (%d)" % frigate.hull)
	check_eq(_events(session, &"fleet.siege_started").size(), 1, "cerco anunciado")
	var attacks := _events(session, &"fleet.corvette_attack").size()
	check_eq(attacks, 1, "ataque na chegada")
	# Sem antiaéreo depois, o cerco continua e ataca de novo a cada rodada.
	for st in foe.structures:
		if st.definition_id == &"structure.point_defense":
			st.integrity = 0
	EconomyRules.recompute_derived(catalog, s, foe, session.scenario)
	for i in 3:
		_pass_round(session)
	check(_events(session, &"fleet.corvette_attack").size() >= 3, "cerco: um ataque por rodada (%d)" % _events(session, &"fleet.corvette_attack").size())
	check(not s.ships.has(frigate), "cerco terminado, a fragata volta")
	check_eq(_events(session, &"fleet.siege_ended").size(), 1, "fim do cerco anunciado")
	# Save/load com nave em posição.
	var text := snapshot_text(session)
	var r := ValidationResult.new()
	var loaded := SnapshotCodec.decode(JSON.parse_string(text), r)
	check(r.is_valid(), "save válido")


# ---------------------------------------------------------------- Interceptador

func test_interceptor_patrols_adds_charge_and_downs_incoming_ship() -> void:
	var session := new_session(62)
	var s := session.state
	var me := _with_dock(session, [&"technology.defense.interceptor_wing_1"])
	var foe := _foe(session)
	var bad := {"planet_id": String(me.entity_id), "ship_definition_id": "ship.interceptor", "target_body_id": String(foe.entity_id)}
	check_eq(session.check_command(cmd(session, GameCommand.LAUNCH_SHIP, bad)), &"ERR_INVALID_TARGET", "não patrulha planeta inimigo")
	var good := {"planet_id": String(me.entity_id), "ship_definition_id": "ship.interceptor", "target_body_id": String(me.entity_id)}
	check(session.submit(cmd(session, GameCommand.LAUNCH_SHIP, good)).accepted, "interceptador lançado")
	session.submit(cmd(session, GameCommand.PASS))  # fecha a rodada: chega e entra em patrulha
	var guard := s.ships[0]
	check(guard.is_stationed(), "em patrulha")
	check_eq(session.patrol_count(me), 1, "conta como patrulha")
	check_eq(me.combat.intercept_charges, EconomyRules.intercept_charges_for(catalog, me) + 1, "+1 carga de interceptação")
	# Corveta inimiga chegando é abatida pelo interceptador, que se perde na troca.
	var corvette := session._make_ship(foe, catalog.ship(&"ship.corvette"), me.entity_id, s.participants[1].entity_id)
	corvette.arrival_round = s.round_number
	s.ships.append(corvette)
	var core0 := me.combat.core
	var shield0 := me.combat.shield
	_pass_round(session)
	check(not s.ships.has(corvette), "corveta abatida")
	check(not s.ships.has(guard), "interceptador gasto")
	check(me.combat.core >= core0 and me.combat.shield >= shield0 - 1, "sem ataque da corveta")
	var by := _events(session, &"fleet.ship_destroyed").map(func(e): return String(e.payload.get("by", "")))
	check(by.has("interceptor") and by.has("dogfight"), "registro do combate: %s" % [by])


# ---------------------------------------------------------------- Alianças

func _three(seed_value: int) -> MatchSession:
	return new_session(seed_value, {0: BEL, 1: BEL, 2: BEL}, &"scenario.arena.procedural", {"participants": 3, "arena_seed": seed_value})


func test_alliance_only_with_three_or_more() -> void:
	var duel := new_session(63)
	var other := String(duel.state.participants[1].entity_id)
	check_eq(duel.check_command(cmd(duel, GameCommand.DIPLO_PROPOSE, {"kind": "alliance", "to_participant_id": other})),
		&"ERR_REQUIREMENT_NOT_MET", "duelo não tem aliança")


func test_alliance_changes_enemies_and_shared_victory() -> void:
	var session := _three(64)
	var s := session.state
	var a := s.participants[0]
	var b := s.participants[1]
	var c := s.participants[2]
	check(session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "alliance", "to_participant_id": String(b.entity_id)})).accepted, "proposta")
	check_eq(s.active_participant().entity_id, a.entity_id, "propor não gasta o turno")
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(s.active_participant().entity_id, b.entity_id, "vez do destinatário")
	var ai := SimpleAI.decide_free(session, b.entity_id)
	check_eq(ai.get("command_type", &""), GameCommand.DIPLO_RESPOND, "IA responde à aliança")
	check(session.submit(cmd(session, GameCommand.DIPLO_RESPOND, {"accept": true})).accepted, "aceita")
	check(s.diplomacy.are_allied(a.entity_id, b.entity_id), "aliados")
	check(not s.enemies_of(a.entity_id).has(b), "aliado não é inimigo")
	check(s.enemies_of(a.entity_id).has(c), "o terceiro continua inimigo")
	# A IA aliada mira só o terceiro.
	for e in SimpleAI.rank_enemies(session, b.entity_id):
		check(e.entity_id != a.entity_id, "IA não mira o aliado")
	# Não pode fechar a aliança que deixaria todos aliados (a vitória vem de vencer os outros).
	b.ai_profile_id = &"ai.profile.standard"
	check(session.alliance_block_reason(a.entity_id, c.entity_id) == &"", "a com c ainda permitido (b e c inimigos)")
	s.diplomacy.add_alliance(a.entity_id, c.entity_id)
	check_eq(session.alliance_block_reason(b.entity_id, c.entity_id), &"ERR_REQUIREMENT_NOT_MET", "fecharia todos aliados")
	s.diplomacy.remove_alliance(a.entity_id, c.entity_id)
	# Interceptador pode patrulhar o planeta aliado.
	var home_a := s.home_planet(a.entity_id)
	_rich(home_a)
	session.install_structure(home_a, catalog.structure(&"structure.orbital_dock"), 3)
	home_a.research.completed.append(&"technology.defense.interceptor_wing_1")
	check_eq(session.launch_block_reason(home_a.entity_id, &"ship.interceptor", b.home_planet_id), &"", "patrulha no aliado")
	# Terceiro eliminado: vitória conjunta.
	s.home_planet(c.entity_id).combat.core = 0
	session._check_core_termination()
	check(s.is_finished(), "fim com só aliados")
	check_eq(s.result.reason, MatchResult.REASON_ALLIANCE, "vitória da aliança")
	check(s.result.is_winner(a.entity_id) and s.result.is_winner(b.entity_id), "os dois vencem")
	check(not s.result.is_winner(c.entity_id), "o eliminado perde")
	var r := ValidationResult.new()
	var loaded := SnapshotCodec.decode(JSON.parse_string(snapshot_text(session)), r)
	check(r.is_valid() and loaded.diplomacy.are_allied(a.entity_id, b.entity_id), "aliança no save")
	check_eq(loaded.result.co_winner_ids.size(), 1, "covencedor no save")


func test_breaking_alliance_is_immediate_with_cooldown() -> void:
	var session := _three(65)
	var s := session.state
	var a := s.participants[0]
	var b := s.participants[1]
	s.diplomacy.add_alliance(a.entity_id, b.entity_id)
	var brk := {"to_participant_id": String(b.entity_id)}
	check(session.submit(cmd(session, GameCommand.DIPLO_DECLARE_WAR, brk)).accepted, "rompe")
	check(not s.diplomacy.are_allied(a.entity_id, b.entity_id), "não são mais aliados")
	check(s.enemies_of(a.entity_id).has(b), "inimigos de novo")
	check_eq(session.check_command(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "alliance", "to_participant_id": String(b.entity_id)})),
		&"ERR_COOLDOWN", "espera para nova aliança")


func test_ai_multi_match_with_alliances_has_no_rejections() -> void:
	var session := new_session(66, {0: BEL, 1: &"faction.archetype.industrial", 2: &"faction.archetype.energetic", 3: &"faction.archetype.fortified"},
		&"scenario.arena.procedural", {"participants": 4, "arena_seed": 66})
	run_ai_turns(session, 80)
	check(session.state.round_number > 8, "partida avançou")
	var proposed := _events(session, &"diplomacy.proposed").filter(func(e): return String(e.payload.get("kind", "")) == "alliance")
	check(proposed.size() > 0, "a IA propôs aliança")


# ---------------------------------------------------------------- Armas gravitacionais

func test_singularity_well_opens_next_round_and_bends_shots() -> void:
	var session := new_session(67)
	var s := session.state
	var me := _me(session)
	_rich(me)
	me.research.completed.append(&"technology.energy.singularity_1")
	session.install_structure(me, catalog.structure(&"structure.weapon.singularity_projector"), 4)
	var sing: WeaponState = null
	for w in s.weapons_of_planet(me.entity_id):
		if w.definition_id == &"weapon.singularity_projector":
			sing = w
	check(sing != null, "projetor instalado")
	var kin := s.weapon_of_planet(me.entity_id)
	var before := session.preview_fire(me.entity_id, 0.9, 0.7, &"", false, kin.entity_id)
	var payload := {"weapon_instance_id": String(sing.entity_id), "origin_entity_id": String(me.entity_id), "angle_rad": 0.9, "power": 0.6}
	var r := session.submit(cmd(session, GameCommand.FIRE, payload))
	check(r.accepted, "disparo: %s" % r.error_code)
	var opened := false
	for i in 8:
		if not s.gravity_wells.is_empty():
			opened = true
			break
		session.submit(cmd(session, GameCommand.PASS))
	check(opened, "poço aberto no fim do projétil")
	check_eq(_events(session, &"combat.gravity_well_opened").size(), 1, "anunciado")
	var w: Dictionary = s.gravity_wells[0]
	check_eq(int(w["start_round"]), int(w["end_round"]) - 1, "dura 2 rodadas")
	# Ativo só a partir da rodada seguinte ao disparo.
	while s.round_number < int(w["start_round"]):
		session.submit(cmd(session, GameCommand.PASS))
	check_eq(session.simulator.extra_mass_count(), 1, "poço no simulador")
	while s.active_participant().home_planet_id != me.entity_id:
		session.submit(cmd(session, GameCommand.PASS))
	var after := session.preview_fire(me.entity_id, 0.9, 0.7, &"", false, kin.entity_id)
	check(before.points[-1].distance_to(after.points[-1]) > 3.0, "o poço curva a prévia")
	var text := snapshot_text(session)
	var vr := ValidationResult.new()
	var loaded := MatchSession.new(SnapshotCodec.decode(JSON.parse_string(text), vr), catalog)
	check(vr.is_valid(), "save válido")
	check_eq(loaded.simulator.extra_mass_count(), 1, "poço reconstruído ao carregar")
	while s.round_number <= int(w["end_round"]):
		session.submit(cmd(session, GameCommand.PASS))
	check(s.gravity_wells.is_empty(), "poço fechado")
	check_eq(session.simulator.extra_mass_count(), 0, "fora do simulador")


func test_repulsor_is_pushed_away_by_masses() -> void:
	var session := new_session(68)
	var s := session.state
	var me := _me(session)
	_rich(me)
	me.research.completed.append(&"technology.energy.repulsor_1")
	session.install_structure(me, catalog.structure(&"structure.weapon.repulsor_battery"), 4)
	var rep: WeaponState = null
	for w in s.weapons_of_planet(me.entity_id):
		if w.definition_id == &"weapon.repulsor_cannon":
			rep = w
	check(rep != null, "repulsor instalado")
	check(catalog.weapon(&"weapon.repulsor_cannon").gravity_scale < 0.0, "gravidade negativa")
	# Mirando a estrela: o normal cai para ela; o repulsor é empurrado para longe.
	var origin := s.planet_position(me.entity_id, s.simulation_tick)
	var at_star := (Vector2.ZERO - origin).angle()
	var normal := session.preview_fire(me.entity_id, at_star, 0.3, &"", true, s.weapon_of_planet(me.entity_id).entity_id)
	var repelled := session.preview_fire(me.entity_id, at_star, 0.3, &"", true, rep.entity_id)
	var min_n := INF
	var min_r := INF
	for p in normal.points:
		min_n = minf(min_n, p.length())
	for p in repelled.points:
		min_r = minf(min_r, p.length())
	check(min_r > min_n + 20.0, "repulsor passa mais longe da estrela (%.0f vs %.0f)" % [min_r, min_n])


func test_gravity_lens_deflects_incoming_shots() -> void:
	var session := new_session(69)
	var s := session.state
	var me := _me(session)
	var foe := _foe(session)
	var kin := s.weapon_of_planet(me.entity_id)
	var origin := s.planet_position(me.entity_id, s.simulation_tick)
	var target := s.planet_position(foe.entity_id, s.simulation_tick + 300)
	var angle := (target - origin).angle()
	var before := session.preview_fire(me.entity_id, angle, 0.8, foe.entity_id, true, kin.entity_id)
	foe.research.completed.append(&"technology.defense.gravity_lens_1")
	session.install_structure(foe, catalog.structure(&"structure.gravity_lens"), 4)
	session.sync_event_masses()
	check_eq(session.simulator.extra_mass_count(), 1, "lente no simulador")
	check(session.simulator.extra_gm(0) < 0.0, "massa negativa (repulsão)")
	check_eq(session.simulator.extra_body(0), session.simulator.body_index(foe.entity_id), "presa ao planeta")
	check(session.simulator.extra_position(0, s.simulation_tick + 100).distance_to(s.planet_position(foe.entity_id, s.simulation_tick + 100)) < 0.01,
		"acompanha a órbita")
	var after := session.preview_fire(me.entity_id, angle, 0.8, foe.entity_id, true, kin.entity_id)
	var diff := 0.0
	var n := mini(before.points.size(), after.points.size())
	for i in n:
		diff = maxf(diff, before.points[i].distance_to(after.points[i]))
	check(diff > 3.0, "a lente desvia o tiro (%.1f UW)" % diff)


# ---------------------------------------------------------------- Regressão: ordem de turno

func test_round_still_closes_after_last_seat_is_eliminated() -> void:
	var session := new_session(70, {0: BEL, 1: BEL, 2: BEL}, &"scenario.arena.procedural", {"participants": 3, "arena_seed": 70})
	var s := session.state
	s.participants[2].is_eliminated = true
	var r0 := s.round_number
	session.submit(cmd(session, GameCommand.PASS))
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(s.round_number, r0 + 1, "a rodada fecha ao passar pelo último eliminado")
	check_eq(s.active_participant_index, 0, "a vez volta ao primeiro")
