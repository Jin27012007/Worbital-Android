class_name ScenarioBuilder
extends RefCounted
## Monta a partida inicial a partir do cenário e da seed. A seed reconstrói somente o estado inicial.


static func build(catalog: ContentCatalog, scenario_id: StringName, root_seed: int) -> MatchState:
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
		}

		var faction := FactionState.new()
		faction.entity_id = s.allocate_entity_id()
		faction.definition_id = setup.faction_archetype_id
		planet.owner_faction_id = faction.entity_id

		var part := ParticipantState.new()
		part.entity_id = s.allocate_entity_id()
		part.participant_kind = setup.participant_kind
		part.faction_id = faction.entity_id
		part.home_planet_id = planet.entity_id
		part.turn_order_index = order
		part.ai_profile_id = setup.ai_profile_id
		faction.participant_id = part.entity_id

		var weapon := WeaponState.new()
		weapon.entity_id = s.allocate_entity_id()
		weapon.definition_id = scenario.weapon_definition_id
		weapon.planet_id = planet.entity_id

		s.planets.append(planet)
		s.orbits.append(orbit)
		s.factions.append(faction)
		s.participants.append(part)
		s.weapons.append(weapon)
		system.body_ids.append(planet.entity_id)
		order += 1
	s.rng_states["scenario_layout"] = rng.state
	s.phase = MatchState.Phase.AWAITING_COMMAND
	return s
