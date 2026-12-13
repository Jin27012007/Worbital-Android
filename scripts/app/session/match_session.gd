class_name MatchSession
extends RefCounted
## Application Layer: Turn Manager, validação de comandos, transações atômicas,
## avanço de tempo, fechamento de rodada e verificação de encerramento.
## Segue a ordem normativa de CONTRATOS_OPERACIONAIS.md §4 e §5.

const MAX_REMEMBERED_COMMANDS: int = 64

var state: MatchState
var catalog: ContentCatalog
var scenario: ScenarioDefinition
var simulator: ProjectileSimulator
var _new_events: Array[DomainEvent] = []
var _playback: TurnPlayback = null


func _init(p_state: MatchState, p_catalog: ContentCatalog) -> void:
	state = p_state
	catalog = p_catalog
	scenario = catalog.scenario(state.scenario_id)
	simulator = ProjectileSimulator.from_match(state, scenario.gravitational_constant, scenario.region_radius_uw)


static func new_match(p_catalog: ContentCatalog, scenario_id: StringName, root_seed: int) -> MatchSession:
	var session := MatchSession.new(ScenarioBuilder.build(p_catalog, scenario_id, root_seed), p_catalog)
	session._begin()
	return session


func _begin() -> void:
	_new_events.clear()
	_emit(&"match.started", &"", &"", {"scenario_id": String(state.scenario_id), "seed": state.root_seed})
	_emit(&"turn.started", state.active_participant().entity_id, &"", {"round": state.round_number})
	state.state_revision += 1
	_new_events.clear()


# ---------------------------------------------------------------- Consultas

## Prévia de mira dentro do horizonte do cenário (a mesma informação para jogador e IA).
## `full_flight` simula até o fim do voo: uso de testes/diagnóstico, não da interface nem da IA.
func preview_fire(planet_id: StringName, angle_rad: float, power: float, target_body_id: StringName = &"", full_flight: bool = false) -> TrajectoryResult:
	var weapon_state := state.weapon_of_planet(planet_id)
	if weapon_state == null:
		return null
	var proj := _make_projectile(planet_id, catalog.weapon(weapon_state.definition_id), angle_rad, power, &"", &"preview")
	var horizon := 0 if full_flight else scenario.preview_horizon_ticks
	return simulator.simulate(proj, state.simulation_tick, target_body_id, 2, horizon)


func fire_costs(planet_id: StringName) -> Dictionary:
	var w := state.weapon_of_planet(planet_id)
	return EconomyRules.weapon_costs(catalog.weapon(w.definition_id)) if w != null else {}


