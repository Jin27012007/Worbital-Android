extends TestCase
## Corpos errantes: propulsores, captura, estilhaços, fenda cósmica aleatória e Incursão tripla.

const OPTS := {"mode_id": "mode.incursion", "arena_seed": 7}


func _session(mode: String = "mode.incursion", root_seed: int = 31) -> MatchSession:
	return new_session(root_seed, BOTH_ARMED, &"scenario.arena.procedural", {"mode_id": mode, "arena_seed": 7})


func _pass(session: MatchSession, n: int) -> void:
	for i in n:
		if session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


func _thrusters(s: MatchState, pid: StringName) -> Array:
	var out := []
	for st in s.get_planet(pid).structures:
		if st.definition_id == IncursionRules.THRUSTER_ID:
			out.append(st)
	return out


func test_thrusters_installed_and_not_buildable() -> void:
	var s := _session().state
	var pid := IncursionRules.invader_planet_id(s)
	check_eq(_thrusters(s, pid).size(), 2, "intruso com dois propulsores")
	var sdef := catalog.structure(IncursionRules.THRUSTER_ID)
	check(not sdef.buildable, "propulsor não se constrói")
	var me := s.home_planet(s.participants[0].entity_id)
	check_eq(EconomyRules.build_block_reason(catalog, s, me, sdef), &"ERR_NOT_BUILDABLE", "bloqueado no menu de obras")


func test_thrusters_pull_route_back_unless_destroyed() -> void:
	var outcomes := []
	for cut in [false, true]:
		var session := _session()
		var s := session.state
		var pid := IncursionRules.invader_planet_id(s)
		if cut:
			for st in _thrusters(s, pid):
				st.integrity = 0
		# Desvio modesto: sozinho tiraria o intruso da rota.
		var o := s.orbit_of_body(pid)
		o.add_impulse(0, o.track_v.orthogonal().normalized() * 4.0)
		var before := float(IncursionRules.forecast(s)["clearance_uw"])
		_pass(session, 2 * 3 + 1)  # passa da rodada da primeira correção
		var f := IncursionRules.forecast(s)
		outcomes.append(float(f["clearance_uw"]) if not f.is_empty() else INF)
		check(before > 0.0, "o empurrão tirou da rota (%.1f)" % before)
	check(outcomes[0] < outcomes[1] - 1.0, "propulsores puxam de volta (%.1f vs %.1f)" % [outcomes[0], outcomes[1]])


func test_slow_arrival_is_captured_as_moon() -> void:
	var session := _session()
	var s := session.state
	var pid := IncursionRules.invader_planet_id(s)
	var tid := IncursionRules.target_planet_id(s)
	for st in _thrusters(s, pid):
		st.integrity = 0
	# Chega na mesma posição, mas devagar: nova rota que bate no alvo com velocidade relativa baixa.
	var o := s.orbit_of_body(pid)
	var t_hit := int(s.incursion["eta_tick"]) + 40
	var v_t := s.body_velocity(tid, t_hit)
	var p_hit := s.body_position(tid, t_hit) - s.star.position_uw - v_t.normalized() * 2.0
	var p_start := p_hit - (v_t * 0.6 + (p_hit - o.track_p0).normalized() * 4.0) * (float(t_hit) * SimConstants.DT)
	o.track_p0 = p_start
	o.track_v = (p_hit - p_start) / (float(t_hit) * SimConstants.DT)
	var me := s.home_planet(s.participants[0].entity_id)
	var metal_before := int(me.wallet.balances[EconomyRules.METAL])
	_pass(session, 60)
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_CAPTURED, "capturado")
	check_eq(s.orbit_of_body(pid).parent_body_id, tid, "vira lua do alvo")
	check(me.combat.core == me.combat.core_max, "alvo intacto")
	check(s.is_finished() and s.result.is_winner(s.participants[0].entity_id), "alvo vence")
	check(int(me.wallet.balances[EconomyRules.METAL]) > metal_before, "captura rende Metal")
	var d1 := s.body_position(pid, s.simulation_tick).distance_to(s.body_position(tid, s.simulation_tick))
	var d2 := s.body_position(pid, s.simulation_tick + 500).distance_to(s.body_position(tid, s.simulation_tick + 500))
	check(absf(d1 - d2) < 0.01, "órbita circular estável em volta do alvo")


func test_push_efficiency_prefers_lateral_for_head_on() -> void:
	var s := _session().state
	var eff := IncursionRules.push_efficiency(s)
	check(float(eff["lateral"]) > 0.0, "empurrão lateral afasta")
	check(float(eff["ratio"]) > 1.0, "lateral rende mais que frear na rota frontal (%.2f)" % float(eff["ratio"]))
	var pid := IncursionRules.invader_planet_id(s)
	check(s.orbit_of_body(pid).impulses.is_empty(), "teste de eficiência não deixa impulso")


