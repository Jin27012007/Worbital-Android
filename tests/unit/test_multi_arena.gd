extends TestCase
## Partidas customizadas: vários adversários (todos contra todos) e planetas neutros.

const FOUR := {0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent",
	2: &"faction.archetype.industrial", 3: &"faction.archetype.fortified"}


func _multi(seed: int = 7, participants: int = 4, neutrals: int = 2) -> MatchSession:
	return new_session(seed, FOUR, &"scenario.arena.procedural",
		{"participants": participants, "neutral_planets": neutrals})


func test_custom_arena_is_valid_and_reproducible() -> void:
	for n in [2, 3, 4, 5]:
		for m in [0, 1, 2]:
			if n + m > ScenarioDefinition.MAX_PLANETS:
				continue
			var base := catalog.scenario(&"scenario.arena.procedural")
			var a := ArenaGenerator.generate(catalog, base, 50 + n * 10 + m, n, m)
			check(a != base, "arena gerada para %d participantes e %d neutros" % [n, m])
			check_eq(a.planets.size(), n + m, "quantidade de planetas (%d+%d)" % [n, m])
			check(ArenaGenerator.validate(catalog, a).is_valid(), "arena válida (%d+%d)" % [n, m])
			var vr := ValidationResult.new()
			a.validate_definition(vr, catalog)
			check(vr.is_valid(), "cenário válido (%d+%d): %s" % [n, m, str(vr.error_codes())])
			var b := ArenaGenerator.generate(catalog, base, 50 + n * 10 + m, n, m)
			check_eq(_layout(b), _layout(a), "mesma seed, mesma arena")


func _layout(sc: ScenarioDefinition) -> String:
	var parts := [String(sc.star_definition_id)]
	for ps in sc.planet_setups():
		parts.append(CanonicalJson.stringify(ps.to_canonical_dict()))
	for bs in sc.body_setups():
		parts.append("%s@%s" % [bs.body_definition_id, bs.orbit_radius_uw])
	return "|".join(parts)


func test_match_has_participants_and_neutral_planets() -> void:
	var s := _multi().state
	check_eq(s.participants.size(), 4, "quatro participantes")
	check_eq(s.planets.size(), 6, "seis planetas")
	var neutral := 0
	for p in s.planets:
		if p.is_neutral():
			neutral += 1
			check(s.owner_participant_of_planet(p.entity_id) == null, "neutro sem dono")
			check(p.structures.is_empty(), "neutro sem estruturas")
	check_eq(neutral, 2, "dois neutros")
	check(s.is_multi(), "partida com vários participantes")
	check_eq(s.enemies_of(s.participants[0].entity_id).size(), 3, "três inimigos")


func test_neutral_planet_is_inert_and_has_no_economy() -> void:
	var session := _multi()
	var s := session.state
	var neutral: PlanetState = null
	for p in s.planets:
		if p.is_neutral():
			neutral = p
	var core := neutral.combat.core
	var pr := ProjectileState.new()
	pr.entity_id = s.allocate_entity_id()
	pr.owner_participant_id = s.participants[0].entity_id
	pr.origin_planet_id = s.participants[0].home_planet_id
	pr.weapon_definition_id = &"weapon.kinetic_cannon"
	var pos := s.planet_position(neutral.entity_id, s.simulation_tick)
	pr.position_uw = pos + pos.normalized() * (neutral.radius_uw + 2.0)
	pr.velocity_uw_s = -pos.normalized() * 400.0 + s.planet_velocity(neutral.entity_id, s.simulation_tick)
	pr.lifetime_ticks = 100
	pr.damage = 40
	s.projectiles.append(pr)
	for i in s.participants.size():
		session.submit(cmd(session, GameCommand.PASS))
	check_eq(neutral.combat.core, core, "neutro não sofre dano")
	check(neutral.craters.size() > 0, "mas fica a cratera")
	check(neutral.wallet.balances.is_empty() or int(neutral.wallet.get_balance(EconomyRules.METAL)) == 0, "neutro não produz")


func test_save_roundtrip_with_multiple_participants() -> void:
	var session := _multi(11, 3, 1)
	session.submit(cmd(session, GameCommand.PASS))
	var out := SaveService.parse_text(SaveService.serialize(session), catalog)
	check(out.ok(), "save com 3 participantes e 1 neutro carrega")
	if out.ok():
		check_eq(snapshot_text(out.session), snapshot_text(session), "estado idêntico após carregar")
		check_eq(out.session.scenario.planets.size(), 4, "arena reconstruída pela seed")


func test_elimination_keeps_match_until_one_remains() -> void:
	var session := _multi(5, 3, 0)
	var s := session.state
	s.get_planet(s.participants[1].home_planet_id).combat.core = 0
	s.get_planet(s.participants[1].home_planet_id).combat.shield = 0
	session.submit(cmd(session, GameCommand.PASS))  # fecha verificação no fim da rodada
	while s.round_number == 1 and not s.is_finished():
		session.submit(cmd(session, GameCommand.PASS))
	check(s.participants[1].is_eliminated, "eliminado")
	check(not s.is_finished(), "partida segue com dois ativos")
	# O eliminado sai da ordem de turnos.
	for i in 4:
		check(s.active_participant() != s.participants[1], "eliminado não joga")
		session.submit(cmd(session, GameCommand.PASS))
	# Rendição do penúltimo encerra.
	var actor := s.active_participant()
	session.submit(cmd(session, GameCommand.SURRENDER))
	check(s.is_finished(), "último ativo vence")
	check(s.result.winner_participant_id != actor.entity_id, "quem se rendeu não vence")