func body_position(body_id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	var i := simulator.body_index(body_id)
	return simulator.body_position(i, tick, frac) if i >= 0 else Vector2.ZERO


func is_safe_save_point() -> bool:
	return state.phase == MatchState.Phase.AWAITING_COMMAND or state.phase == MatchState.Phase.MATCH_FINISHED


## Valida sem executar (mesmo validador do commit). Retorna "" quando válido.
func check_command(cmd: GameCommand) -> StringName:
	var structural := _validate_structural(cmd)
	if structural != &"":
		return structural
	var operational := _validate_operational(cmd)
	if operational != &"":
		return operational
	return _validate_domain(cmd)


# ---------------------------------------------------------------- Comandos

func submit(cmd: GameCommand) -> CommandResult:
	if cmd != null and state.processed_commands.has(cmd.command_id):
		var prev: Dictionary = state.processed_commands[cmd.command_id]
		var dup := CommandResult.new()
		dup.command_id = cmd.command_id
		dup.accepted = bool(prev["accepted"])
		dup.error_code = StringName(prev["error_code"])
		dup.state_revision = int(prev["state_revision"])
		dup.duplicate_of_processed = true
		return dup
	if cmd == null:
		return CommandResult.rejected(&"", &"ERR_INVALID_PAYLOAD", "comando nulo", state.state_revision)
	var code := check_command(cmd)
	if code != &"":
		return CommandResult.rejected(cmd.command_id, code, "", state.state_revision)

	# COMMITTING_ACTION
	_new_events.clear()
	_playback = TurnPlayback.new()
	state.phase = MatchState.Phase.COMMITTING_ACTION
	var actor := state.active_participant()
	_apply(cmd)
	_emit(&"turn.action_committed", actor.entity_id, &"", {"command_id": String(cmd.command_id), "command_type": String(cmd.command_type)})
	state.state_revision += 1

	var result := CommandResult.new()
	result.accepted = true
	result.command_id = cmd.command_id
	_remember(cmd.command_id, result)

	# ADVANCING_TIME + RESOLVING_STEP_EVENTS + CHECKING_TERMINATION
	_advance_turn_time()
	state.state_revision += 1

	if not state.is_finished():
		_end_turn()

	state.phase = MatchState.Phase.MATCH_FINISHED if state.is_finished() else MatchState.Phase.AWAITING_COMMAND
	result.state_revision = state.state_revision
	result.events = _new_events.duplicate()
	result.playback = _playback
	state.processed_commands[cmd.command_id]["state_revision"] = state.state_revision
	_new_events.clear()
	return result


func _remember(id: StringName, result: CommandResult) -> void:
	state.processed_commands[id] = result.summary()
	state.processed_command_order.append(id)
	while state.processed_command_order.size() > MAX_REMEMBERED_COMMANDS:
		state.processed_commands.erase(state.processed_command_order.pop_front())


func _validate_structural(cmd: GameCommand) -> StringName:
	if cmd.schema_version != SimConstants.COMMAND_SCHEMA_VERSION:
		return &"ERR_INVALID_PAYLOAD"
	if String(cmd.command_id).is_empty() or String(cmd.issuer_id).is_empty():
		return &"ERR_INVALID_PAYLOAD"
	if not GameCommand.KNOWN_TYPES.has(cmd.command_type):
		return &"ERR_INVALID_PAYLOAD"
	var required := {}
	match cmd.command_type:
		GameCommand.FIRE:
			required = {"weapon_instance_id": TYPE_STRING, "origin_entity_id": TYPE_STRING, "angle_rad": TYPE_FLOAT, "power": TYPE_FLOAT}
		GameCommand.REPAIR:
			required = {"planet_id": TYPE_STRING}
		GameCommand.BUILD:
			required = {"planet_id": TYPE_STRING, "structure_definition_id": TYPE_STRING, "slot_id": TYPE_INT}
		GameCommand.RESEARCH:
			required = {"planet_id": TYPE_STRING, "technology_id": TYPE_STRING}
	for key in cmd.payload:
		if not required.has(key) and key != "target_hint_id":
			return &"ERR_INVALID_PAYLOAD"
	for key in required:
		if not cmd.payload.has(key):
			return &"ERR_INVALID_PAYLOAD"
		var t := typeof(cmd.payload[key])
		var want: int = required[key]
		if want == TYPE_STRING and t != TYPE_STRING and t != TYPE_STRING_NAME:
			return &"ERR_INVALID_PAYLOAD"
		if want == TYPE_FLOAT and t != TYPE_FLOAT and t != TYPE_INT:
			return &"ERR_INVALID_PAYLOAD"
		if want == TYPE_INT and t != TYPE_INT:
			return &"ERR_INVALID_PAYLOAD"
	return &""


func _validate_operational(cmd: GameCommand) -> StringName:
	if state.is_finished():
		return &"ERR_MATCH_FINISHED"
	if cmd.match_id != state.match_id:
		return &"ERR_MATCH_NOT_ACTIVE"
	if state.phase != MatchState.Phase.AWAITING_COMMAND:
		return &"ERR_WRONG_PHASE"
	if cmd.issuer_id != state.active_participant().entity_id:
		return &"ERR_NOT_ACTIVE_PARTICIPANT"
	if cmd.expected_state_revision != state.state_revision or cmd.turn_number != state.turn_number:
		return &"ERR_STALE_STATE"
	return &""


func _validate_domain(cmd: GameCommand) -> StringName:
	var actor := state.active_participant()
	var p := cmd.payload
	match cmd.command_type:
		GameCommand.PASS:
			return &""
		GameCommand.FIRE:
			var weapon := state.get_weapon(StringName(p["weapon_instance_id"]))
			if weapon == null or state.get_planet(StringName(p["origin_entity_id"])) == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if weapon.planet_id != StringName(p["origin_entity_id"]) or weapon.planet_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			var angle := float(p["angle_rad"])
			var power := float(p["power"])
			if is_nan(angle) or is_inf(angle) or is_nan(power) or is_inf(power) or power < 0.0 or power > 1.0:
				return &"ERR_INVALID_PAYLOAD"
			var wdef := catalog.weapon(weapon.definition_id)
			if state.active_projectiles_of(actor.entity_id) >= wdef.max_active_projectiles_per_owner:
				return &"ERR_LIMIT_REACHED"
			if not state.get_planet(weapon.planet_id).wallet.can_afford(EconomyRules.weapon_costs(wdef)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
		GameCommand.REPAIR:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			if planet.combat.core <= 0 or planet.combat.core >= planet.combat.core_max:
				return &"ERR_REQUIREMENT_NOT_MET"
			if state.round_number < planet.combat.repair_ready_round:
				return &"ERR_COOLDOWN"
			if not planet.wallet.can_afford(CombatRules.repair_costs(scenario)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
		GameCommand.BUILD:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			var sdef := catalog.structure(StringName(p["structure_definition_id"]))
			if sdef == null:
				return &"ERR_ENTITY_NOT_FOUND"
			var slot: int = p["slot_id"]
			if slot < 0 or slot >= planet.build_slots:
				return &"ERR_INVALID_PAYLOAD"
			for s in planet.structures:
				if s.slot_index == slot:
					return &"ERR_LIMIT_REACHED"
			if not planet.wallet.can_afford(EconomyRules.structure_costs(sdef)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
		GameCommand.RESEARCH:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			var tech := catalog.technology(StringName(p["technology_id"]))
			if tech == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.research.has_completed(tech.definition_id):
				return &"ERR_REQUIREMENT_NOT_MET"
			if not String(planet.research.active_technology_id).is_empty():
				return &"ERR_LIMIT_REACHED"
			if not String(tech.required_structure_id).is_empty() and not planet.has_structure(tech.required_structure_id):
				return &"ERR_REQUIREMENT_NOT_MET"
			for pre in tech.prerequisites:
				if not planet.research.has_completed(StringName(pre)):
					return &"ERR_REQUIREMENT_NOT_MET"
			if not planet.wallet.can_afford({EconomyRules.ENERGY: tech.energy_start_cost}):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
	return &"ERR_INVALID_PAYLOAD"


func _apply(cmd: GameCommand) -> void:
	var actor := state.active_participant()
	var p := cmd.payload
	match cmd.command_type:
		GameCommand.PASS:
			_emit(&"turn.passed", actor.entity_id, &"", {})
		GameCommand.FIRE:
			var weapon := state.get_weapon(StringName(p["weapon_instance_id"]))
			var wdef := catalog.weapon(weapon.definition_id)
			var planet := state.get_planet(weapon.planet_id)
			planet.wallet.debit(EconomyRules.weapon_costs(wdef))
			var proj := _make_projectile(planet.entity_id, wdef, float(p["angle_rad"]), float(p["power"]),
					actor.entity_id, state.allocate_entity_id())
			state.projectiles.append(proj)
			_emit(&"projectile.spawned", planet.entity_id, proj.entity_id, {
				"angle_rad": float(p["angle_rad"]), "power": float(p["power"]), "damage": proj.damage,
				"position_uw": CanonicalJson.vec_to_array(proj.position_uw),
				"velocity_uw_s": CanonicalJson.vec_to_array(proj.velocity_uw_s)})
		GameCommand.REPAIR:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var amount := CombatRules.repair_amount(planet.combat, scenario)
			planet.wallet.debit(CombatRules.repair_costs(scenario))
			planet.combat.core += amount
			planet.combat.repair_ready_round = state.round_number + scenario.repair_cooldown_rounds
			_emit(&"planet.core_repaired", actor.entity_id, planet.entity_id, {"amount": amount, "core": planet.combat.core})
		GameCommand.BUILD:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var sdef := catalog.structure(StringName(p["structure_definition_id"]))
			planet.wallet.debit(EconomyRules.structure_costs(sdef))
			var st := StructureState.new()
			st.entity_id = state.allocate_entity_id()
			st.definition_id = sdef.definition_id
			st.planet_id = planet.entity_id
			st.slot_index = int(p["slot_id"])
			st.built_at_tick = state.simulation_tick
			planet.structures.append(st)
			planet.structures.sort_custom(func(a, b): return a.slot_index < b.slot_index)
			_emit(&"construction.completed", planet.entity_id, st.entity_id, {"definition_id": String(sdef.definition_id), "slot_id": st.slot_index})
		GameCommand.RESEARCH:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var tech := catalog.technology(StringName(p["technology_id"]))
			planet.wallet.debit({EconomyRules.ENERGY: tech.energy_start_cost})
			planet.research.active_technology_id = tech.definition_id
			planet.research.progress = 0
			_emit(&"research.started", planet.entity_id, &"", {"technology_id": String(tech.definition_id)})


func _make_projectile(planet_id: StringName, wdef: WeaponDefinition, angle_rad: float, power: float,
		owner: StringName, id: StringName) -> ProjectileState:
	var planet := state.get_planet(planet_id)
	var dir := Vector2(cos(angle_rad), sin(angle_rad))
	var proj := ProjectileState.new()
	proj.entity_id = id
	proj.owner_participant_id = owner
	proj.origin_planet_id = planet_id
	proj.weapon_definition_id = wdef.definition_id
	proj.position_uw = state.planet_position(planet_id, state.simulation_tick) + dir * (planet.radius_uw + wdef.spawn_offset_uw)
	proj.velocity_uw_s = state.planet_velocity(planet_id, state.simulation_tick) + dir * wdef.speed_for_power(power)
	proj.spawn_tick = state.simulation_tick
	proj.lifetime_ticks = wdef.projectile_lifetime_ticks
	proj.damage = CombatRules.projectile_damage(wdef, planet.research, catalog)
	return proj


# ---------------------------------------------------------------- Tempo

func _advance_turn_time() -> void:
	state.phase = MatchState.Phase.ADVANCING_TIME
	_playback.start_tick = state.simulation_tick
	_capture_frame()
	for _i in state.turn_physics_ticks:
		var tick := state.simulation_tick
		state.projectiles.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
		var hits := []  # lote do passo
		var removed := []
		for proj in state.projectiles:
			var outcome := simulator.step(proj, tick)
			match outcome:
				ProjectileSimulator.Step.HIT:
					hits.append({"projectile": proj, "body": simulator.body_ids[simulator.hit_body_index],
						"fraction": simulator.hit_fraction, "position": simulator.hit_position})
				ProjectileSimulator.Step.OUT_OF_BOUNDS:
					removed.append(proj)
					_emit(&"projectile.out_of_bounds", proj.owner_participant_id, proj.entity_id, {}, tick, 1.0)
				ProjectileSimulator.Step.EXPIRED:
					removed.append(proj)
					_emit(&"projectile.expired", proj.owner_participant_id, proj.entity_id, {}, tick, 1.0)
		state.phase = MatchState.Phase.RESOLVING_STEP_EVENTS
		for h in hits:
			_resolve_impact(h, tick)
			removed.append(h["projectile"])
		for r in removed:
			state.projectiles.erase(r)
		state.simulation_tick += 1
		if (state.simulation_tick - _playback.start_tick) % _playback.sample_every == 0:
			_capture_frame()
		if not hits.is_empty():
			state.phase = MatchState.Phase.CHECKING_TERMINATION
			_check_core_termination()
			if state.is_finished():
				break
		state.phase = MatchState.Phase.ADVANCING_TIME
	_capture_frame()
	_playback.end_tick = state.simulation_tick


func _resolve_impact(hit: Dictionary, tick: int) -> void:
	var proj: ProjectileState = hit["projectile"]
	var body_id: StringName = hit["body"]
	var planet := state.get_planet(body_id)
	var payload := {"body_id": String(body_id), "position_uw": CanonicalJson.vec_to_array(hit["position"]), "damage": 0}
	var dealt := 0
	if planet != null:
		var res := CombatRules.apply_damage(planet.combat, proj.damage, state.round_number)
		dealt = int(res["shield"]) + int(res["core"])
		payload["damage"] = dealt
		payload["shield_damage"] = res["shield"]
		payload["core_damage"] = res["core"]
		payload["core"] = planet.combat.core
		payload["shield"] = planet.combat.shield
	_emit(&"projectile.impact_resolved", proj.entity_id, body_id, payload, tick, hit["fraction"])
	_playback.impacts.append({"tick": tick, "position": hit["position"], "body_id": body_id,
		"projectile_id": proj.entity_id, "damage": dealt})


func _capture_frame() -> void:
	if _playback.frames.size() > 0 and int(_playback.frames[-1]["tick"]) == state.simulation_tick:
		return
	var bodies := {}
	for p in state.planets:
		bodies[p.entity_id] = state.planet_position(p.entity_id, state.simulation_tick)
	var projs := {}
	for pr in state.projectiles:
		projs[pr.entity_id] = pr.position_uw
	_playback.frames.append({"tick": state.simulation_tick, "bodies": bodies, "projectiles": projs})


# ---------------------------------------------------------------- Encerramento

func _check_core_termination() -> void:
	var destroyed: Array[ParticipantState] = []
	var alive: Array[ParticipantState] = []
	for part in state.participants:
		if part.is_eliminated:
			continue
		if state.get_planet(part.home_planet_id).combat.core <= 0:
			destroyed.append(part)
		else:
			alive.append(part)
	if destroyed.is_empty():
		return
	for part in destroyed:
		part.is_eliminated = true
		_emit(&"faction.eliminated", part.entity_id, part.faction_id, {})
	if alive.size() == 1:
		_finish(MatchResult.OUTCOME_VICTORY, alive[0].entity_id, MatchResult.REASON_CORE_DESTROYED)
	elif alive.is_empty():
		_finish(MatchResult.OUTCOME_DRAW, &"", MatchResult.REASON_SIMULTANEOUS)


func _check_round_limit() -> void:
	if state.round_number < scenario.max_rounds:
		return
	# Desempate: núcleo restante (%), depois escudo restante (%).
	var a := state.participants[0]
	var b := state.participants[1]
	var ka := _tiebreak_key(a)
	var kb := _tiebreak_key(b)
	if ka[0] != kb[0]:
		_finish(MatchResult.OUTCOME_VICTORY, a.entity_id if ka[0] > kb[0] else b.entity_id, MatchResult.REASON_ROUND_LIMIT_TIEBREAK)
	elif ka[1] != kb[1]:
		_finish(MatchResult.OUTCOME_VICTORY, a.entity_id if ka[1] > kb[1] else b.entity_id, MatchResult.REASON_ROUND_LIMIT_TIEBREAK)
	else:
		_finish(MatchResult.OUTCOME_DRAW, &"", MatchResult.REASON_ROUND_LIMIT_DRAW)


func _tiebreak_key(part: ParticipantState) -> Array:
	var c := state.get_planet(part.home_planet_id).combat
	# Frações comparadas em inteiros (milésimos) para evitar empates numéricos ambíguos.
	var core_pm := int(c.core * 1000 / maxi(c.core_max, 1))
	var shield_pm := int(c.shield * 1000 / maxi(c.shield_max, 1)) if c.shield_max > 0 else 0
	return [core_pm, shield_pm]


func _finish(outcome: StringName, winner: StringName, reason: StringName) -> void:
	var r := MatchResult.new()
	r.outcome = outcome
	r.winner_participant_id = winner
	r.reason = reason
	r.finished_at_tick = state.simulation_tick
	r.finished_round = state.round_number
	state.result = r
	state.phase = MatchState.Phase.MATCH_FINISHED
	_emit(&"match.finished", winner, &"", r.to_dict())


# ---------------------------------------------------------------- Turnos e rodada

func _end_turn() -> void:
	state.phase = MatchState.Phase.TURN_END
	_emit(&"turn.ended", state.active_participant().entity_id, &"", {})
	var next := state.active_participant_index + 1
	if next >= state.participants.size():
		_round_upkeep()
		state.state_revision += 1
		if state.is_finished():
			return
		state.round_number += 1
		next = 0
	while state.participants[next].is_eliminated:
		next = (next + 1) % state.participants.size()
	state.active_participant_index = next
	state.turn_number += 1
	state.phase = MatchState.Phase.TURN_START
	_emit(&"turn.started", state.active_participant().entity_id, &"", {"round": state.round_number})
	state.phase = MatchState.Phase.AWAITING_COMMAND


func _round_upkeep() -> void:
	state.phase = MatchState.Phase.ROUND_UPKEEP
	var planets := state.planets.duplicate()
	planets.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	# 1. Eventos de fronteira: nenhum na fatia atual.
	# 2. Produção bruta.
	for planet: PlanetState in planets:
		var prod := EconomyRules.production_for(planet, scenario, catalog)
		var credited := {}
		for res_id in EconomyRules.SLICE_RESOURCES:
			credited[String(res_id)] = planet.wallet.credit(res_id, int(prod.get(res_id, 0)))
		_emit(&"economy.production_credited", planet.entity_id, &"", credited)
	# 3. Manutenção: estruturas básicas não têm custo recorrente na fatia atual.
	# 4. Recarga de escudos (após uma rodada completa sem dano; consome Energia).
	for planet: PlanetState in planets:
		var c := planet.combat
		if CombatRules.shield_recharge_eligible(c, state.round_number):
			var cost := {EconomyRules.ENERGY: scenario.shield_recharge_energy_cost}
			if planet.wallet.can_afford(cost):
				planet.wallet.debit(cost)
				var amount := mini(scenario.shield_recharge_per_round, c.shield_max - c.shield)
				c.shield += amount
				_emit(&"planet.shield_recharged", planet.entity_id, planet.entity_id, {"amount": amount, "shield": c.shield})
	# 5. Progresso de pesquisa (efeito vale a partir da rodada seguinte).
	for planet: PlanetState in planets:
		var r := planet.research
		if String(r.active_technology_id).is_empty():
			continue
		var tech := catalog.technology(r.active_technology_id)
		var spend := mini(mini(planet.wallet.get_balance(EconomyRules.SCIENCE), tech.max_data_per_round), tech.data_cost - r.progress)
		if spend > 0:
			planet.wallet.debit({EconomyRules.SCIENCE: spend})
			r.progress += spend
		if r.progress >= tech.data_cost:
			r.completed.append(tech.definition_id)
			r.active_technology_id = &""
			r.progress = 0
			if tech.effect_kind == TechnologyDefinition.EFFECT_SHIELD_MAX_BONUS:
				planet.combat.shield_max += tech.effect_value
			_emit(&"research.completed", planet.entity_id, &"", {"technology_id": String(tech.definition_id)})
	# 6. Recargas/temporizadores: cooldown de reparo é baseado em número de rodada.
	# 7-8. Objetivos e eventos derivados: nenhum na fatia atual.
	# 9. Verificação final.
	state.phase = MatchState.Phase.CHECKING_TERMINATION
	_check_round_limit()
	_emit(&"round.closed", &"", &"", {"round": state.round_number})


# ---------------------------------------------------------------- Eventos

func _emit(type: StringName, source: StringName, target: StringName, payload: Dictionary, tick: int = -1, frac: float = 0.0) -> void:
	var e := DomainEvent.new()
	e.sequence = state.next_event_sequence
	state.next_event_sequence += 1
	e.event_id = StringName("evt_%08d" % e.sequence)
	e.match_id = state.match_id
	e.simulation_tick = state.simulation_tick if tick < 0 else tick
	e.simulation_fraction = frac
	e.round_number = state.round_number
	e.turn_number = state.turn_number
	e.phase = MatchState.phase_name(state.phase)
	e.event_type = type
	e.source_entity_id = source
	e.target_entity_id = target
	# Payload normalizado pela forma JSON canônica: o estado em memória e o carregado são idênticos.
	e.payload = JSON.parse_string(CanonicalJson.stringify(payload))
	state.event_log.append(e)
	_new_events.append(e)
