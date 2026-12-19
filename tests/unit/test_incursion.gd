extends TestCase
## Modo Incursão: planeta errante saindo da fenda em rota de colisão, desvio por impactos,
## colisão, repelido, destruído e save.

const OPTS := {"mode_id": "mode.incursion", "arena_seed": 7}


func _incursion(root_seed: int = 31, opts: Dictionary = OPTS) -> MatchSession:
	return new_session(root_seed, BOTH_ARMED, &"scenario.arena.procedural", opts)


func _pass_until_done(session: MatchSession, max_turns: int) -> void:
	for i in max_turns:
		if session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


## Derruba os propulsores do errante (testes de desvio puro, sem correção de rota).
func _cut_thrusters(s: MatchState, pid: StringName) -> void:
	for st in s.get_planet(pid).structures:
		if st.definition_id == IncursionRules.THRUSTER_ID:
			st.integrity = 0


func test_invader_starts_at_rift_on_collision_course() -> void:
	var session := _incursion()
	var s := session.state
	check(IncursionRules.is_active(s), "incursão ativa")
	var pid := IncursionRules.invader_planet_id(s)
	check_eq(s.get_planet(pid).definition_id, IncursionRules.ROGUE_PLANET_ID, "intruso é o planeta errante")
	check_eq(s.home_planet(s.participants[-1].entity_id).entity_id, pid, "último participante é o intruso")
	check_eq(IncursionRules.target_planet_id(s), s.home_planet(s.participants[0].entity_id).entity_id, "alvo é o humano")
	var rift := CanonicalJson.array_to_vec(s.incursion["rift"])
	check(s.body_position(pid, 0).distance_to(rift) < 1.0, "sai da fenda")
	var f := IncursionRules.forecast(s)
	check(bool(f["collision"]), "rota nominal colide")
	check(int(f["rounds_left"]) >= 10 and int(f["rounds_left"]) <= 13, "chega em ~12 rodadas (%d)" % int(f["rounds_left"]))
	var vr := MatchStateValidator.validate(s, catalog)
	check(vr.is_valid(), "estado válido: " + vr.describe())


func test_undeflected_invader_destroys_target_and_wins() -> void:
	var session := _incursion()
	_pass_until_done(session, 60)
	var s := session.state
	check(s.is_finished(), "partida terminou")
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_IMPACT, "colidiu com o alvo")
	check_eq(s.result.reason, MatchResult.REASON_INCURSION_IMPACT, "motivo: impacto")
	check(not s.result.is_winner(s.participants[0].entity_id), "o alvo perde")
	check_eq(s.home_planet(s.participants[0].entity_id).combat.core, 0, "alvo despedaçado")
	check(s.round_number <= 14, "impacto perto da rodada prevista (%d)" % s.round_number)


func test_impact_pushes_invader_and_is_deterministic() -> void:
	var session := _incursion()
	var s := session.state
	var pid := IncursionRules.invader_planet_id(s)
	var inv := s.get_planet(pid)
	var proj := ProjectileState.new()
	proj.damage = 40
	proj.damage_type = &"kinetic"
	proj.weapon_definition_id = &"weapon.kinetic_cannon"
	var dv := IncursionRules.impact_delta_v(catalog, inv, proj, Vector2(0, 100))
	check(dv.y > 0.9 and absf(dv.x) < 0.0001, "empurra na direção do projétil (%s)" % str(dv))
	proj.damage_type = &"electromagnetic"
	check(IncursionRules.impact_delta_v(catalog, inv, proj, Vector2(0, 100)).length() < 0.0001, "EMP não empurra")
	proj.damage_type = &"kinetic"
	proj.weapon_definition_id = &"weapon.repulsor_cannon"
	check(IncursionRules.impact_delta_v(catalog, inv, proj, Vector2(0, 100)).length() > dv.length() * 2.9, "repulsor triplica")
	# O impulso muda só o futuro: posição contínua no tick seguinte.
	var o := s.orbit_of_body(pid)
	var before := s.body_position(pid, 100)
	o.add_impulse(99, Vector2(5, 0))
	check(s.body_position(pid, 100).distance_to(before) < 0.0001, "posição contínua")
	check(s.body_position(pid, 160).x > OrbitalModel.track_position(o, 160).x - 0.001, "consistente")


