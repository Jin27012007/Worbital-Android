extends TestCase


func test_rejected_command_does_not_mutate() -> void:
	var session := new_session()
	var before := snapshot_text(session)
	var c := cmd(session, GameCommand.FIRE, fire_payload(session, 0.0, 5.0))  # potência inválida
	var res := session.submit(c)
	check(not res.accepted, "rejeitado")
	check_eq(res.error_code, &"ERR_INVALID_PAYLOAD", "código")
	check_eq(snapshot_text(session), before, "estado inalterado")


func test_wrong_participant_rejected() -> void:
	var session := new_session()
	var other := session.state.participants[1].entity_id
	var c := GameCommand.create(session.state, other, GameCommand.PASS, {}, &"x1")
	check_eq(session.submit(c).error_code, &"ERR_NOT_ACTIVE_PARTICIPANT", "participante errado")


func test_stale_revision_rejected() -> void:
	var session := new_session()
	var c1 := cmd(session, GameCommand.PASS)
	var c2 := cmd(session, GameCommand.PASS)  # criado com a mesma revisão
	check(session.submit(c1).accepted, "primeiro aceito")
	c2.issuer_id = session.state.active_participant().entity_id
	check_eq(session.submit(c2).error_code, &"ERR_STALE_STATE", "revisão obsoleta")


func test_idempotent_command_id() -> void:
	var session := new_session()
	var c := cmd(session, GameCommand.PASS)
	var r1 := session.submit(c)
	var tick := session.state.simulation_tick
	var r2 := session.submit(c)
	check(r1.accepted and r2.accepted, "mesmo resultado")
	check(r2.duplicate_of_processed, "marcado como duplicado")
	check_eq(session.state.simulation_tick, tick, "não executou duas vezes")


func test_pass_advances_exactly_t_turn() -> void:
	var session := new_session()
	var t0 := session.state.simulation_tick
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(session.state.simulation_tick - t0, session.scenario.turn_physics_ticks, "T_turn exato")


func test_unknown_payload_field_rejected() -> void:
	var session := new_session()
	var c := cmd(session, GameCommand.PASS, {"extra": 1})
	check_eq(session.submit(c).error_code, &"ERR_INVALID_PAYLOAD", "campo desconhecido")


func test_round_upkeep_once_after_both() -> void:
	var session := new_session()
	var s := session.state
	var energy0 := s.planets[0].wallet.get_balance(EconomyRules.ENERGY)
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(s.round_number, 1, "ainda rodada 1 após primeiro turno")
	check_eq(s.planets[0].wallet.get_balance(EconomyRules.ENERGY), energy0, "sem produção no meio da rodada")
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(s.round_number, 2, "rodada 2")
	var produced := 0
	for e in s.event_log:
		if e.event_type == &"economy.production_credited" and e.source_entity_id == s.planets[0].entity_id:
			produced += 1
	check_eq(produced, 1, "produção creditada uma vez")
	check_eq(s.planets[0].wallet.get_balance(EconomyRules.ENERGY), energy0 + int(ResourceWalletState.fold({EconomyRules.ENERGY: session.scenario.base_energy_per_round, EconomyRules.METAL: session.scenario.base_metal_per_round})[EconomyRules.ENERGY]), "energia creditada")


func test_each_accepted_command_consumes_one_turn() -> void:
	var session := new_session()
	var turn0 := session.state.turn_number
	var actor0 := session.state.active_participant().entity_id
	session.submit(cmd(session, GameCommand.PASS))
	check_eq(session.state.turn_number, turn0 + 1, "turno avançou")
	check(session.state.active_participant().entity_id != actor0, "turno passou ao adversário")


func test_event_sequence_monotonic() -> void:
	var session := new_session()
	for i in 6:
		session.submit(cmd(session, GameCommand.FIRE if i % 2 == 0 else GameCommand.PASS,
			fire_payload(session, float(i), 0.6) if i % 2 == 0 else {}))
	var last := 0
	for e in session.state.event_log:
		check(e.sequence > last, "sequência crescente")
		last = e.sequence


func test_finished_match_rejects_commands() -> void:
	var session := new_session()
	session.state.planets[1].combat.core = 0
	session._check_core_termination()
	session.state.phase = MatchState.Phase.MATCH_FINISHED
	check_eq(session.submit(cmd(session, GameCommand.PASS)).error_code, &"ERR_MATCH_FINISHED", "partida encerrada")
