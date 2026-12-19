class_name MatchStateValidator
extends RefCounted
## Invariantes do estado autoritativo (estrutural, numérica, referencial, relacional, semântica).


static func validate(s: MatchState, catalog: ContentCatalog) -> ValidationResult:
	var r := ValidationResult.new()
	var ids := {}
	var add_id := func(id: StringName, path: String) -> void:
		if not r.check_id(id, path):
			return
		if ids.has(id):
			r.add_error(&"ERR_DUPLICATE_ID", path, String(id))
		ids[id] = true

	var scenario := catalog.scenario(s.scenario_id)
	if scenario == null:
		r.add_error(&"ERR_BROKEN_REFERENCE", "match.scenario_id", s.scenario_id)
		return r
	if catalog.mode(s.mode_id) == null:
		r.add_error(&"ERR_BROKEN_REFERENCE", "match.mode_id", s.mode_id)
	for oid in s.objectives_done:
		if catalog.objective(StringName(oid)) == null or s.get_participant(StringName(s.objectives_done[oid])) == null:
			r.add_error(&"ERR_BROKEN_REFERENCE", "match.objectives_done", oid)
	if s.turn_physics_ticks <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", "match.turn_physics_ticks")
	if s.simulation_tick < 0 or s.round_number < 1 or s.turn_number < 1 or s.state_revision < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", "match.clock")
	if s.phase != MatchState.Phase.AWAITING_COMMAND and s.phase != MatchState.Phase.MATCH_FINISHED:
		r.add_error(&"ERR_UNSAFE_PHASE", "match.phase", String(MatchState.phase_name(s.phase)))
	if (s.phase == MatchState.Phase.MATCH_FINISHED) != (s.result != null):
		r.add_error(&"ERR_INCONSISTENT_RESULT", "match.result")

	add_id.call(s.system.entity_id, "system.entity_id")
	add_id.call(s.star.entity_id, "star.entity_id")
	if not catalog.has_definition_of(s.star.definition_id, StarDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", "star.definition_id", s.star.definition_id)
	r.check_positive(s.star.mass_um, "star.mass_um")
	r.check_positive(s.star.radius_uw, "star.radius_uw")
	r.check_vector(s.star.position_uw, "star.position_uw")
	if s.star.integrity < 0 or s.star.integrity > StarState.INTEGRITY_MAX:
		r.add_error(&"ERR_OUT_OF_RANGE", "star.integrity")
	if s.star.is_black_hole() and s.star.integrity > 0:
		r.add_error(&"ERR_OUT_OF_RANGE", "star.collapsed_tick")
	if s.system.star_id != s.star.entity_id:
		r.add_error(&"ERR_BROKEN_REFERENCE", "system.star_id")

	var orbit_by_id := {}
	for i in s.orbits.size():
		var o := s.orbits[i]
		var path := "orbits[%d]" % i
		add_id.call(o.entity_id, path + ".entity_id")
		orbit_by_id[o.entity_id] = o
		if o.orbit_model != OrbitState.MODEL_CIRCULAR and o.orbit_model != OrbitState.MODEL_INCURSION:
			r.add_error(&"ERR_UNKNOWN_ENUM", path + ".orbit_model")
		if o.parent_body_id == o.orbiter_body_id:
			r.add_error(&"ERR_ORBIT_CYCLE", path)
		# Hierarquia: estrela -> planetas/corpos; planetas -> luas (sem ciclos, profundidade ≤ 2).
		if o.parent_body_id != s.star.entity_id:
			var parent_planet := s.get_planet(o.parent_body_id)
			if parent_planet == null or s.get_minor_body(o.orbiter_body_id) == null:
				r.add_error(&"ERR_BROKEN_REFERENCE", path + ".parent_body_id")
		r.check_positive(o.semi_major_axis_uw, path + ".semi_major_axis_uw")
		r.check_range(o.eccentricity, 0.0, 0.0, path + ".eccentricity")
		r.check_finite(o.mean_anomaly_at_epoch_rad, path + ".mean_anomaly_at_epoch_rad")
		if o.period_ticks <= 0:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".period_ticks")
		if o.epoch_tick < 0:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".epoch_tick")
		if o.decay_t0 >= 0 and (o.decay_ticks <= 0 or not s.star.is_black_hole() or o.parent_body_id != s.star.entity_id):
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".decay_ticks")

	var planet_ids := {}
	for i in s.planets.size():
		var p := s.planets[i]
		var path := "planets[%d]" % i
		add_id.call(p.entity_id, path + ".entity_id")
		planet_ids[p.entity_id] = p
		if not catalog.has_definition_of(p.definition_id, PlanetDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".definition_id", p.definition_id)
		if not orbit_by_id.has(p.orbit_id) or (orbit_by_id[p.orbit_id] as OrbitState).orbiter_body_id != p.entity_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".orbit_id")
		if not p.is_neutral() and s.get_faction(p.owner_faction_id) == null:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".owner_faction_id")
		r.check_positive(p.mass_um, path + ".mass_um")
		r.check_positive(p.radius_uw, path + ".radius_uw")
		var c := p.combat
		if c.core_max <= 0 or c.core < 0 or c.core > c.core_max:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".combat.core")
		if c.shield_max < 0 or c.shield < 0 or c.shield > c.shield_max:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".combat.shield")
		add_id.call(p.wallet.entity_id, path + ".wallet.entity_id")
		if p.wallet.holder_entity_id != p.entity_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".wallet.holder_entity_id")
		for res_id in p.wallet.balances:
			if not catalog.has_definition_of(res_id, ResourceDefinition):
				r.add_error(&"ERR_BROKEN_REFERENCE", path + ".wallet.balances", res_id)
			var bal: int = p.wallet.balances[res_id]
			if bal < 0 or bal > p.wallet.capacity:
				r.add_error(&"ERR_OUT_OF_RANGE", path + ".wallet.balances." + String(res_id))
		if p.craters.size() > 24:
			r.add_error(&"ERR_LIMIT_REACHED", path + ".craters")
		if p.structures.size() > p.build_slots:
			r.add_error(&"ERR_LIMIT_REACHED", path + ".structures")
		var slots := {}
		var archetype_id := s.archetype_id_of_planet(p.entity_id)
		for j in p.structures.size():
			var st := p.structures[j]
			add_id.call(st.entity_id, "%s.structures[%d]" % [path, j])
			if not catalog.has_definition_of(st.definition_id, StructureDefinition):
				r.add_error(&"ERR_BROKEN_REFERENCE", "%s.structures[%d].definition_id" % [path, j])
			if st.planet_id != p.entity_id or st.slot_index < 0 or st.slot_index >= p.build_slots or slots.has(st.slot_index):
				r.add_error(&"ERR_RELATION", "%s.structures[%d]" % [path, j])
			slots[st.slot_index] = true
			if st.integrity_max <= 0 or st.integrity < 0 or st.integrity > st.integrity_max or st.complete_round < 0:
				r.add_error(&"ERR_OUT_OF_RANGE", "%s.structures[%d].integrity" % [path, j])
			var sdef := catalog.structure(st.definition_id)
			if sdef != null:
				if sdef.max_per_planet > 0 and p.count_structure(sdef.definition_id) > sdef.max_per_planet:
					r.add_error(&"ERR_LIMIT_REACHED", "%s.structures[%d]" % [path, j])
				if not String(sdef.exclusive_archetype_id).is_empty() and sdef.exclusive_archetype_id != archetype_id:
					r.add_error(&"ERR_RELATION", "%s.structures[%d].exclusive" % [path, j])
		if c.intercept_charges < 0:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".combat.intercept_charges")
		var rs := p.research
		if not String(rs.active_technology_id).is_empty() and not catalog.has_definition_of(rs.active_technology_id, TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".research.active_technology_id")
		for t in rs.completed:
			if not catalog.has_definition_of(t, TechnologyDefinition):
				r.add_error(&"ERR_BROKEN_REFERENCE", path + ".research.completed", t)

	var participant_ids := {}
	var orders := {}
	for i in s.participants.size():
		var part := s.participants[i]
		var path := "participants[%d]" % i
		add_id.call(part.entity_id, path + ".entity_id")
		participant_ids[part.entity_id] = true
		if not [ParticipantState.KIND_HUMAN, ParticipantState.KIND_LOCAL_AI].has(part.participant_kind):
			r.add_error(&"ERR_UNKNOWN_ENUM", path + ".participant_kind")
		if not planet_ids.has(part.home_planet_id):
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".home_planet_id")
		var f := s.get_faction(part.faction_id)
		if f == null or f.participant_id != part.entity_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".faction_id")
		if part.is_ai() and not catalog.has_definition_of(part.ai_profile_id, AIProfileDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".ai_profile_id")
		if orders.has(part.turn_order_index):
			r.add_error(&"ERR_DUPLICATE_TURN_ORDER", path)
		orders[part.turn_order_index] = true
	if s.active_participant_index < 0 or s.active_participant_index >= s.participants.size():
		r.add_error(&"ERR_OUT_OF_RANGE", "match.active_participant_index")
	for i in s.factions.size():
		var f := s.factions[i]
		add_id.call(f.entity_id, "factions[%d].entity_id" % i)
		if not catalog.has_definition_of(f.definition_id, FactionArchetype):
			r.add_error(&"ERR_BROKEN_REFERENCE", "factions[%d].definition_id" % i)
	for i in s.weapons.size():
		var w := s.weapons[i]
		add_id.call(w.entity_id, "weapons[%d].entity_id" % i)
		if not catalog.has_definition_of(w.definition_id, WeaponDefinition) or not planet_ids.has(w.planet_id):
			r.add_error(&"ERR_BROKEN_REFERENCE", "weapons[%d]" % i)
			continue
		var host := (planet_ids[w.planet_id] as PlanetState).get_structure(w.structure_id)
		if host == null or not host.is_operational() or catalog.structure(host.definition_id).grants_weapon_id != w.definition_id:
			r.add_error(&"ERR_RELATION", "weapons[%d].structure_id" % i)
	for i in s.projectiles.size():
		var pr := s.projectiles[i]
		var path := "projectiles[%d]" % i
		add_id.call(pr.entity_id, path + ".entity_id")
		if not participant_ids.has(pr.owner_participant_id) or not planet_ids.has(pr.origin_planet_id):
			r.add_error(&"ERR_BROKEN_REFERENCE", path)
		if not catalog.has_definition_of(pr.weapon_definition_id, WeaponDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".weapon_definition_id")
		r.check_vector(pr.position_uw, path + ".position_uw")
		r.check_vector(pr.velocity_uw_s, path + ".velocity_uw_s")
		if pr.age_ticks < 0 or pr.age_ticks >= pr.lifetime_ticks or pr.damage <= 0:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".age_ticks")
	for i in s.dynamic_events.size():
		var e := s.dynamic_events[i]
		add_id.call(e.entity_id, "dynamic_events[%d].entity_id" % i)
		if not catalog.has_definition_of(e.definition_id, DynamicEventDefinition) or e.start_round > e.end_round or e.announced_round > e.start_round:
			r.add_error(&"ERR_BROKEN_REFERENCE", "dynamic_events[%d]" % i)
	for i in s.minor_bodies.size():
		var b := s.minor_bodies[i]
		var path := "minor_bodies[%d]" % i
		add_id.call(b.entity_id, path + ".entity_id")
		var bdef := catalog.minor_body(b.definition_id)
		if bdef == null or bdef.kind != b.kind:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".definition_id")
		if not orbit_by_id.has(b.orbit_id) or (orbit_by_id[b.orbit_id] as OrbitState).orbiter_body_id != b.entity_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".orbit_id")
		r.check_non_negative(b.mass_um, path + ".mass_um")
		r.check_positive(b.radius_uw, path + ".radius_uw")
		if b.is_claimed() and (not participant_ids.has(b.owner_participant_id) or b.outpost_integrity <= 0):
			r.add_error(&"ERR_RELATION", path + ".owner_participant_id")
		if not b.is_claimed() and b.control_streak != 0:
			r.add_error(&"ERR_RELATION", path + ".outpost")
	for i in s.ships.size():
		var sh := s.ships[i]
		var path := "ships[%d]" % i
		add_id.call(sh.entity_id, path + ".entity_id")
		if catalog.ship(sh.definition_id) == null or not participant_ids.has(sh.owner_participant_id) or not planet_ids.has(sh.origin_planet_id):
			r.add_error(&"ERR_BROKEN_REFERENCE", path)
		if s.get_planet(sh.target_body_id) == null and s.get_minor_body(sh.target_body_id) == null:
			r.add_error(&"ERR_BROKEN_REFERENCE", path + ".target_body_id")
		if sh.arrival_round <= sh.launch_round or sh.arrival_tick < sh.launch_tick:
			r.add_error(&"ERR_OUT_OF_RANGE", path + ".arrival")
		r.check_vector(sh.start_uw, path + ".start_uw")
		r.check_vector(sh.end_uw, path + ".end_uw")
	var d := s.diplomacy
	if not [DiplomacyState.RELATION_WAR, DiplomacyState.RELATION_TRUCE].has(d.relation):
		r.add_error(&"ERR_UNKNOWN_ENUM", "diplomacy.relation", d.relation)
	if d.has_pending() and not participant_ids.has(d.pending_from):
		r.add_error(&"ERR_BROKEN_REFERENCE", "diplomacy.pending_from")
	var serial_ok := true
	for id in ids:
		var t := String(id)
		if t.begins_with("ent_") and t.substr(4).to_int() >= s.next_entity_serial:
			serial_ok = false
	if not serial_ok:
		r.add_error(&"ERR_ID_ALLOCATOR", "match.next_entity_serial")
	var last_seq := 0
	for e in s.event_log:
		if e.sequence <= last_seq:
			r.add_error(&"ERR_EVENT_SEQUENCE", "match.event_log", str(e.sequence))
			break
		last_seq = e.sequence
	if last_seq >= s.next_event_sequence:
		r.add_error(&"ERR_EVENT_SEQUENCE", "match.next_event_sequence")
	return r
