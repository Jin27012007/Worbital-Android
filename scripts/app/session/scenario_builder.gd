class_name ScenarioBuilder
extends RefCounted
## Monta a partida inicial a partir do cenário, da seed e dos arquétipos escolhidos.
## A seed reconstrói somente o estado inicial. Armas não são automáticas: só existem
## se o arquétipo começar com uma estrutura de arma.


## `archetypes`: índice de ordem do participante (int) -> definition_id de FactionArchetype.
## `options`: mode_id, arena_seed, ai_profile_id, bonus_metal, bonus_crystal, bonus_techs (aplicados ao humano),
## participants (2–5, humano incluso) e neutral_planets: partida customizada, sempre em arena gerada.
## humans (1–2): multijogador local no mesmo aparelho (hotseat).
static func build(catalog: ContentCatalog, scenario_id: StringName, root_seed: int, archetypes: Dictionary = {},
		options: Dictionary = {}) -> MatchState:
	var arena_seed := int(options.get("arena_seed", -1))
	var n_participants := int(options.get("participants", 2))
	var n_neutrals := int(options.get("neutral_planets", 0))
	if (n_participants != 2 or n_neutrals != 0) and arena_seed < 0:
		arena_seed = root_seed  # customizar exige arena gerada (reproduzível pela seed)
	var scenario := ArenaGenerator.resolve(catalog, scenario_id, arena_seed, n_participants, n_neutrals)
	assert(scenario != null, "cenário inexistente")
	var s := MatchState.new()
	s.match_id = StringName("match_%d" % root_seed)
	s.scenario_id = scenario_id
	s.arena_seed = arena_seed
	s.mode_id = StringName(options.get("mode_id", "mode.duel.classic"))
	assert(catalog.mode(s.mode_id) != null, "modo inexistente")
	s.ai_coalition = catalog.mode(s.mode_id).ai_coalition
	s.clock_limit_ms = int(options.get("clock_limit_ms", MatchState.DEFAULT_CLOCK_LIMIT_MS))
	# Sobrevivência já tem relógio próprio (resistir N rodadas): fica fora da fúria solar.
	if catalog.mode(s.mode_id).victory_kind == MatchModeDefinition.VICTORY_SURVIVAL:
		s.clock_limit_ms = 0
	s.root_seed = root_seed
	s.turn_physics_ticks = scenario.turn_physics_ticks

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("scenario_layout:%d" % root_seed)

	var system := StarSystemState.new()
	system.entity_id = s.allocate_entity_id()
	system.system_seed = root_seed
	s.system = system

	var star_def := catalog.star(scenario.star_definition_id)
	var star := StarState.new()
	star.entity_id = s.allocate_entity_id()
	star.definition_id = star_def.definition_id
	star.system_id = system.entity_id
	star.mass_um = star_def.base_mass_um
	star.radius_uw = star_def.base_radius_uw
	star.original_radius_uw = star_def.base_radius_uw
	star.temperature_k = star_def.base_temperature_k
	star.luminosity = star_def.base_luminosity
	star.position_uw = Vector2.ZERO
	s.star = star
	system.star_id = star.entity_id
	system.body_ids.append(star.entity_id)

	var order := 0
	var planet_ids: Array[StringName] = []
	for setup in scenario.planet_setups():
		var pdef := catalog.planet(setup.planet_definition_id)
		var planet := PlanetState.new()
		planet.entity_id = s.allocate_entity_id()
		planet.definition_id = pdef.definition_id
		planet.system_id = system.entity_id
		planet.mass_um = pdef.base_mass_um
		planet.radius_uw = pdef.base_radius_uw
		planet.build_slots = pdef.build_slots

		var orbit := OrbitState.new()
		orbit.entity_id = s.allocate_entity_id()
		orbit.parent_body_id = star.entity_id
		orbit.orbiter_body_id = planet.entity_id
		orbit.semi_major_axis_uw = setup.orbit_radius_uw
		orbit.period_ticks = setup.period_ticks
		orbit.mean_anomaly_at_epoch_rad = setup.initial_phase_rad + rng.randf_range(-1.0, 1.0) * scenario.initial_phase_jitter_rad
		orbit.epoch_tick = 0
		planet.orbit_id = orbit.entity_id

		planet.combat.core = scenario.core_max
		planet.combat.core_max = scenario.core_max
		planet.combat.shield = scenario.shield_max
		planet.combat.shield_max = scenario.shield_max
		planet.wallet.entity_id = s.allocate_entity_id()
		planet.wallet.holder_entity_id = planet.entity_id
		if setup.participant_kind == ScenarioDefinition.KIND_NEUTRAL:
			# Planeta neutro: sem dono, sem escudo e sem economia; obstáculo e fonte de gravidade.
			planet.combat.shield = 0
			planet.combat.shield_max = 0
			planet.wallet.capacity = scenario.storage_capacity
			s.planets.append(planet)
			planet_ids.append(planet.entity_id)
			s.orbits.append(orbit)
			system.body_ids.append(planet.entity_id)
			continue
		planet.wallet.capacity = scenario.storage_capacity
		planet.wallet.balances = {
			EconomyRules.ENERGY: scenario.starting_energy,
			EconomyRules.METAL: scenario.starting_metal,
			EconomyRules.SCIENCE: scenario.starting_science_data,
			EconomyRules.CRYSTAL: scenario.starting_crystal,
		}

		var faction := FactionState.new()
		faction.entity_id = s.allocate_entity_id()
		faction.definition_id = StringName(archetypes.get(order, setup.faction_archetype_id))
		assert(catalog.faction(faction.definition_id) != null, "arquétipo inexistente")
		planet.owner_faction_id = faction.entity_id

		var part := ParticipantState.new()
		part.entity_id = s.allocate_entity_id()
		part.participant_kind = setup.participant_kind
		# Multijogador local (hotseat): os primeiros `humans` participantes são pessoas no mesmo aparelho.
		if order > 0 and order < int(options.get("humans", 1)):
			part.participant_kind = ParticipantState.KIND_HUMAN
		part.faction_id = faction.entity_id
		part.home_planet_id = planet.entity_id
		part.turn_order_index = order
		var gov_names: Dictionary = options.get("government_names", {})
		if gov_names.has(order) and not part.is_ai():
			part.government_name = GovernmentNames.clean(String(gov_names[order]))
		part.ai_profile_id = setup.ai_profile_id
		if part.is_ai() and options.has("ai_profile_id"):
			part.ai_profile_id = StringName(options["ai_profile_id"])
		for cat in ScoreRules.CATEGORIES:
			part.score[cat] = 0
		faction.participant_id = part.entity_id

		s.planets.append(planet)
		planet_ids.append(planet.entity_id)
		s.orbits.append(orbit)
		s.factions.append(faction)
		s.participants.append(part)
		system.body_ids.append(planet.entity_id)

		var slot := 0
		for sid in catalog.faction(faction.definition_id).starting_structure_ids:
			install_structure(s, catalog, scenario, planet, catalog.structure(StringName(sid)), slot)
			slot += 1
		# Combate livre: arsenal completo (uma estrutura de cada arma, enquanto houver slot).
		if catalog.mode(s.mode_id).full_arsenal:
			# Arsenal completo: um slot extra por arma, para que o arsenal não tome os slots livres.
			var arsenal: Array[StructureDefinition] = []
			for sid in catalog.ids_of(StructureDefinition):
				var sdef := catalog.structure(sid)
				if sdef.is_weapon() and String(sdef.exclusive_archetype_id).is_empty() and not planet.has_structure(sid):
					arsenal.append(sdef)
			planet.build_slots += arsenal.size()
			for sdef in arsenal:
				var free := planet.free_slot_index()
				if free < 0:
					break
				install_structure(s, catalog, scenario, planet, sdef, free)
		# Consequências de campanha (somente para o lado humano, com limite).
		if not part.is_ai():
			planet.wallet.balances[EconomyRules.METAL] = int(planet.wallet.balances[EconomyRules.METAL]) + int(options.get("bonus_metal", 0))
			planet.wallet.balances[EconomyRules.CRYSTAL] = int(planet.wallet.balances[EconomyRules.CRYSTAL]) + int(options.get("bonus_crystal", 0))
			for tid in options.get("bonus_techs", []):
				if catalog.technology(StringName(tid)) != null and not planet.research.has_completed(StringName(tid)):
					planet.research.completed.append(StringName(tid))
		EconomyRules.recompute_derived(catalog, s, planet, scenario)
		planet.combat.shield = planet.combat.shield_max
		planet.combat.intercept_charges = EconomyRules.intercept_charges_for(catalog, planet)
		planet.combat.decoy_charges = EconomyRules.decoy_charges_for(catalog, planet)
		order += 1
	# Corpos menores: luas orbitam planetas; asteroides e planetoides orbitam a estrela.
	for bs in scenario.body_setups():
		var bdef := catalog.minor_body(bs.body_definition_id)
		var body := MinorBodyState.new()
		body.entity_id = s.allocate_entity_id()
		body.definition_id = bdef.definition_id
		body.kind = bdef.kind
		body.mass_um = bdef.base_mass_um
		body.radius_uw = bdef.base_radius_uw
		var orbit := OrbitState.new()
		orbit.entity_id = s.allocate_entity_id()
		var pi := bs.parent_planet_index()
		orbit.parent_body_id = planet_ids[pi] if pi >= 0 else star.entity_id
		orbit.orbiter_body_id = body.entity_id
		orbit.semi_major_axis_uw = bs.orbit_radius_uw
		orbit.period_ticks = bs.period_ticks
		orbit.mean_anomaly_at_epoch_rad = bs.initial_phase_rad
		body.orbit_id = orbit.entity_id
		s.minor_bodies.append(body)
		s.orbits.append(orbit)
		system.body_ids.append(body.entity_id)
	for planet in s.owned_planets():
		EconomyRules.recompute_derived(catalog, s, planet, scenario)
		planet.combat.shield = planet.combat.shield_max
	var mdef := catalog.mode(s.mode_id)
	if mdef.incursion_eta_rounds > 0:
		IncursionRules.setup(s, catalog, scenario, mdef.incursion_eta_rounds, mdef.incursion_escorts)
		var target := s.get_planet(IncursionRules.target_planet_id(s))
		for tid in mdef.target_starting_technology_ids:
			if target != null and not target.research.has_completed(StringName(tid)):
				target.research.completed.append(StringName(tid))
	s.rng_states["scenario_layout"] = rng.state
	var events_rng := RandomNumberGenerator.new()
	events_rng.seed = hash("dynamic_events:%d" % root_seed)
	s.rng_states["events"] = events_rng.state
	s.next_event_round = scenario.event_first_round
	s.phase = MatchState.Phase.AWAITING_COMMAND
	return s