func test_enough_deflection_repels_invader() -> void:
	var session := _incursion()
	var s := session.state
	var pid := IncursionRules.invader_planet_id(s)
	var o := s.orbit_of_body(pid)
	# Empurrão lateral grande logo no início (como vários impactos de lado).
	_cut_thrusters(s, pid)
	var side := o.track_v.orthogonal().normalized()
	o.add_impulse(0, side * 9.0)
	check(not bool(IncursionRules.forecast(s)["collision"]), "rota desviada não colide")
	_pass_until_done(session, 80)
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_REPELLED, "repelido")
	check(s.is_finished(), "duelo encerra")
	check_eq(s.result.reason, MatchResult.REASON_REPELLED, "motivo: repelido")
	check(s.result.is_winner(s.participants[0].entity_id), "alvo vence")


func test_destroying_invader_core_wins_and_stops_it() -> void:
	var session := _incursion()
	var s := session.state
	var pid := IncursionRules.invader_planet_id(s)
	s.get_planet(pid).combat.core = 0
	_pass_until_done(session, 2)  # o núcleo zerado é visto no fechamento da rodada
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_DESTROYED, "destruído")
	# Estilhaços seguem a rota: a vitória espera eles se resolverem.
	check_eq((s.incursion.get("fragments", []) as Array).size(), IncursionRules.FRAGMENT_COUNT, "estilhaçou")
	check(not s.is_finished(), "estilhaços ainda a caminho seguram o fim")
	_pass_until_done(session, 60)
	check(s.is_finished(), "partida terminou")
	check(s.result.is_winner(s.participants[0].entity_id), "alvo vence (estilhaços só arranham)")
	var me := s.home_planet(s.participants[0].entity_id)
	check(me.combat.core > 0 and me.combat.core < me.combat.core_max, "estilhaços tiraram parte do núcleo (%d)" % me.combat.core)
	var p1 := s.body_position(pid, s.simulation_tick + 10)
	var p2 := s.body_position(pid, s.simulation_tick + 300)
	check(p1.distance_to(p2) < 0.01, "destroços param")


func test_incursion_save_round_trip_keeps_track() -> void:
	var session := _incursion()
	var s := session.state
	s.orbit_of_body(IncursionRules.invader_planet_id(s)).add_impulse(5, Vector2(1.5, -0.5))
	session.submit(cmd(session, GameCommand.PASS))
	var text := snapshot_text(session)
	var vr := ValidationResult.new()
	var decoded := SnapshotCodec.decode(JSON.parse_string(text), vr)
	check(vr.is_valid(), "decodifica")
	var pid := IncursionRules.invader_planet_id(s)
	check(decoded.body_position(pid, 900).distance_to(s.body_position(pid, 900)) < 0.001, "mesma rota após carregar")
	check_eq(decoded.incursion["status"], s.incursion["status"], "status salvo")
	check_eq(CanonicalJson.stringify(SnapshotCodec.encode(decoded, catalog)), text, "save estável")


func test_ai_match_runs_to_an_end() -> void:
	var session := _incursion(57, {"mode_id": "mode.incursion", "arena_seed": 11, "participants": 3})
	run_ai_turns(session, 66)
	var s := session.state
	print("  incursão IA: status=%s rodada=%d desvio=%.2f fim=%s" % [s.incursion["status"], s.round_number,
		float(s.incursion["deflection_uw_s"]), str(s.result.reason) if s.result != null else "-"])
	check(s.participants.size() == 3, "jogador, rival e intruso")
	check(String(s.incursion["status"]) != IncursionRules.STATUS_ACTIVE or s.is_finished(), "incursão resolvida")


func test_never_counts_as_repelled_while_still_on_course() -> void:
	# Com três participantes a rota é mais longa e a distância chega a subir antes de cair.
	var session := _incursion(57, {"mode_id": "mode.incursion", "arena_seed": 11, "participants": 3})
	var s := session.state
	var guard := 0
	while IncursionRules.is_active(s) and not s.is_finished() and guard < 80:
		session.submit(cmd(session, GameCommand.PASS))
		guard += 1
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_IMPACT, "sem desvio ele chega ao alvo")


func test_target_lost_stops_invader() -> void:
	var session := _incursion(57, {"mode_id": "mode.incursion", "arena_seed": 11, "participants": 3})
	var s := session.state
	s.home_planet(s.participants[0].entity_id).combat.core = 0
	_pass_until_done(session, 4)
	check_eq(String(s.incursion["status"]), IncursionRules.STATUS_TARGET_LOST, "alvo perdido")
	var pid := IncursionRules.invader_planet_id(s)
	check(s.body_position(pid, s.simulation_tick + 5).distance_to(s.body_position(pid, s.simulation_tick + 600)) < 0.01, "intruso para")
