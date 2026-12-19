class_name SnapshotCodec
extends RefCounted
## DTO de save: converte MatchState <-> Dictionary com schema explícito.

const SAVE_FORMAT_VERSION: int = 3
const SCHEMA_VERSION: int = 1


static func encode(state: MatchState, catalog: ContentCatalog) -> Dictionary:
	var planets := []
	for p in state.planets:
		planets.append(p.to_dict())
	var orbits := []
	for o in state.orbits:
		orbits.append(o.to_dict())
	var factions := []
	for f in state.factions:
		factions.append(f.to_dict())
	var parts := []
	for p in state.participants:
		parts.append(p.to_dict())
	var weapons := []
	for w in state.weapons:
		weapons.append(w.to_dict())
	var projs := []
	for p in state.projectiles:
		projs.append(p.to_dict())
	var dyn := []
	for e in state.dynamic_events:
		dyn.append(e.to_dict())
	var bodies := []
	for b in state.minor_bodies:
		bodies.append(b.to_dict())
	var ships := []
	for s in state.ships:
		ships.append(s.to_dict())
	var events := []
	for e in state.event_log:
		events.append(e.to_dict())
	var processed := {}
	for k in state.processed_commands:
		processed[String(k)] = (state.processed_commands[k] as Dictionary).duplicate()
	var order := []
	for k in state.processed_command_order:
		order.append(String(k))
	var rng := {}
	for k in state.rng_states:
		rng[String(k)] = str(state.rng_states[k])  # int de 64 bits como texto
	var out := {
		"save_format_version": SAVE_FORMAT_VERSION,
		"schema_version": SCHEMA_VERSION,
		"game_version": SimConstants.GAME_VERSION,
		"game_rules_version": SimConstants.GAME_RULES_VERSION,
		"simulation_version": SimConstants.SIMULATION_VERSION,
		"content_manifest_id": String(catalog.manifest_id),
		"content_manifest_hash": catalog.content_hash,
		"match": {
			"match_id": String(state.match_id), "scenario_id": String(state.scenario_id),
			"root_seed": str(state.root_seed), "rng_states": rng,
			"turn_physics_ticks": state.turn_physics_ticks, "physics_step_ticks": 1,
			"simulation_tick": state.simulation_tick, "round_number": state.round_number,
			"turn_number": state.turn_number, "phase": String(MatchState.phase_name(state.phase)),
			"active_participant_index": state.active_participant_index,
			"state_revision": state.state_revision, "next_event_sequence": state.next_event_sequence,
			"next_entity_serial": state.next_entity_serial,
			"system": state.system.to_dict(), "star": state.star.to_dict(),
			"planets": planets, "orbits": orbits, "factions": factions, "participants": parts,
			"weapons": weapons, "projectiles": projs, "event_log": events,
			"dynamic_events": dyn, "next_event_round": state.next_event_round,
			"minor_bodies": bodies, "ships": ships, "diplomacy": state.diplomacy.to_dict(),
			"mode_id": String(state.mode_id), "arena_seed": state.arena_seed, "ai_coalition": state.ai_coalition, "gravity_wells": state.gravity_wells.duplicate(true),
			"match_clock_ms": state.match_clock_ms, "clock_limit_ms": state.clock_limit_ms, "solar_fury_round": state.solar_fury_round,
			"objectives_done": state.objectives_done.duplicate(), "stats": state.stats.duplicate(true),
			"processed_commands": processed, "processed_command_order": order,
			"result": state.result.to_dict() if state.result != null else null,
		},
	}
	# Só com corpos errantes (Incursão ou fenda aleatória): saves dos outros modos não mudam.
	if not state.incursions.is_empty():
		out["match"]["incursions"] = state.incursions.duplicate(true)
	return out


