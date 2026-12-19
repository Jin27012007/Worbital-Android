extends TestCase


func test_orbit_is_periodic_without_drift() -> void:
	var session := new_session()
	var orbit := session.state.orbits[0]
	var p0 := OrbitalModel.position_at(orbit, Vector2.ZERO, 0)
	var p_many := OrbitalModel.position_at(orbit, Vector2.ZERO, orbit.period_ticks * 500)
	check(p0.is_equal_approx(p_many), "500 períodos sem deriva")
	check(absf(p0.length() - orbit.semi_major_axis_uw) < 0.01, "raio preservado")


func test_hundreds_of_rounds_pass_only() -> void:
	var session := new_session()
	for i in 400:
		var res := session.submit(cmd(session, GameCommand.PASS))
		if session.state.is_finished():
			break
		check(res.accepted, "pass aceito")
	var s := session.state
	for p in s.planets:
		# Errantes de fenda cósmica (evento aleatório) andam em linha reta, não em órbita.
		if IncursionRules.is_rogue_planet(s, p.entity_id):
			continue
		var pos := s.planet_position(p.entity_id, s.simulation_tick)
		check(absf(pos.length() - s.get_orbit(p.orbit_id).semi_major_axis_uw) < 0.01, "órbita estável")


func test_preview_equals_real_resolution() -> void:
	var session := new_session(3)
	var s := session.state
	var me := s.active_participant()
	var planet := s.home_planet(me.entity_id)
	var enemy := s.home_planet(s.opponent_of(me.entity_id).entity_id)
	# A dispersão é reproduzível: uma sessão gêmea (mesma seed) revela o desvio deste disparo,
	# e a prévia com o ângulo desviado deve coincidir bit a bit com a resolução real.
	var twin := new_session(3)
	twin.submit(cmd(twin, GameCommand.FIRE, fire_payload(twin, 0.7, 0.8)))
	var deviation := float(_spawn_event(twin).payload["deviation_rad"])
	var preview := session.preview_fire(planet.entity_id, 0.7 + deviation, 0.8, enemy.entity_id, true)
	var res := session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.7, 0.8)))
	check_eq(float(_spawn_event(session).payload["deviation_rad"]), deviation, "mesmo desvio com a mesma seed")
	check(res.accepted, "disparo aceito")
	# Continua passando até o projétil terminar.
	var guard := 0
	while not s.projectiles.is_empty() and not s.is_finished() and guard < 20:
		session.submit(cmd(session, GameCommand.PASS))
		guard += 1
	var end_event: DomainEvent = null
	for e in s.event_log:
		if e.event_type in [&"projectile.impact_resolved", &"projectile.expired", &"projectile.out_of_bounds"]:
			end_event = e
	check(end_event != null, "projétil terminou")
	if end_event == null:
		return
	check_eq(end_event.simulation_tick, preview.end_tick, "mesmo tick final")
	if end_event.event_type == &"projectile.impact_resolved":
		check_eq(preview.outcome, TrajectoryResult.Outcome.HIT, "prévia previa impacto")
		check_eq(end_event.target_entity_id, preview.hit_body_id, "mesmo corpo atingido")
		var pos := CanonicalJson.array_to_vec(end_event.payload["position_uw"])
		check(pos == preview.impact_position, "mesma posição de impacto (bit a bit)")


func _spawn_event(session: MatchSession) -> DomainEvent:
	for e in session.state.event_log:
		if e.event_type == &"projectile.spawned":
			return e
	return null


func test_weapon_dispersion_is_known_bounded_and_seeded() -> void:
	var limit := 0.0
	var seen := {}
	for sd in [5, 6, 7, 8, 9, 10]:
		var session := new_session(sd)
		var planet := session.state.home_planet(session.state.active_participant().entity_id)
		var weapon := session.state.weapon_of_planet(planet.entity_id)
		limit = session.dispersion_rad(planet, catalog.weapon(weapon.definition_id))
		session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.4, 0.6)))
		var dev := float(_spawn_event(session).payload["deviation_rad"])
		check(absf(dev) <= limit, "desvio dentro da faixa conhecida")
		seen[snappedf(dev, 0.0001)] = true
	check(limit > 0.0, "canhão tem dispersão")
	check(seen.size() > 1, "sementes diferentes, desvios diferentes")


func test_fast_projectile_does_not_tunnel() -> void:
	var session := new_session()
	var sim := session.simulator
	var star_i := sim.body_index(session.state.star.entity_id)
	var p := ProjectileState.new()
	p.position_uw = Vector2(-300, 0)
	# 60000 UW/s => 1000 UW por passo, muito maior que o diâmetro da estrela (110 UW).
	p.velocity_uw_s = Vector2(60000, 0)
	p.lifetime_ticks = 10
	var traj := sim.simulate(p, 0)
	check_eq(traj.outcome, TrajectoryResult.Outcome.HIT, "colisão detectada")
	check_eq(traj.hit_body_id, sim.body_ids[star_i], "atingiu a estrela")
	check(absf(traj.impact_position.x + session.state.star.radius_uw) < 1.0, "ponto de entrada na superfície")


func test_no_nan_near_bodies() -> void:
	var session := new_session()
	var sim := session.simulator
	for i in sim.body_ids.size():
		var c := sim.body_position(i, 0, 0.0)
		for pos in [c, c + Vector2(0.001, 0), c + Vector2(sim.body_radius(i), 0)]:
			var a := sim.acceleration(pos, 0, 0.0)
			check(is_finite(a.x) and is_finite(a.y), "aceleração finita")


func test_grazing_shot_is_continuous_and_deflected() -> void:
	var session := new_session()
	var sim := session.simulator
	var p := ProjectileState.new()
	p.position_uw = Vector2(-600, 90)
	p.velocity_uw_s = Vector2(200, 0)
	p.lifetime_ticks = 600
	var traj := sim.simulate(p, 0)
	var max_jump := 0.0
	for i in range(1, traj.points.size()):
		max_jump = maxf(max_jump, traj.points[i].distance_to(traj.points[i - 1]))
	check(max_jump < 30.0, "trajetória contínua (%.2f)" % max_jump)
	check(traj.points[min(60, traj.points.size() - 1)].y < 90.0, "gravidade da estrela desvia o tiro")


func test_shot_without_body_expires_or_leaves() -> void:
	var session := new_session()
	var p := ProjectileState.new()
	p.position_uw = Vector2(1300, 1300) * 0.7
	p.velocity_uw_s = Vector2(500, 500)
	p.lifetime_ticks = 900
	var traj := session.simulator.simulate(p, 0)
	check_eq(traj.outcome, TrajectoryResult.Outcome.OUT_OF_BOUNDS, "saiu da região")


func test_preview_respects_horizon() -> void:
	var session := new_session()
	var traj := session.preview_fire(session.state.planets[0].entity_id, 3.0, 1.0)
	check(traj.flight_ticks <= session.scenario.preview_horizon_ticks, "horizonte respeitado")


func test_preview_is_query_without_mutation() -> void:
	var session := new_session()
	var before := snapshot_text(session)
	session.preview_fire(session.state.planets[0].entity_id, 1.0, 0.5)
	check_eq(snapshot_text(session), before, "prévia não altera estado")