## Instala uma estrutura num slot livre (custo já pago ou concessão inicial). Estruturas de arma
## criam a instância de arma correspondente; atributos derivados são recalculados.
## `build_rounds` > 0: a estrutura entra em obra e só opera após concluída (sem arma até lá).
static func install_structure(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition,
		planet: PlanetState, sdef: StructureDefinition, slot: int, build_rounds: int = 0) -> StructureState:
	var st := StructureState.new()
	st.entity_id = s.allocate_entity_id()
	st.definition_id = sdef.definition_id
	st.planet_id = planet.entity_id
	st.slot_index = slot
	st.built_at_tick = s.simulation_tick
	st.ability_ready_round = s.round_number + 1
	st.integrity_max = sdef.integrity
	# Em obra a estrutura é mais frágil (metade da integridade até concluir).
	@warning_ignore("integer_division")
	st.integrity = sdef.integrity if build_rounds <= 0 else maxi(1, sdef.integrity / 2)
	st.complete_round = 0 if build_rounds <= 0 else s.round_number + build_rounds
	planet.structures.append(st)
	planet.structures.sort_custom(func(a, b): return a.slot_index < b.slot_index)
	if st.is_complete():
		if sdef.is_weapon():
			create_weapon(s, planet, st, sdef)
		if sdef.is_interceptor():
			planet.combat.intercept_charges += sdef.intercept_charges_per_round
	EconomyRules.recompute_derived(catalog, s, planet, scenario)
	return st


static func create_weapon(s: MatchState, planet: PlanetState, st: StructureState, sdef: StructureDefinition) -> WeaponState:
	var w := WeaponState.new()
	w.entity_id = s.allocate_entity_id()
	w.definition_id = sdef.grants_weapon_id
	w.planet_id = planet.entity_id
	w.structure_id = st.entity_id
	w.ready_round = s.round_number
	s.weapons.append(w)
	return w