func test_cosmic_rift_event_spawns_minor_rogue_with_partial_impact() -> void:
	var session := new_session(5, BOTH_ARMED, &"scenario.arena.procedural", {"arena_seed": 7})
	var s := session.state
	var planets_before := s.planets.size()
	var target := s.home_planet(s.participants[0].entity_id)
	var ev := DynamicEventState.new()
	ev.entity_id = s.allocate_entity_id()
	ev.definition_id = &"event.orbital.cosmic_rift"
	ev.target_id = target.entity_id
	session._start_event_effect(ev, catalog.dynamic_event(ev.definition_id), s.owned_planets())
	check_eq(s.planets.size(), planets_before + 1, "fenda criou um planeta")
	var e: Dictionary = s.incursions[0]
	check_eq(String(e["kind"]), IncursionRules.KIND_EVENT, "errante de evento")
	check(s.incursion.is_empty(), "não é o intruso principal")
	var pid := StringName(e["planet"])
	check(s.get_planet(pid).is_neutral(), "errante neutro")
	check(bool(IncursionRules.forecast(s, e)["collision"]), "em rota de colisão")
	check(session.simulator.body_index(pid) >= 0, "entra no simulador")
	for st in _thrusters(s, pid):
		st.integrity = 0
	# Save no meio do caminho mantém tudo (planeta criado, rota e contagem da arena).
	var text := snapshot_text(session)
	var vr := ValidationResult.new()
	var decoded := SnapshotCodec.decode(JSON.parse_string(text), vr)
	check(vr.is_valid(), "decodifica")
	var again := MatchSession.new(decoded, catalog)
	check_eq(again.scenario.planet_setups().size(), session.scenario.planet_setups().size(), "mesma arena ao carregar")
	check_eq(CanonicalJson.stringify(SnapshotCodec.encode(decoded, catalog)), text, "save estável")
	_pass(session, 40)
	check(String(e["status"]) != IncursionRules.STATUS_ACTIVE, "errante resolvido (%s)" % e["status"])
	if String(e["status"]) == IncursionRules.STATUS_IMPACT:
		@warning_ignore("integer_division")
		check(target.combat.core > 0 and target.combat.core <= target.combat.core_max - target.combat.core_max / 2 + 1,
			"choque parcial: metade do núcleo (%d/%d)" % [target.combat.core, target.combat.core_max])


func test_rift_event_not_offered_in_incursion() -> void:
	var session := _session()
	check(not session._event_applicable(catalog.dynamic_event(&"event.orbital.cosmic_rift")), "Incursão já tem fenda")
	var normal := new_session(5, BOTH_ARMED, &"scenario.arena.procedural", {"arena_seed": 7})
	check(normal._event_applicable(catalog.dynamic_event(&"event.orbital.cosmic_rift")), "partida comum aceita a fenda")


func test_neutral_rogue_takes_damage_and_shatters() -> void:
	var session := _session("mode.incursion_triple")
	var s := session.state
	var esc: Dictionary = {}
	for e in s.incursions:
		if String(e["kind"]) == IncursionRules.KIND_ESCORT:
			esc = e
			break
	var pid := StringName(esc["planet"])
	var p := s.get_planet(pid)
	var proj := ProjectileState.new()
	proj.entity_id = &"proj_test"
	proj.owner_participant_id = s.participants[0].entity_id
	proj.weapon_definition_id = &"weapon.kinetic_cannon"
	proj.damage = p.combat.core * 3
	proj.damage_type = &"kinetic"
	proj.velocity_uw_s = Vector2(100, 0)
	var pos := s.body_position(pid, s.simulation_tick)
	session._playback = TurnPlayback.new()
	session._resolve_impact({"projectile": proj, "body": pid, "position": pos + Vector2(-p.radius_uw, 0), "fraction": 0.0}, s.simulation_tick)
	check(p.combat.core < p.combat.core_max, "errante neutro leva dano no núcleo")
	session._check_core_termination()
	check_eq(String(esc["status"]), IncursionRules.STATUS_DESTROYED, "destruído")
	var frags := []
	for e in s.incursions:
		if String(e.get("parent", "")) == String(pid):
			frags.append(e)
	check_eq(frags.size(), IncursionRules.FRAGMENT_COUNT, "estilhaços criados")
	for fe in frags:
		var fp := s.get_planet(StringName(fe["planet"]))
		check(fp.mass_um < p.mass_um * 0.2 and fp.radius_uw < p.radius_uw * 0.5, "estilhaço pequeno")
		check(float(fe["impact_frac"]) < 0.5, "dano parcial")
		check(session.simulator.body_index(fp.entity_id) >= 0, "estilhaço no simulador")


func test_triple_incursion_three_rogues_and_end_waits_for_all() -> void:
	var session := _session("mode.incursion_triple")
	var s := session.state
	check_eq(s.incursions.size(), 3, "intruso + 2 escoltas")
	var rifts := []
	var etas := []
	for e in s.incursions:
		check(bool(IncursionRules.forecast(s, e)["collision"]), "%s em rota de colisão" % e["kind"])
		check(bool(e["blocking"]), "todos seguram o fim")
		rifts.append(CanonicalJson.array_to_vec(e["rift"]))
		etas.append(int(e["eta_tick"]))
	check(rifts[0].distance_to(rifts[1]) > 100.0 and rifts[1].distance_to(rifts[2]) > 100.0, "fendas diferentes")
	check(etas[1] < etas[0] and etas[2] > etas[0], "chegadas escalonadas")
	check_eq(IncursionRules.spawned_count(s), 2, "dois planetas criados")
	var vr := MatchStateValidator.validate(s, catalog)
	check(vr.is_valid(), "estado válido: " + vr.describe())
	# Intruso destruído e estilhaços fora: a partida ainda espera as escoltas.
	s.get_planet(IncursionRules.invader_planet_id(s)).combat.core = 0
	_pass(session, 2)
	for e in s.incursions:
		if String(e["kind"]) == IncursionRules.KIND_FRAGMENT:
			s.get_planet(StringName(e["planet"])).combat.core = 0
	_pass(session, 2)
	check(not s.is_finished(), "escoltas ainda a caminho")
	_pass(session, 80)
	check(s.is_finished(), "termina depois que as escoltas se resolvem")
	for e in s.incursions:
		check(String(e["status"]) != IncursionRules.STATUS_ACTIVE, "%s resolvido" % e["kind"])
