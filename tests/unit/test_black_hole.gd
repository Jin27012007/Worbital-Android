extends TestCase
## Estrela destrutível: bombardeio, colapso em buraco negro, órbitas em espiral e captura.


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


## Procura um tiro que acerte a estrela (prévia completa: mesmo simulador da resolução).
func _star_shot(session: MatchSession) -> Dictionary:
	var me := _me(session)
	var to_star := (session.state.star.position_uw - session.state.planet_position(me.entity_id, session.state.simulation_tick)).angle()
	for k in 25:
		var ang := to_star + (float(k) - 12.0) * 0.05
		for pw in [0.3, 0.5, 0.7]:
			var ok := true
			for d in [-0.06, 0.0, 0.06]:
				var tr := session.preview_fire(me.entity_id, ang + d, pw, &"", true)
				ok = ok and tr != null and tr.hit_body_id == session.state.star.entity_id and tr.flight_ticks < 600
			if ok:
				return {"angle": ang, "power": pw}
	return {}


func _pass_until(session: MatchSession, cond: Callable, max_turns: int) -> void:
	for i in max_turns:
		if cond.call() or session.state.is_finished():
			return
		session.submit(cmd(session, GameCommand.PASS))


func test_bombarding_star_damages_and_collapses_it() -> void:
	var session := new_session(301)
	var s := session.state
	check_eq(s.star.integrity, StarState.INTEGRITY_MAX, "estrela intacta")
	var shot := _star_shot(session)
	check(not shot.is_empty(), "há um tiro que acerta a estrela")
	if shot.is_empty():
		return
	s.star.integrity = 5
	var r0 := s.star.radius_uw
	var m0 := s.star.mass_um
	var res := session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, shot["angle"], shot["power"])))
	check(res.accepted, "disparo aceito: %s" % str(res.error_code))
	_pass_until(session, func(): return s.star.is_black_hole(), 12)
	check(s.star.is_black_hole(), "a estrela colapsou")
	check_eq(s.star.integrity, 0, "integridade zerada")
	check(absf(s.star.radius_uw - r0 * StarCollapseRules.HORIZON_FRACTION) < 0.001, "raio vira o horizonte")
	check(absf(s.star.mass_um - m0 * StarCollapseRules.MASS_FACTOR) < 0.5, "massa cresce")
	check_eq(s.event_log.filter(func(e): return e.event_type == &"star.collapsed").size(), 1, "evento de colapso")
	for o in s.orbits:
		if o.parent_body_id == s.star.entity_id and not o.is_incursion():
			check(o.is_decaying(), "órbita em espiral: %s" % o.orbiter_body_id)
	check(not s.is_solar_fury(), "sem fúria solar com buraco negro")


func test_star_damage_without_collapse() -> void:
	var session := new_session(302)
	var s := session.state
	var shot := _star_shot(session)
	if shot.is_empty():
		check(false, "tiro na estrela")
		return
	var res := session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, shot["angle"], shot["power"])))
	check(res.accepted, "disparo aceito: %s" % str(res.error_code))
	_pass_until(session, func(): return s.star.integrity < StarState.INTEGRITY_MAX, 12)
	check(s.star.integrity < StarState.INTEGRITY_MAX and s.star.integrity > 0, "estrela danificada sem colapsar (%d, tiro %s, projéteis %d)" % [s.star.integrity, str(shot), s.projectiles.size()])
	check(not s.star.is_black_hole(), "ainda é estrela")
	check(s.event_log.any(func(e): return e.event_type == &"star.damaged"), "evento de dano")


func test_spiral_is_continuous_and_accelerates_inward() -> void:
	var session := new_session(303)
	var s := session.state
	var o := s.orbit_of_body(s.planets[0].entity_id)
	var tc := s.simulation_tick + 10
	var before := OrbitalModel.position_at(o, Vector2.ZERO, tc)
	var v_before := OrbitalModel.velocity_at(o, tc)
	o.decay_t0 = tc
	o.decay_ticks = 2400
	var after := OrbitalModel.position_at(o, Vector2.ZERO, tc, 0.001)
	check(before.distance_to(after) < 0.5, "posição contínua no colapso")
	var v_after := OrbitalModel.velocity_at(o, tc, 0.001)
	check(v_before.distance_to(v_after) < v_before.length() * 0.2 + 1.0, "velocidade quase contínua")
	var r_mid := OrbitalModel.radius_at(o, tc + 1200)
	check(r_mid < o.semi_major_axis_uw and r_mid > o.semi_major_axis_uw * 0.5, "raio encolhe aos poucos")
	check(OrbitalModel.radius_at(o, tc + 2400) <= 0.001, "fim da espiral no centro")
	# Velocidade analítica bate com a diferença finita das posições.
	var t := tc + 600
	var fd := (OrbitalModel.position_at(o, Vector2.ZERO, t, 0.5) - OrbitalModel.position_at(o, Vector2.ZERO, t, 0.4)) / (0.1 * SimConstants.DT)
	check(fd.distance_to(OrbitalModel.velocity_at(o, t, 0.45)) < fd.length() * 0.02 + 0.05, "velocidade analítica coerente")


func test_black_hole_swallows_planet_and_eliminates_owner() -> void:
	var session := new_session(304)
	var s := session.state
	session._collapse_star(&"", s.simulation_tick)
	for o in s.orbits:
		if o.is_decaying():
			o.decay_ticks = 360
	_pass_until(session, func(): return s.is_finished(), 30)
	check(s.is_finished(), "partida termina com os planetas engolidos")
	var eaten := 0
	for p in s.planets:
		if s.star.is_consumed(p.entity_id):
			eaten += 1
			check_eq(p.combat.core, 0, "núcleo perdido")
			check(s.owner_participant_of_planet(p.entity_id).is_eliminated, "dono eliminado")
	check(eaten >= 1, "planeta engolido")
	check_eq(s.result.reason, MatchResult.REASON_BLACK_HOLE, "motivo: buraco negro")
	check(s.event_log.any(func(e): return e.event_type == &"body.consumed"), "evento de captura")


func test_black_hole_survives_save_roundtrip() -> void:
	var session := new_session(305)
	var s := session.state
	session._collapse_star(&"", s.simulation_tick)
	session.submit(cmd(session, GameCommand.PASS))
	var text := snapshot_text(session)
	var vr := ValidationResult.new()
	var loaded := SnapshotCodec.decode(JSON.parse_string(text), vr)
	check(vr.is_valid(), "decodifica")
	check(loaded != null, "carregou")
	if loaded == null:
		return
	check(loaded.star.is_black_hole(), "buraco negro salvo")
	check_eq(loaded.star.collapsed_tick, s.star.collapsed_tick, "tick do colapso")
	var o1 := loaded.orbit_of_body(loaded.planets[0].entity_id)
	check(o1.is_decaying(), "espiral salva")
	var vres := MatchStateValidator.validate(loaded, catalog)
	check(vres.is_valid(), "estado válido após carregar: %s" % vres.describe())
	check_eq(CanonicalJson.stringify(SnapshotCodec.encode(loaded, catalog)), text, "ida e volta idêntica")
