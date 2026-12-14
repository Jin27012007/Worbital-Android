class_name ScenarioBuilder
extends RefCounted
## Monta a partida inicial a partir do cenário, da seed e dos arquétipos escolhidos.
## A seed reconstrói somente o estado inicial. Armas não são automáticas: só existem
## se o arquétipo começar com uma estrutura de arma.


## `archetypes`: índice de ordem do participante (int) -> definition_id de FactionArchetype.
static func build(catalog: ContentCatalog, scenario_id: StringName, root_seed: int, archetypes: Dictionary = {}) -> MatchState:
	var scenario := catalog.scenario(scenario_id)
	assert(scenario != null, "cenário inexistente")
	var s := MatchState.new()
	s.match_id = StringName("match_%d" % root_seed)
	s.scenario_id = scenario_id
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
	star.temperature_k = star_def.base_temperature_k
	star.luminosity = star_def.base_luminosity
	star.position_uw = Vector2.ZERO
	s.star = star
	system.star_id = star.entity_id
	system.body_ids.append(star.entity_id)

	var order := 0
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
		part.faction_id = faction.entity_id
		part.home_planet_id = planet.entity_id
		part.turn_order_index = order
		part.ai_profile_id = setup.ai_profile_id
		faction.participant_id = part.entity_id

		s.planets.append(planet)
		s.orbits.append(orbit)
		s.factions.append(faction)
		s.participants.append(part)
		system.body_ids.append(planet.entity_id)

		var slot := 0
		for sid in catalog.faction(faction.definition_id).starting_structure_ids:
			install_structure(s, catalog, scenario, planet, catalog.structure(StringName(sid)), slot)
			slot += 1
		EconomyRules.recompute_derived(catalog, s, planet, scenario)
		planet.combat.shield = planet.combat.shield_max
		planet.combat.intercept_charges = EconomyRules.intercept_charges_for(catalog, planet)
		order += 1
	s.rng_states["scenario_layout"] = rng.state
	var events_rng := RandomNumberGenerator.new()
	events_rng.seed = hash("dynamic_events:%d" % root_seed)
	s.rng_states["events"] = events_rng.state
	s.next_event_round = scenario.event_first_round
	s.phase = MatchState.Phase.AWAITING_COMMAND
	return s


## Instala uma estrutura num slot livre (custo já pago ou concessão inicial). Estruturas de arma
## criam a instância de arma correspondente; atributos derivados são recalculados.
static func install_structure(s: MatchState, catalog: ContentCatalog, scenario: ScenarioDefinition,
		planet: PlanetState, sdef: StructureDefinition, slot: int) -> StructureState:
	var st := StructureState.new()
	st.entity_id = s.allocate_entity_id()
	st.definition_id = sdef.definition_id
	st.planet_id = planet.entity_id
	st.slot_index = slot
	st.built_at_tick = s.simulation_tick
	st.ability_ready_round = s.round_number + 1
	planet.structures.append(st)
	planet.structures.sort_custom(func(a, b): return a.slot_index < b.slot_index)
	if sdef.is_weapon():
		var w := WeaponState.new()
		w.entity_id = s.allocate_entity_id()
		w.definition_id = sdef.grants_weapon_id
		w.planet_id = planet.entity_id
		w.structure_id = st.entity_id
		w.ready_round = s.round_number
		s.weapons.append(w)
	if sdef.is_interceptor():
		planet.combat.intercept_charges += sdef.intercept_charges_per_round
	EconomyRules.recompute_derived(catalog, s, planet, scenario)
	return st
