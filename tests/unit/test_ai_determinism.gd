extends TestCase


func test_ai_decision_is_reproducible() -> void:
	var a := new_session(21)
	var b := new_session(21)
	a.submit(cmd(a, GameCommand.PASS))
	b.submit(cmd(b, GameCommand.PASS))
	var da := SimpleAI.decide(a, a.state.active_participant().entity_id)
	var db := SimpleAI.decide(b, b.state.active_participant().entity_id)
	check_eq(CanonicalJson.stringify(da), CanonicalJson.stringify(db), "mesma decisão")


func test_ai_aim_uses_same_preview_and_can_hit() -> void:
	var session := new_session(21)
	var s := session.state
	session.submit(cmd(session, GameCommand.PASS))
	var me := s.active_participant()
	var t0 := Time.get_ticks_msec()
	var shot := SimpleAI.find_best_shot(session, me.home_planet_id, s.opponent_of(me.entity_id).home_planet_id,
		catalog.ai_profile(&"ai.profile.standard"))
	print("        busca de mira: %d ms" % (Time.get_ticks_msec() - t0))
	check(not shot.is_empty(), "encontrou tiro")
	if shot.get("confirmed", false):
		var traj := session.preview_fire(me.home_planet_id, shot["angle"], shot["power"])
		check_eq(traj.hit_body_id, s.opponent_of(me.entity_id).home_planet_id, "prévia confirma alvo")


func test_full_ai_match_is_deterministic_and_terminates() -> void:
	var a := new_session(99)
	var b := new_session(99)
	var t0 := Time.get_ticks_msec()
	run_ai_turns(a, 200)
	print("        partida IA x IA: %d ms, rodada %d, resultado %s" % [Time.get_ticks_msec() - t0, a.state.round_number,
		a.state.result.to_dict() if a.state.result else "nenhum"])
	run_ai_turns(b, 200)
	check(a.state.is_finished(), "partida terminou")
	check_eq(snapshot_text(a), snapshot_text(b), "mesmo estado final")
	var v := MatchStateValidator.validate(a.state, catalog)
	check(v.is_valid(), "estado final válido: " + v.describe())
	for p in a.state.planets:
		for k in p.wallet.balances:
			check(int(p.wallet.balances[k]) >= 0, "sem saldo negativo")
