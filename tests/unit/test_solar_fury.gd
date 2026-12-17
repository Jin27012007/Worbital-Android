extends TestCase
## Relógio de 20 minutos e fúria solar: quando o tempo acaba, a estrela desliga escudos, antiaéreo,
## iscas e reparo, desfaz alianças e despeja Energia nos planetas (mata-mata).


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _pass_round(session: MatchSession) -> void:
	for i in session.state.participants.size():
		if session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


func test_default_clock_is_twenty_minutes_and_fury_waits_for_turn_end() -> void:
	var session := new_session(81)
	var s := session.state
	check_eq(s.clock_limit_ms, 20 * 60 * 1000, "limite padrão de 20 min")
	check_eq(s.clock_remaining_ms(), 20 * 60 * 1000, "relógio cheio")
	session.advance_clock(20 * 60 * 1000 - 1)
	session.submit(cmd(session, GameCommand.PASS))
	check(not s.is_solar_fury(), "falta 1 ms: sem fúria")
	session.advance_clock(1)
	check(not s.is_solar_fury(), "só começa no fim de um turno")
	check_eq(s.clock_remaining_ms(), 0, "relógio zerado")
	var round_at_end := s.round_number
	session.submit(cmd(session, GameCommand.PASS))
	check(s.is_solar_fury(), "fúria ativa")
	check_eq(s.solar_fury_round, round_at_end, "fixada na rodada em que o relógio estourou")
	check_eq(s.event_log.filter(func(e): return e.event_type == &"star.solar_fury_started").size(), 1, "evento emitido uma vez")


func test_fury_shuts_defenses_and_repair_and_floods_energy() -> void:
	var session := new_session(82)
	var s := session.state
	var me := _me(session)
	session.install_structure(me, catalog.structure(&"structure.point_defense"), me.free_slot_index())
	_pass_round(session)
	check(me.combat.intercept_charges > 0, "antiaéreo carregado antes")
	me.combat.core -= 50
	session.advance_clock(s.clock_limit_ms)
	_pass_round(session)
	check(s.is_solar_fury(), "fúria")
	for p in s.owned_planets():
		check_eq(p.combat.shield, 0, "escudo zerado")
		check_eq(p.combat.intercept_charges, 0, "antiaéreo desligado")
		check_eq(p.combat.decoy_charges, 0, "iscas desligadas")
	var energy_before := me.wallet.get_balance(EconomyRules.ENERGY)
	me.wallet.capacity = 999
	_pass_round(session)
	check(me.wallet.get_balance(EconomyRules.ENERGY) >= energy_before + MatchSession.SOLAR_FURY_ENERGY_PER_ROUND - 1, "Energia da tempestade")
	check_eq(me.combat.shield, 0, "escudo não recarrega")
	while s.active_participant().home_planet_id != me.entity_id:
		session.submit(cmd(session, GameCommand.PASS))
	check_eq(session.check_command(cmd(session, GameCommand.REPAIR, {"planet_id": String(me.entity_id)})), &"ERR_SOLAR_FURY", "sem reparo de núcleo")
	var costs := session.fire_costs(me.entity_id)
	check_eq(int(costs.get(EconomyRules.METAL, 0)), 0, "disparo sem Metal")
	check(int(costs.get(EconomyRules.ENERGY, 0)) > 0, "disparo ainda gasta Energia")


func test_fury_breaks_alliances_and_blocks_new_ones() -> void:
	var bel := &"faction.archetype.belligerent"
	var session := new_session(83, {0: bel, 1: bel, 2: bel}, &"scenario.arena.procedural", {"participants": 3, "arena_seed": 83})
	var s := session.state
	if not s.is_multi():
		check(false, "cenário com 3 participantes")
		return
	var a := s.participants[0].entity_id
	var b := s.participants[1].entity_id
	s.diplomacy.add_alliance(a, b)
	session.advance_clock(s.clock_limit_ms)
	session.submit(cmd(session, GameCommand.PASS))
	check(s.is_solar_fury(), "fúria")
	check(not s.diplomacy.are_allied(a, b), "aliança desfeita")
	check_eq(session.alliance_block_reason(s.active_participant().entity_id, s.participants[0].entity_id), &"ERR_SOLAR_FURY", "sem novas alianças")


func test_clock_and_fury_survive_save_roundtrip() -> void:
	var session := new_session(84)
	session.advance_clock(123456)
	var enc := SnapshotCodec.encode(session.state, catalog)
	var vr := ValidationResult.new()
	var back := SnapshotCodec.decode(JSON.parse_string(JSON.stringify(enc)), vr)
	check(back != null, "decodifica")
	check_eq(back.match_clock_ms, 123456, "relógio salvo")
	check_eq(back.clock_limit_ms, session.state.clock_limit_ms, "limite salvo")
	check_eq(back.solar_fury_round, -1, "sem fúria")


func test_clock_can_be_disabled() -> void:
	var session := new_session(85, BOTH_ARMED, &"scenario.duel.two_planets", {"clock_limit_ms": 0})
	session.advance_clock(99 * 60 * 1000)
	_pass_round(session)
	check(not session.state.is_solar_fury(), "limite 0: sem fúria")
	check_eq(session.state.clock_remaining_ms(), -1, "sem relógio")


func test_fury_supercharges_projectiles_more_each_round() -> void:
	var session := new_session(86)
	var s := session.state
	var a := s.home_planet(s.participants[0].entity_id)
	var wdef := catalog.weapon(&"weapon.kinetic_cannon")
	var base := session._make_projectile(a.entity_id, wdef, 1.0, 1.0, &"", &"p0").damage
	session.advance_clock(s.clock_limit_ms)
	session.submit(cmd(session, GameCommand.PASS))
	check(s.is_solar_fury(), "fúria")
	s.round_number = s.solar_fury_round
	check_eq(session._make_projectile(a.entity_id, wdef, 1.0, 1.0, &"", &"p1").damage, int(round(base * 1.5)), "×1,5 na primeira rodada")
	s.round_number = s.solar_fury_round + 1
	check_eq(session._make_projectile(a.entity_id, wdef, 1.0, 1.0, &"", &"p2").damage, int(round(base * 2.0)), "+0,5 por rodada")
	s.round_number = s.solar_fury_round + 20
	check_eq(session._make_projectile(a.entity_id, wdef, 1.0, 1.0, &"", &"p3").damage, int(round(base * 4.0)), "teto ×4")


func test_survival_mode_has_no_clock_or_fury() -> void:
	var bel := &"faction.archetype.belligerent"
	var session := new_session(87, {0: bel, 1: bel, 2: bel}, &"scenario.arena.procedural",
		{"participants": 3, "arena_seed": 87, "mode_id": "mode.survival"})
	check_eq(session.state.clock_limit_ms, 0, "sobrevivência sem relógio")
	session.advance_clock(30 * 60 * 1000)
	_pass_round(session)
	check(not session.state.is_solar_fury(), "sem fúria na sobrevivência")