func test_round_limit_tiebreak_with_many() -> void:
	var session := _multi(9, 3, 0)
	var s := session.state
	s.round_number = session.max_rounds()
	s.get_planet(s.participants[0].home_planet_id).combat.core = 120
	s.get_planet(s.participants[1].home_planet_id).combat.core = 150
	s.get_planet(s.participants[2].home_planet_id).combat.core = 90
	for i in 3:
		session.submit(cmd(session, GameCommand.PASS))
	check(s.is_finished(), "encerrou no limite")
	check_eq(s.result.winner_participant_id, s.participants[1].entity_id, "maior núcleo vence entre três")


func test_diplomacy_disabled_with_many() -> void:
	var session := _multi(3, 3, 0)
	var r := session.submit(cmd(session, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	check_eq(r.error_code, &"ERR_REQUIREMENT_NOT_MET", "trégua bilateral só no duelo")
	check(SimpleAI.decide_free(session, session.state.active_participant().entity_id).is_empty(), "IA não propõe")


func test_ai_free_for_all_runs_without_rejections() -> void:
	var session := _multi(21, 4, 1)
	run_ai_turns(session, 24)
	var s := session.state
	check(s.round_number >= 5 or s.is_finished(), "partida avançou")
	var targets := {}
	for e in s.event_log:
		if e.event_type == &"projectile.impact_resolved" and s.owner_participant_of_planet(e.target_entity_id) != null:
			targets[e.target_entity_id] = true
	check(targets.size() >= 2, "a IA atinge mais de um planeta (%d)" % targets.size())


# ---------------------------------------------------------------- Combate livre

func _free(seed: int = 4, participants: int = 2, archetypes: Dictionary = BOTH_ARMED) -> MatchSession:
	var opts := {"mode_id": "mode.free_combat"}
	if participants != 2:
		opts["participants"] = participants
	return new_session(seed, archetypes, &"scenario.duel.two_planets", opts)


func test_free_combat_starts_with_natural_progression() -> void:
	var session := _free(4, 2, {0: &"faction.archetype.industrial", 1: &"faction.archetype.belligerent"})
	var s := session.state
	for part in s.participants:
		check(s.weapons_of_planet(part.home_planet_id).size() <= 1, "no máximo a arma inicial do arquétipo (%s)" % part.entity_id)
	var w := s.weapons_of_planet(s.participants[1].home_planet_id)[0]
	check_eq(session.available_ammo(w.entity_id).size(), 1, "só a munição padrão sem pesquisa")
	check_eq(session.max_rounds(), MatchModeDefinition.UNLIMITED_ROUNDS, "sem limite de rodadas")


func test_free_combat_fire_costs_nothing() -> void:
	var session := _free()
	var s := session.state
	var planet := s.home_planet(s.active_participant().entity_id)
	var before := planet.wallet.balances.duplicate()
	var payload := fire_payload(session, 0.5, 0.7)
	# Munição especial pesquisada: também sai sem custo.
	planet.research.completed.append(&"technology.industry.precision_metallurgy_1")
	payload["ammo_id"] = "ammo.kinetic.piercing"
	var w := s.get_weapon(StringName(payload["weapon_instance_id"]))
	if not catalog.weapon(w.definition_id).ammo_ids.has("ammo.kinetic.piercing"):
		payload.erase("ammo_id")
	var r := session.submit(cmd(session, GameCommand.FIRE, payload))
	check(r.accepted, "disparo aceito: %s" % r.error_code)
	for rid in before:
		check(int(planet.wallet.get_balance(rid)) >= int(before[rid]), "não gastou %s" % rid)


func test_free_combat_ai_match_with_three() -> void:
	var session := _free(13, 3, FOUR)
	run_ai_turns(session, 30)
	var fired := 0
	for e in session.state.event_log:
		if e.event_type == &"projectile.spawned":
			fired += 1
	check(fired >= 10, "IA dispara livremente (%d)" % fired)


func test_large_custom_arena_with_ten_ais() -> void:
	check_eq(ScenarioDefinition.MAX_PARTICIPANTS, 11, "jogador + 10 IAs")
	var base := catalog.scenario(&"scenario.arena.procedural")
	for cfg in [[11, 5], [11, 0], [8, 8], [6, 10]]:
		var a := ArenaGenerator.generate(catalog, base, 900 + cfg[0] * 10 + cfg[1], cfg[0], cfg[1])
		check_eq(a.planets.size(), cfg[0] + cfg[1], "planetas (%d+%d)" % cfg)
		var vr := ArenaGenerator.validate(catalog, a)
		check(vr.is_valid(), "arena grande válida (%d+%d): %s" % [cfg[0], cfg[1], vr.describe()])
		var vr2 := ValidationResult.new()
		a.validate_definition(vr2, catalog)
		check(vr2.is_valid(), "cenário grande válido: %s" % vr2.describe())
	var session := _multi(91, 11, 5)
	check_eq(session.state.participants.size(), 11, "11 participantes na partida")
	check_eq(session.state.planets.size(), 16, "16 planetas")
	var names := {}
	for p in session.state.planets:
		names[p.definition_id] = true
	check(names.size() >= 10, "variedade de planetas: %d tipos" % names.size())