## Decodifica para um MatchState novo (sessão temporária). Não valida invariantes.
static func decode(d: Dictionary, result: ValidationResult) -> MatchState:
	var m: Variant = d.get("match")
	if typeof(m) != TYPE_DICTIONARY:
		result.add_error(&"ERR_SAVE_MISSING_FIELD", "match")
		return null
	var md: Dictionary = m
	for key in ["match_id", "scenario_id", "root_seed", "simulation_tick", "round_number", "turn_number",
			"phase", "active_participant_index", "state_revision", "next_event_sequence", "next_entity_serial",
			"system", "star", "planets", "orbits", "factions", "participants", "weapons", "projectiles",
			"turn_physics_ticks", "event_log", "dynamic_events", "next_event_round", "minor_bodies", "ships",
			"diplomacy", "mode_id", "arena_seed", "objectives_done", "stats"]:
		if not md.has(key):
			result.add_error(&"ERR_SAVE_MISSING_FIELD", "match." + key)
	if not result.is_valid():
		return null
	var s := MatchState.new()
	s.match_id = StringName(md["match_id"])
	s.scenario_id = StringName(md["scenario_id"])
	s.root_seed = String(md["root_seed"]).to_int()
	for k in (md.get("rng_states", {}) as Dictionary):
		s.rng_states[k] = String(md["rng_states"][k]).to_int()
	s.turn_physics_ticks = int(md["turn_physics_ticks"])
	s.simulation_tick = int(md["simulation_tick"])
	s.round_number = int(md["round_number"])
	s.turn_number = int(md["turn_number"])
	var phase_i := MatchState.phase_from_name(String(md["phase"]))
	if phase_i < 0:
		result.add_error(&"ERR_UNKNOWN_ENUM", "match.phase", String(md["phase"]))
		return null
	s.phase = phase_i as MatchState.Phase
	s.active_participant_index = int(md["active_participant_index"])
	s.state_revision = int(md["state_revision"])
	s.next_event_sequence = int(md["next_event_sequence"])
	s.next_entity_serial = int(md["next_entity_serial"])
	s.system = StarSystemState.from_dict(md["system"])
	s.star = StarState.from_dict(md["star"])
	for x in md["planets"]:
		s.planets.append(PlanetState.from_dict(x))
	for x in md["orbits"]:
		s.orbits.append(OrbitState.from_dict(x))
	for x in md["factions"]:
		s.factions.append(FactionState.from_dict(x))
	for x in md["participants"]:
		s.participants.append(ParticipantState.from_dict(x))
	for x in md["weapons"]:
		s.weapons.append(WeaponState.from_dict(x))
	for x in md["projectiles"]:
		s.projectiles.append(ProjectileState.from_dict(x))
	for x in md["dynamic_events"]:
		s.dynamic_events.append(DynamicEventState.from_dict(x))
	s.next_event_round = int(md["next_event_round"])
	for x in md["minor_bodies"]:
		s.minor_bodies.append(MinorBodyState.from_dict(x))
	for x in md["ships"]:
		s.ships.append(ShipState.from_dict(x))
	s.diplomacy = DiplomacyState.from_dict(md["diplomacy"])
	s.mode_id = StringName(md["mode_id"])
	s.arena_seed = int(md["arena_seed"])
	s.ai_coalition = bool(md.get("ai_coalition", false))
	s.match_clock_ms = int(md.get("match_clock_ms", 0))
	s.clock_limit_ms = int(md.get("clock_limit_ms", MatchState.DEFAULT_CLOCK_LIMIT_MS))
	s.solar_fury_round = int(md.get("solar_fury_round", -1))
	# Saves antigos guardavam só o intruso principal em "incursion".
	var inc_list: Array = (md.get("incursions", []) as Array).duplicate(true)
	if inc_list.is_empty() and not (md.get("incursion", {}) as Dictionary).is_empty():
		inc_list = [(md["incursion"] as Dictionary).duplicate(true)]
	for inc: Dictionary in inc_list:
		for k in ["eta_tick", "end_round", "end_tick", "thrust_next_round", "spawn_round"]:
			if inc.has(k):
				inc[k] = int(inc[k])  # JSON devolve float
		for k in ["deflection_uw_s", "impact_frac", "rel_speed0"]:
			if inc.has(k):
				inc[k] = float(inc[k])
		if not inc.has("kind"):
			inc["kind"] = "main"
		s.incursions.append(inc)
	for w in md.get("gravity_wells", []) as Array:
		var wd: Dictionary = (w as Dictionary).duplicate(true)
		for k in ["start_round", "end_round"]:
			wd[k] = int(wd.get(k, 0))  # JSON devolve float
		wd["mass_um"] = float(wd.get("mass_um", 0.0))
		s.gravity_wells.append(wd)
	var od: Dictionary = md["objectives_done"]
	for k in od:
		s.objectives_done[String(k)] = String(od[k])
	var st: Dictionary = md["stats"]
	for k in st:
		var inner := {}
		for kk in (st[k] as Dictionary):
			inner[String(kk)] = int(st[k][kk])
		s.stats[String(k)] = inner
	for x in md["event_log"]:
		s.event_log.append(DomainEvent.from_dict(x))
	var processed: Dictionary = md.get("processed_commands", {})
	for k in processed:
		var v: Dictionary = processed[k]
		s.processed_commands[StringName(k)] = {"accepted": bool(v.get("accepted", false)),
			"error_code": String(v.get("error_code", "")), "state_revision": int(v.get("state_revision", 0))}
	for k in md.get("processed_command_order", []):
		s.processed_command_order.append(StringName(k))
	if md.get("result") != null:
		s.result = MatchResult.from_dict(md["result"])
	return s
