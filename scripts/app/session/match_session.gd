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


var mode: MatchModeDefinition


func _init(p_state: MatchState, p_catalog: ContentCatalog) -> void:
	state = p_state
	catalog = p_catalog
	scenario = ArenaGenerator.resolve(catalog, state.scenario_id, state.arena_seed,
		state.participants.size(), state.planets.size() - state.participants.size())
	mode = catalog.mode(state.mode_id)
	simulator = ProjectileSimulator.from_match(state, catalog, scenario.gravitational_constant, scenario.region_radius_uw)


## `archetypes`: índice de ordem do participante -> definition_id do arquétipo escolhido.
## `options`: mode_id, arena_seed, ai_profile_id, bonus_metal, bonus_crystal, bonus_techs (campanha).
static func new_match(p_catalog: ContentCatalog, scenario_id: StringName, root_seed: int, archetypes: Dictionary = {},
		options: Dictionary = {}) -> MatchSession:
	var session := MatchSession.new(ScenarioBuilder.build(p_catalog, scenario_id, root_seed, archetypes, options), p_catalog)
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
## `weapon_id` vazio = primeira arma do planeta. Retorna null se o planeta não tiver arma.
func preview_fire(planet_id: StringName, angle_rad: float, power: float, target_body_id: StringName = &"",
		full_flight: bool = false, weapon_id: StringName = &"", ammo_id: StringName = &"") -> TrajectoryResult:
	var weapon_state := state.get_weapon(weapon_id) if not String(weapon_id).is_empty() else state.weapon_of_planet(planet_id)
	if weapon_state == null or weapon_state.planet_id != planet_id:
		return null
	var proj := _make_projectile(planet_id, catalog.weapon(weapon_state.definition_id), angle_rad, power, &"", &"preview",
		target_body_id, catalog.ammo(ammo_id))
	var horizon := 0 if full_flight else preview_horizon(planet_id)
	return simulator.simulate(proj, state.simulation_tick, target_body_id, 2, horizon)


## Horizonte de prévia do dono do planeta (radar, observatório, rastreamento, tempestade iônica).
func preview_horizon(planet_id: StringName) -> int:
	return EconomyRules.preview_horizon_for(catalog, state, state.get_planet(planet_id), scenario)


func fire_costs(planet_id: StringName, weapon_id: StringName = &"", ammo_id: StringName = &"") -> Dictionary:
	var w := state.get_weapon(weapon_id) if not String(weapon_id).is_empty() else state.weapon_of_planet(planet_id)
	if w == null:
		return {}
	return EconomyRules.fire_costs_with_ammo(catalog, state, state.get_planet(planet_id), catalog.weapon(w.definition_id), catalog.ammo(ammo_id))


## Munições disponíveis para a arma (requisitos de tecnologia cumpridos).
func available_ammo(weapon_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var w := state.get_weapon(weapon_id)
	if w == null:
		return out
	var planet := state.get_planet(w.planet_id)
	for aid in catalog.weapon(w.definition_id).ammo_ids:
		var a := catalog.ammo(StringName(aid))
		if (mode != null and mode.full_arsenal) or String(a.required_technology_id).is_empty() or planet.research.has_completed(a.required_technology_id):
			out.append(a.definition_id)
	return out


func max_rounds() -> int:
	return mode.max_rounds if mode != null and mode.max_rounds > 0 else scenario.max_rounds


## ETA (rodadas) de uma nave do planeta até o corpo-alvo, pela distância atual.
func ship_eta(planet_id: StringName, ship_id: StringName, target_id: StringName) -> int:
	var sdef := catalog.ship(ship_id)
	if sdef == null:
		return 0
	var planet := state.get_planet(planet_id)
	var dist := state.body_position(planet_id, state.simulation_tick).distance_to(state.body_position(target_id, state.simulation_tick))
	return maxi(1, ceili(dist / EconomyRules.ship_speed(catalog, state, planet, sdef)))


## Motivo pelo qual a nave não pode ser lançada contra o alvo ("" = pode).
func launch_block_reason(planet_id: StringName, ship_id: StringName, target_id: StringName) -> StringName:
	var planet := state.get_planet(planet_id)
	var sdef := catalog.ship(ship_id)
	if planet == null or sdef == null:
		return &"ERR_ENTITY_NOT_FOUND"
	if not String(sdef.required_structure_id).is_empty() and not planet.has_structure(sdef.required_structure_id):
		return &"ERR_REQUIREMENT_NOT_MET"
	var owner := state.owner_participant_of_planet(planet_id)
	var active := 0
	for s in state.ships_of(owner.entity_id):
		if s.definition_id == sdef.definition_id:
			active += 1
	if active >= sdef.max_active_per_owner:
		return &"ERR_LIMIT_REACHED"
	var body := state.get_minor_body(target_id)
	if sdef.role == ShipDefinition.ROLE_EXTRACTOR:
		if body == null:
			return &"ERR_INVALID_TARGET"
		if body.is_claimed() and body.owner_participant_id != owner.entity_id:
			return &"ERR_INVALID_TARGET"
		var bdef := catalog.minor_body(body.definition_id)
		if bdef.yield_per_round <= 0 and bdef.control_points_per_round <= 0:
			return &"ERR_INVALID_TARGET"
	else:
		var target_planet := state.get_planet(target_id)
		if body == null and (target_planet == null or target_planet.entity_id == planet_id):
			return &"ERR_INVALID_TARGET"
	if not planet.wallet.can_afford(EconomyRules.ship_costs(sdef)):
		return &"ERR_INSUFFICIENT_RESOURCE"
	return &""


func build_costs(planet_id: StringName, structure_id: StringName) -> Dictionary:
	return EconomyRules.structure_costs(catalog, state, state.get_planet(planet_id), catalog.structure(structure_id))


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
	_emit(&"turn.action_committed", actor.entity_id, &"", {"command_id": String(cmd.command_id), "command_type": String(cmd.command_type)})
	_apply(cmd)
	state.state_revision += 1

	var result := CommandResult.new()
	result.accepted = true
	result.command_id = cmd.command_id
	_remember(cmd.command_id, result)

	# Ações livres não consomem o turno nem avançam o tempo.
	# ADVANCING_TIME + RESOLVING_STEP_EVENTS + CHECKING_TERMINATION (não ocorre após rendição)
	if not cmd.is_free_action() and not state.is_finished():
		_advance_turn_time()
		state.state_revision += 1

	if not cmd.is_free_action() and not state.is_finished():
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
		GameCommand.RECYCLE:
			required = {"planet_id": TYPE_STRING, "structure_id": TYPE_STRING}
		GameCommand.LAUNCH_SHIP:
			required = {"planet_id": TYPE_STRING, "ship_definition_id": TYPE_STRING, "target_body_id": TYPE_STRING}
		GameCommand.DIPLO_PROPOSE:
			required = {"kind": TYPE_STRING}
		GameCommand.DIPLO_RESPOND:
			required = {"accept": TYPE_BOOL}
	var optional := {}
	if cmd.command_type == GameCommand.FIRE:
		optional = {"target_hint_id": true, "ammo_id": true}
	elif cmd.command_type == GameCommand.REPAIR:
		optional = {"structure_id": true}
	for key in cmd.payload:
		if not required.has(key) and not optional.has(key):
			return &"ERR_INVALID_PAYLOAD"
	for key in optional:
		if cmd.payload.has(key) and typeof(cmd.payload[key]) != TYPE_STRING and typeof(cmd.payload[key]) != TYPE_STRING_NAME:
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
		if want == TYPE_BOOL and t != TYPE_BOOL:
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
		GameCommand.PASS, GameCommand.SURRENDER:
			return &""
		GameCommand.DIPLO_PROPOSE:
			var d := state.diplomacy
			if state.is_multi():
				return &"ERR_REQUIREMENT_NOT_MET"  # trégua bilateral só no duelo
			if StringName(p["kind"]) != DiplomacyState.PROPOSAL_TRUCE:
				return &"ERR_INVALID_PAYLOAD"
			if d.has_pending() or d.relation != DiplomacyState.RELATION_WAR:
				return &"ERR_REQUIREMENT_NOT_MET"
			if state.round_number < d.next_proposal_round:
				return &"ERR_COOLDOWN"
			return &""
		GameCommand.DIPLO_RESPOND:
			var d := state.diplomacy
			if not d.has_pending() or d.pending_from == actor.entity_id:
				return &"ERR_REQUIREMENT_NOT_MET"
			return &""
		GameCommand.DIPLO_DECLARE_WAR:
			if not state.diplomacy.truce_active(state.round_number) or state.diplomacy.truce_end_round <= state.round_number:
				return &"ERR_REQUIREMENT_NOT_MET"
			return &""
		GameCommand.LAUNCH_SHIP:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			return launch_block_reason(planet.entity_id, StringName(p["ship_definition_id"]), StringName(p["target_body_id"]))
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
			if p.has("target_hint_id") and not String(p["target_hint_id"]).is_empty() and simulator.body_index(StringName(p["target_hint_id"])) < 0:
				return &"ERR_ENTITY_NOT_FOUND"
			var wdef := catalog.weapon(weapon.definition_id)
			if state.diplomacy.truce_active(state.round_number):
				return &"ERR_TREATY_ACTIVE"
			if state.round_number < weapon.ready_round:
				return &"ERR_COOLDOWN"
			if state.active_projectiles_of(actor.entity_id) + maxi(1, wdef.projectiles_per_shot) - 1 >= wdef.max_active_projectiles_per_owner:
				return &"ERR_LIMIT_REACHED"
			var planet := state.get_planet(weapon.planet_id)
			var host := planet.get_structure(weapon.structure_id)
			if host == null or not host.is_operational():
				return &"ERR_REQUIREMENT_NOT_MET"
			var ammo: AmmoDefinition = null
			var ammo_id := StringName(p.get("ammo_id", ""))
			if not String(ammo_id).is_empty():
				if not available_ammo(weapon.entity_id).has(ammo_id):
					return &"ERR_REQUIREMENT_NOT_MET"
				ammo = catalog.ammo(ammo_id)
			if not planet.wallet.can_afford(EconomyRules.fire_costs_with_ammo(catalog, state, planet, wdef, ammo)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
		GameCommand.REPAIR:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			if p.has("structure_id"):
				var target := planet.get_structure(StringName(p["structure_id"]))
				if target == null:
					return &"ERR_ENTITY_NOT_FOUND"
				if target.is_destroyed() or not target.is_complete() or target.integrity >= target.integrity_max:
					return &"ERR_REQUIREMENT_NOT_MET"
				if not planet.wallet.can_afford(EconomyRules.structure_repair_costs(catalog.structure(target.definition_id))):
					return &"ERR_INSUFFICIENT_RESOURCE"
				return &""
			if planet.combat.core <= 0 or planet.combat.core >= planet.combat.core_max:
				return &"ERR_REQUIREMENT_NOT_MET"
			if state.round_number < planet.combat.repair_ready_round:
				return &"ERR_COOLDOWN"
			if EconomyRules.repair_amount_for(catalog, state, planet, scenario) <= 0:
				return &"ERR_REQUIREMENT_NOT_MET"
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
			var block := EconomyRules.build_block_reason(catalog, state, planet, sdef)
			if block != &"":
				return block
			if not planet.wallet.can_afford(EconomyRules.structure_costs(catalog, state, planet, sdef)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
		GameCommand.RECYCLE:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			var st := planet.get_structure(StringName(p["structure_id"]))
			if st == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if st.is_complete() and not st.is_destroyed() and not catalog.structure(st.definition_id).recyclable:
				return &"ERR_REQUIREMENT_NOT_MET"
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
			if not planet.wallet.can_afford(EconomyRules.research_start_costs(tech)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
	return &"ERR_INVALID_PAYLOAD"


func _apply(cmd: GameCommand) -> void:
	var actor := state.active_participant()
	var p := cmd.payload
	match cmd.command_type:
		GameCommand.PASS:
			_emit(&"turn.passed", actor.entity_id, &"", {})
		GameCommand.DIPLO_PROPOSE:
			var d := state.diplomacy
			d.pending_kind = StringName(p["kind"])
			d.pending_from = actor.entity_id
			d.pending_round = state.round_number
			d.history.append({"round": state.round_number, "kind": "proposed_truce", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.proposed", actor.entity_id, state.opponent_of(actor.entity_id).entity_id, {"kind": String(d.pending_kind)})
		GameCommand.DIPLO_RESPOND:
			var d := state.diplomacy
			var accept := bool(p["accept"])
			var from := d.pending_from
			d.pending_kind = &""
			d.pending_from = &""
			if accept:
				d.relation = DiplomacyState.RELATION_TRUCE
				d.truce_end_round = state.round_number + DiplomacyState.TRUCE_ROUNDS
				d.next_proposal_round = d.truce_end_round + DiplomacyState.PROPOSAL_COOLDOWN_ROUNDS
			else:
				d.next_proposal_round = state.round_number + DiplomacyState.PROPOSAL_COOLDOWN_ROUNDS
			d.history.append({"round": state.round_number, "kind": "accepted_truce" if accept else "rejected_truce", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.truce_accepted" if accept else &"diplomacy.proposal_rejected", actor.entity_id, from,
				{"truce_end_round": d.truce_end_round if accept else 0})
		GameCommand.DIPLO_DECLARE_WAR:
			var d := state.diplomacy
			d.truce_end_round = state.round_number
			d.history.append({"round": state.round_number, "kind": "declared_war", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.war_declared", actor.entity_id, state.opponent_of(actor.entity_id).entity_id, {"effective_round": state.round_number + 1})
		GameCommand.LAUNCH_SHIP:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var sdef := catalog.ship(StringName(p["ship_definition_id"]))
			planet.wallet.debit(EconomyRules.ship_costs(sdef))
			var ship := _make_ship(planet, sdef, StringName(p["target_body_id"]), actor.entity_id)
			state.ships.append(ship)
			_emit(&"fleet.launched", planet.entity_id, ship.entity_id, {"definition_id": String(sdef.definition_id),
				"target_body_id": String(ship.target_body_id), "arrival_round": ship.arrival_round})
		GameCommand.SURRENDER:
			actor.is_eliminated = true
			_emit(&"faction.surrendered", actor.entity_id, actor.faction_id, {})
			var alive := state.enemies_of(actor.entity_id)
			if alive.size() == 1:
				_finish(MatchResult.OUTCOME_VICTORY, alive[0].entity_id, MatchResult.REASON_SURRENDER)
		GameCommand.FIRE:
			var weapon := state.get_weapon(StringName(p["weapon_instance_id"]))
			var wdef := catalog.weapon(weapon.definition_id)
			var planet := state.get_planet(weapon.planet_id)
			var ammo := catalog.ammo(StringName(p.get("ammo_id", "")))
			var costs := EconomyRules.fire_costs_with_ammo(catalog, state, planet, wdef, ammo)
			if wdef.metal_cost > 0 and int(costs[EconomyRules.METAL]) == 0 and not EconomyRules.is_free_fire(catalog, state):
				_consume_ability(planet, StructureDefinition.ABILITY_FREE_SHOT_METAL)
			planet.wallet.debit(costs)
			weapon.ready_round = state.round_number + 1 + wdef.cooldown_rounds
			var target := StringName(p.get("target_hint_id", ""))
			if String(target).is_empty():
				target = nearest_enemy_planet(actor.entity_id)
			# Salva (enxame): cada projétil tem desvio próprio, somado ao leque fixo da arma.
			for k in maxi(1, wdef.projectiles_per_shot):
				var deviation := _roll_dispersion(planet, wdef, ammo)
				var proj := _make_projectile(planet.entity_id, wdef, float(p["angle_rad"]) + wdef.salvo_offset_rad(k) + deviation,
						float(p["power"]), actor.entity_id, state.allocate_entity_id(), target, ammo)
				state.projectiles.append(proj)
				_emit(&"projectile.spawned", planet.entity_id, proj.entity_id, {
					"weapon_definition_id": String(wdef.definition_id), "ammo_id": String(proj.ammo_id),
					"angle_rad": float(p["angle_rad"]), "power": float(p["power"]), "damage": proj.damage,
					"deviation_rad": deviation,
					"position_uw": CanonicalJson.vec_to_array(proj.position_uw),
					"velocity_uw_s": CanonicalJson.vec_to_array(proj.velocity_uw_s)})
		GameCommand.REPAIR:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if p.has("structure_id"):
				var target := planet.get_structure(StringName(p["structure_id"]))
				planet.wallet.debit(EconomyRules.structure_repair_costs(catalog.structure(target.definition_id)))
				var restored := target.integrity_max - target.integrity
				target.integrity = target.integrity_max
				_emit(&"structure.repaired", actor.entity_id, target.entity_id, {"amount": restored, "integrity": target.integrity})
				return
			var amount := EconomyRules.repair_amount_for(catalog, state, planet, scenario)
			planet.wallet.debit(CombatRules.repair_costs(scenario))
			planet.combat.core += amount
			planet.combat.repair_ready_round = state.round_number + scenario.repair_cooldown_rounds
			_emit(&"planet.core_repaired", actor.entity_id, planet.entity_id, {"amount": amount, "core": planet.combat.core})
		GameCommand.BUILD:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var sdef := catalog.structure(StringName(p["structure_definition_id"]))
			var costs := EconomyRules.structure_costs(catalog, state, planet, sdef)
			if EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_BUILD_DISCOUNT, state.round_number) != null:
				_consume_ability(planet, StructureDefinition.ABILITY_BUILD_DISCOUNT)
			planet.wallet.debit(costs)
			var st := install_structure(planet, sdef, int(p["slot_id"]), sdef.build_rounds)
			if st.is_complete():
				_emit(&"construction.completed", planet.entity_id, st.entity_id, {"definition_id": String(sdef.definition_id),
					"slot_id": st.slot_index, "costs": _string_keys(costs)})
			else:
				_emit(&"construction.started", planet.entity_id, st.entity_id, {"definition_id": String(sdef.definition_id),
					"slot_id": st.slot_index, "costs": _string_keys(costs), "complete_round": st.complete_round})
		GameCommand.RECYCLE:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var st := planet.get_structure(StringName(p["structure_id"]))
			var sdef := catalog.structure(st.definition_id)
			var kind := "debris" if st.is_destroyed() else ("cancel" if not st.is_complete() else "recycle")
			var refund := EconomyRules.recycle_refund(catalog, state, planet, sdef, st)
			var used_free := kind == "recycle" and EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_FREE_RECYCLE, state.round_number) != null
			if used_free:
				_consume_ability(planet, StructureDefinition.ABILITY_FREE_RECYCLE)
			planet.structures.erase(st)
			for w in state.weapons_of_planet(planet.entity_id):
				if w.structure_id == st.entity_id:
					state.weapons.erase(w)
			EconomyRules.recompute_derived(catalog, state, planet, scenario)
			var credited := planet.wallet.credit(EconomyRules.METAL, int(refund[EconomyRules.METAL]))
			_emit(&"construction.recycled", planet.entity_id, st.entity_id, {"definition_id": String(sdef.definition_id),
				"metal_refund": credited, "free": used_free, "kind": kind})
		GameCommand.RESEARCH:
			var planet := state.get_planet(StringName(p["planet_id"]))
			var tech := catalog.technology(StringName(p["technology_id"]))
			planet.wallet.debit(EconomyRules.research_start_costs(tech))
			planet.research.active_technology_id = tech.definition_id
			planet.research.progress = 0
			_emit(&"research.started", planet.entity_id, &"", {"technology_id": String(tech.definition_id)})


## Instala uma estrutura no slot (já validado e pago). Estruturas de arma criam a instância de arma.
## Também usado pelo ScenarioBuilder para estruturas iniciais do arquétipo.
func install_structure(planet: PlanetState, sdef: StructureDefinition, slot: int, build_rounds: int = 0) -> StructureState:
	return ScenarioBuilder.install_structure(state, catalog, scenario, planet, sdef, slot, build_rounds)


## Rota retilínea até a posição prevista do alvo na chegada.
func _make_ship(planet: PlanetState, sdef: ShipDefinition, target_id: StringName, owner: StringName) -> ShipState:
	var s := ShipState.new()
	s.entity_id = state.allocate_entity_id()
	s.definition_id = sdef.definition_id
	s.owner_participant_id = owner
	s.origin_planet_id = planet.entity_id
	s.target_body_id = target_id
	s.launch_tick = state.simulation_tick
	s.launch_round = state.round_number
	s.arrival_round = state.round_number + ship_eta(planet.entity_id, sdef.definition_id, target_id)
	_set_ship_arrival_tick(s)
	s.start_uw = state.body_position(planet.entity_id, s.launch_tick)
	s.end_uw = state.body_position(target_id, s.arrival_tick)
	return s


## A nave chega no fechamento da rodada anterior à rodada de chegada. O instante é previsto
## pelo número de turnos restantes (cada turno avança exatamente T_turn).
func _set_ship_arrival_tick(s: ShipState) -> void:
	var n := state.participants.size()
	var turns_left := n - state.active_participant_index
	var rounds_after := s.arrival_round - 1 - state.round_number
	s.arrival_tick = state.simulation_tick + (turns_left + rounds_after * n) * state.turn_physics_ticks


func _consume_ability(planet: PlanetState, kind: StringName) -> void:
	var s := EconomyRules.ready_ability(catalog, planet, kind, state.round_number)
	if s == null:
		return
	var d := catalog.structure(s.definition_id)
	s.ability_ready_round = state.round_number + maxi(1, d.ability_cooldown_rounds)
	_emit(&"structure.ability_used", planet.entity_id, s.entity_id, {"ability": String(kind),
		"ready_round": s.ability_ready_round})


static func _string_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = d[k]
	return out


## Planeta inimigo ativo mais próximo do planeta do participante (alvo padrão de um disparo).
func nearest_enemy_planet(participant_id: StringName) -> StringName:
	var home := state.home_planet(participant_id)
	var best := &""
	var best_d := INF
	for e in state.enemies_of(participant_id):
		var d := state.planet_position(e.home_planet_id, state.simulation_tick).distance_to(
			state.planet_position(home.entity_id, state.simulation_tick)) if home != null else 0.0
		if d < best_d:
			best_d = d
			best = e.home_planet_id
	return best


## Semiângulo de dispersão efetivo (rad) da arma neste planeta: valor da arma ajustado por modificadores.
## Munição calibrada e EMP (+50% enquanto o planeta estiver sob pulso) também alteram.
func dispersion_rad(planet: PlanetState, wdef: WeaponDefinition, ammo: AmmoDefinition = null) -> float:
	if wdef.dispersion_deg <= 0.0:
		return 0.0
	var pct := EconomyRules.mod(catalog, state, planet, FactionArchetype.MOD_DISPERSION_PCT)
	var d := deg_to_rad(wdef.dispersion_deg) * maxf(0.0, 1.0 + float(pct) / 100.0)
	if ammo != null:
		d *= float(ammo.dispersion_pct) / 100.0
	if is_emp_active(planet):
		d *= 1.5
	return d


## Planeta sob efeito de pulso eletromagnético nesta rodada.
func is_emp_active(planet: PlanetState) -> bool:
	return planet != null and state.round_number <= planet.combat.emp_until_round


## Desvio do disparo: distribuição triangular em [-d, +d] (mais provável perto do centro), fluxo próprio.
func _roll_dispersion(planet: PlanetState, wdef: WeaponDefinition, ammo: AmmoDefinition = null) -> float:
	var d := dispersion_rad(planet, wdef, ammo)
	if d <= 0.0:
		return 0.0
	var rng := RandomNumberGenerator.new()
	if state.rng_states.has("dispersion"):
		rng.state = int(state.rng_states["dispersion"])
	else:
		rng.seed = hash("weapon_dispersion:%d" % state.root_seed)
	var u := (rng.randf() + rng.randf()) - 1.0
	state.rng_states["dispersion"] = rng.state
	return u * d


func _make_projectile(planet_id: StringName, wdef: WeaponDefinition, angle_rad: float, power: float,
		owner: StringName, id: StringName, guidance_target: StringName = &"", ammo: AmmoDefinition = null) -> ProjectileState:
	var planet := state.get_planet(planet_id)
	var dir := Vector2(cos(angle_rad), sin(angle_rad))
	var proj := ProjectileState.new()
	proj.entity_id = id
	proj.owner_participant_id = owner
	proj.origin_planet_id = planet_id
	proj.weapon_definition_id = wdef.definition_id
	proj.position_uw = state.planet_position(planet_id, state.simulation_tick) + dir * (planet.radius_uw + wdef.spawn_offset_uw)
	var speed := wdef.speed_for_power(power) * (float(ammo.speed_pct) / 100.0 if ammo != null else 1.0)
	proj.velocity_uw_s = state.planet_velocity(planet_id, state.simulation_tick) + dir * speed
	proj.spawn_tick = state.simulation_tick
	proj.lifetime_ticks = wdef.projectile_lifetime_ticks
	proj.damage = CombatRules.projectile_damage(wdef, planet.research, catalog, ammo)
	proj.damage_type = CombatRules.damage_type_of(wdef, ammo)
	proj.drag_factor = wdef.drag_factor
	proj.shield_bypass_pct = wdef.shield_bypass_pct
	proj.structure_share_pct = wdef.structure_share_pct
	proj.splash_pct = wdef.splash_pct
	proj.splash_radius_slots = wdef.splash_radius_slots
	proj.proximity_fuse_uw = wdef.proximity_fuse_uw
	proj.emp_rounds = wdef.emp_rounds
	if ammo != null:
		proj.ammo_id = ammo.definition_id
		proj.shield_bypass_pct = mini(60, wdef.shield_bypass_pct + ammo.shield_bypass_pct)
		if ammo.structure_share_pct >= 0:
			proj.structure_share_pct = ammo.structure_share_pct
		if ammo.splash_pct >= 0:
			proj.splash_pct = ammo.splash_pct
	proj.gravity_scale = wdef.gravity_scale
	proj.thrust_accel_uw_s2 = wdef.thrust_accel_uw_s2
	proj.thrust_ticks = wdef.thrust_ticks
	proj.interceptable = wdef.interceptable
	if wdef.is_guided() and not String(guidance_target).is_empty() and guidance_target != planet_id and simulator.body_index(guidance_target) >= 0:
		proj.guidance_turn_rate_rad_s = wdef.guidance_turn_rate_rad_s
		proj.guidance_target_id = guidance_target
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
		_resolve_interceptions(tick, hits, removed)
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


## Defesas automáticas: projéteis interceptáveis que entram no alcance de um planeta inimigo
## com carga disponível são destruídos (custo de Energia por interceptação). Ordem estável por ID.
func _resolve_interceptions(tick: int, hits: Array, removed: Array) -> void:
	var gone := {}
	for h in hits:
		gone[h["projectile"]] = true
	for r in removed:
		gone[r] = true
	var planets := state.planets.duplicate()
	planets.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for proj in state.projectiles:
		if gone.has(proj) or not proj.interceptable:
			continue
		for planet: PlanetState in planets:
			if planet.combat.intercept_charges <= 0 or is_emp_active(planet):
				continue
			var owner := state.owner_participant_of_planet(planet.entity_id)
			if owner != null and owner.entity_id == proj.owner_participant_id:
				continue
			var defense := _interceptor_of(planet)
			if defense == null:
				continue
			var center := state.planet_position(planet.entity_id, tick + 1)
			if proj.position_uw.distance_to(center) - planet.radius_uw > defense.intercept_range_uw:
				continue
			var cost := {EconomyRules.ENERGY: defense.intercept_energy_cost}
			if not planet.wallet.can_afford(cost):
				continue
			planet.wallet.debit(cost)
			planet.combat.intercept_charges -= 1
			removed.append(proj)
			gone[proj] = true
			_emit(&"projectile.intercepted", planet.entity_id, proj.entity_id, {
				"position_uw": CanonicalJson.vec_to_array(proj.position_uw), "charges_left": planet.combat.intercept_charges}, tick, 1.0)
			_playback.impacts.append({"tick": tick, "position": proj.position_uw, "body_id": planet.entity_id,
				"projectile_id": proj.entity_id, "damage": 0, "kind": "intercept"})
			break


func _interceptor_of(planet: PlanetState) -> StructureDefinition:
	for s in planet.operational_structures():
		var d := catalog.structure(s.definition_id)
		if d != null and d.is_interceptor():
			return d
	return null


func _resolve_impact(hit: Dictionary, tick: int) -> void:
	var proj: ProjectileState = hit["projectile"]
	var body_id: StringName = hit["body"]
	var planet := state.get_planet(body_id)
	var payload := {"body_id": String(body_id), "position_uw": CanonicalJson.vec_to_array(hit["position"]), "damage": 0}
	var dealt := 0
	if planet != null and planet.is_neutral():
		# Planeta neutro: obstáculo inerte; só marca a cratera.
		var npdef := catalog.planet(planet.definition_id)
		var ncenter := state.body_position(body_id, tick, hit["fraction"])
		var nwhere := PlanetSurface.impact_slot(ncenter, hit["position"], planet.build_slots, npdef.rotation_period_ticks, tick, hit["fraction"])
		_add_crater(planet, float(nwhere["local_angle"]), proj.damage)
	elif planet != null:
		var pdef := catalog.planet(planet.definition_id)
		var center := state.body_position(body_id, tick, hit["fraction"])
		var where := PlanetSurface.impact_slot(center, hit["position"], planet.build_slots, pdef.rotation_period_ticks, tick, hit["fraction"])
		var absorb := EconomyRules.mod(catalog, state, planet, FactionArchetype.MOD_SHIELD_ABSORB)
		var bastion := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_IMPACT_REDUCTION, state.round_number)
		var reduction := catalog.structure(bastion.definition_id).ability_value if bastion != null else 0
		# Espoleta de proximidade: o dano cai até 60% na borda do raio de detonação.
		var dmg := proj.damage
		var gap := maxf(0.0, (hit["position"] as Vector2).distance_to(center) - planet.radius_uw)
		if proj.proximity_fuse_uw > 0.0 and gap > 0.5:
			dmg = maxi(1, int(round(float(dmg) * (1.0 - 0.4 * clampf(gap / proj.proximity_fuse_uw, 0.0, 1.0)))))
			payload["proximity_gap_uw"] = snappedf(gap, 0.1)
		var res := CombatRules.resolve_planet_impact(catalog, state, planet, dmg, proj.damage_type,
			proj.shield_bypass_pct, int(where["slot"]), absorb, reduction,
			{"structure_share_pct": proj.structure_share_pct, "splash_pct": proj.splash_pct, "splash_radius": proj.splash_radius_slots})
		if proj.emp_rounds > 0:
			# Renova (não acumula): sem recarga de escudo nem interceptação e com dispersão maior.
			planet.combat.emp_until_round = maxi(planet.combat.emp_until_round, state.round_number + proj.emp_rounds)
			payload["emp_until_round"] = planet.combat.emp_until_round
			_emit(&"planet.emp_disrupted", proj.owner_participant_id, planet.entity_id, {"until_round": planet.combat.emp_until_round}, tick, hit["fraction"])
		if int(res["reduced"]) > 0:
			_consume_ability(planet, StructureDefinition.ABILITY_IMPACT_REDUCTION)
		dealt = int(res["shield"]) + int(res["core"])
		for sd in res["structures"]:
			dealt += int(sd["damage"])
		payload["damage"] = dealt
		payload["shield_damage"] = res["shield"]
		payload["core_damage"] = res["core"]
		payload["core_damage_prevented"] = res["reduced"]
		payload["core"] = planet.combat.core
		payload["shield"] = planet.combat.shield
		payload["slot"] = res["slot"]
		payload["structures"] = res["structures"]
		_add_crater(planet, float(where["local_angle"]), proj.damage)
		_after_planet_damage(planet, proj.owner_participant_id, int(res["core"]), res["structures"])
	else:
		var body := state.get_minor_body(body_id)
		if body != null and body.is_claimed():
			var loss := mini(body.outpost_integrity, proj.damage)
			body.outpost_integrity -= loss
			payload["outpost_damage"] = loss
			dealt = loss
			if body.outpost_integrity <= 0:
				var former := body.owner_participant_id
				body.owner_participant_id = &""
				body.control_streak = 0
				_emit(&"body.outpost_destroyed", proj.owner_participant_id, body.entity_id, {"former_owner": String(former)})
				var attacker := state.get_participant(proj.owner_participant_id)
				if attacker != null and attacker.entity_id != former:
					attacker.add_score(ScoreRules.MILITARY, ScoreRules.PER_OUTPOST_DESTROYED)
	_emit(&"projectile.impact_resolved", proj.entity_id, body_id, payload, tick, hit["fraction"])
	_playback.impacts.append({"tick": tick, "position": hit["position"], "body_id": body_id,
		"projectile_id": proj.entity_id, "damage": dealt, "kind": "impact"})


## Cratera persistente no referencial do planeta (limite para manter leitura e save pequenos).
func _add_crater(planet: PlanetState, local_angle: float, damage: int) -> void:
	@warning_ignore("integer_division")
	planet.craters.append({"angle": snappedf(local_angle, 0.001), "size": clampi(damage / 12, 1, 4), "round": state.round_number})
	while planet.craters.size() > 24:
		planet.craters.pop_front()


## Consequências de dano no planeta: destruição de estruturas, armas perdidas e pontuação.
func _after_planet_damage(planet: PlanetState, attacker_id: StringName, core_damage: int, structures: Array) -> void:
	var attacker := state.get_participant(attacker_id)
	var victim := state.owner_participant_of_planet(planet.entity_id)
	var hostile := attacker != null and victim != null and attacker.entity_id != victim.entity_id
	if hostile and core_damage > 0:
		attacker.add_score(ScoreRules.MILITARY, core_damage)
		ScoreRules.add_stat(state, attacker.entity_id, ScoreRules.STAT_CORE_DAMAGE, core_damage)
	var any_destroyed := false
	for sd in structures:
		if not bool(sd["destroyed"]):
			continue
		any_destroyed = true
		var st := planet.get_structure(StringName(sd["id"]))
		var def := catalog.structure(st.definition_id)
		for w in state.weapons_of_planet(planet.entity_id):
			if w.structure_id == st.entity_id:
				state.weapons.erase(w)
		_emit(&"structure.destroyed", attacker_id, st.entity_id, {"definition_id": String(st.definition_id), "slot_id": st.slot_index})
		if hostile:
			attacker.add_score(ScoreRules.MILITARY, ScoreRules.PER_STRUCTURE_DESTROYED)
			ScoreRules.add_stat(state, attacker.entity_id, ScoreRules.STAT_STRUCTURES_DESTROYED, 1)
			if def.is_weapon():
				ScoreRules.add_stat(state, attacker.entity_id, ScoreRules.STAT_WEAPONS_DESTROYED, 1)
	if any_destroyed:
		EconomyRules.recompute_derived(catalog, state, planet, scenario)


func _capture_frame() -> void:
	if _playback.frames.size() > 0 and int(_playback.frames[-1]["tick"]) == state.simulation_tick:
		return
	var bodies := {}
	for p in state.planets:
		bodies[p.entity_id] = state.planet_position(p.entity_id, state.simulation_tick)
	for b in state.minor_bodies:
		bodies[b.entity_id] = state.body_position(b.entity_id, state.simulation_tick)
	var projs := {}
	for pr in state.projectiles:
		projs[pr.entity_id] = pr.position_uw
		_playback.projectile_weapons[pr.entity_id] = pr.weapon_definition_id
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
	if state.round_number < max_rounds():
		return
	# CONDICOES_DE_VITORIA §7: regra do modo primeiro; integridade só onde o modo define.
	# Vários participantes: chaves comparadas em ordem; vence quem ficar sozinho no topo.
	var contenders: Array = []
	for part in state.participants:
		if not part.is_eliminated:
			contenders.append(part)
	var keys := {}
	for part in contenders:
		keys[part.entity_id] = _limit_keys(part)
	var n_keys: int = (keys[contenders[0].entity_id] as Array).size() if not contenders.is_empty() else 0
	for i in n_keys:
		var best := -INF
		for part in contenders:
			best = maxf(best, float(keys[part.entity_id][i]))
		var top: Array = contenders.filter(func(part): return float(keys[part.entity_id][i]) == best)
		if top.size() == 1:
			var reason := MatchResult.REASON_POINTS if _victory_kind() == MatchModeDefinition.VICTORY_POINTS and i == 0 else MatchResult.REASON_ROUND_LIMIT_TIEBREAK
			_finish(MatchResult.OUTCOME_VICTORY, top[0].entity_id, reason)
			return
		contenders = top
	_finish(MatchResult.OUTCOME_DRAW, &"", MatchResult.REASON_ROUND_LIMIT_DRAW)


func _victory_kind() -> StringName:
	return mode.victory_kind if mode != null else MatchModeDefinition.VICTORY_CORE


## Chaves de desempate em ordem, comparadas como inteiros.
func _limit_keys(part: ParticipantState) -> Array:
	var c := state.get_planet(part.home_planet_id).combat
	var core_pm := int(c.core * 1000 / maxi(c.core_max, 1))
	var shield_pm := int(c.shield * 1000 / maxi(c.shield_max, 1)) if c.shield_max > 0 else 0
	var score := part.score_total()
	match _victory_kind():
		MatchModeDefinition.VICTORY_POINTS:
			return [score, core_pm, shield_pm]
		MatchModeDefinition.VICTORY_CONTROL:
			return [_best_streak(part.entity_id), score, core_pm]
	return [core_pm, shield_pm, score]


func _best_streak(participant_id: StringName) -> int:
	var best := 0
	for body in state.minor_bodies:
		if body.owner_participant_id == participant_id and body.kind == MinorBodyDefinition.KIND_PLANETOID:
			best = maxi(best, body.control_streak)
	return best


func _check_control_victory() -> void:
	if _victory_kind() != MatchModeDefinition.VICTORY_CONTROL:
		return
	for body in state.minor_bodies:
		if body.kind == MinorBodyDefinition.KIND_PLANETOID and body.is_claimed() and body.control_streak >= mode.control_rounds_to_win:
			_finish(MatchResult.OUTCOME_VICTORY, body.owner_participant_id, MatchResult.REASON_CONTROL)
			return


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
	var ending := state.active_participant()
	# Proposta diplomática não respondida expira ao fim do turno do destinatário.
	var d := state.diplomacy
	if d.has_pending() and d.pending_from != ending.entity_id:
		d.history.append({"round": state.round_number, "kind": "expired_truce", "actor": String(ending.entity_id)})
		_emit(&"diplomacy.proposal_expired", ending.entity_id, d.pending_from, {})
		d.pending_kind = &""
		d.pending_from = &""
		d.next_proposal_round = state.round_number + DiplomacyState.PROPOSAL_COOLDOWN_ROUNDS
	_emit(&"turn.ended", ending.entity_id, &"", {})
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


func _sorted_planets() -> Array:
	var planets := state.owned_planets().duplicate()
	planets.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	return planets


## Fechamento da rodada (CONTRATOS_OPERACIONAIS §5), em ordem estável por ID.
func _round_upkeep() -> void:
	state.phase = MatchState.Phase.ROUND_UPKEEP
	var planets := _sorted_planets()
	# 1. Obras concluídas passam a operar na rodada seguinte.
	for planet: PlanetState in planets:
		var finished := false
		for st in planet.structures:
			if st.complete_round > 0 and st.complete_round <= state.round_number + 1 and not st.is_destroyed():
				st.complete_round = 0
				st.ability_ready_round = state.round_number + 1
				# A obra concluída recebe a metade da integridade que faltava.
				@warning_ignore("integer_division")
				st.integrity = mini(st.integrity_max, st.integrity + st.integrity_max - maxi(1, st.integrity_max / 2))
				_activate_structure(planet, st)
				finished = true
				_emit(&"construction.completed", planet.entity_id, st.entity_id, {"definition_id": String(st.definition_id), "slot_id": st.slot_index})
		if finished:
			EconomyRules.recompute_derived(catalog, state, planet, scenario)
	# 2. Produção bruta (estruturas operacionais, postos de extração e eventos ativos).
	for planet: PlanetState in planets:
		var prod := EconomyRules.production_for(catalog, state, planet, scenario)
		var credited := {}
		var total := 0
		for res_id in EconomyRules.SLICE_RESOURCES:
			var c := planet.wallet.credit(res_id, int(prod.get(res_id, 0)))
			credited[String(res_id)] = c
			total += int(prod.get(res_id, 0))
		_emit(&"economy.production_credited", planet.entity_id, &"", credited)
		var owner := state.owner_participant_of_planet(planet.entity_id)
		if owner != null:
			@warning_ignore("integer_division")
			owner.add_score(ScoreRules.ECONOMY, total / ScoreRules.ECONOMY_DIVISOR)
	# 3. Habilidades periódicas: Banco de Capacitores libera Energia.
	for planet: PlanetState in planets:
		var bank := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_ENERGY_RELEASE, state.round_number)
		if bank != null:
			var amount := planet.wallet.credit(EconomyRules.ENERGY, catalog.structure(bank.definition_id).ability_value)
			_consume_ability(planet, StructureDefinition.ABILITY_ENERGY_RELEASE)
			_emit(&"economy.energy_released", planet.entity_id, bank.entity_id, {"amount": amount})
	# 4. Recarga de escudos (após uma rodada sem dano; consome Energia; bloqueada por vulcanismo ativo).
	for planet: PlanetState in planets:
		var c := planet.combat
		if CombatRules.shield_recharge_eligible(c, state.round_number) and not EconomyRules.shield_recharge_blocked(catalog, state, planet) \
				and not is_emp_active(planet):
			var cost := EconomyRules.shield_recharge_cost(catalog, state, planet, scenario)
			if planet.wallet.can_afford(cost):
				planet.wallet.debit(cost)
				var amount := mini(EconomyRules.shield_recharge_for(catalog, planet, scenario), c.shield_max - c.shield)
				c.shield += amount
				_emit(&"planet.shield_recharged", planet.entity_id, planet.entity_id, {"amount": amount, "shield": c.shield})
	# 5. Pesquisa (efeito vale a partir da rodada seguinte).
	for planet: PlanetState in planets:
		var r := planet.research
		if String(r.active_technology_id).is_empty():
			continue
		var tech := catalog.technology(r.active_technology_id)
		var cost := EconomyRules.research_data_cost(catalog, state, planet, tech)
		var spend := mini(mini(planet.wallet.get_balance(EconomyRules.SCIENCE), tech.max_data_per_round), cost - r.progress)
		if spend > 0:
			planet.wallet.debit({EconomyRules.SCIENCE: spend})
			r.progress += spend
		if r.progress >= cost:
			r.completed.append(tech.definition_id)
			r.active_technology_id = &""
			r.progress = 0
			EconomyRules.recompute_derived(catalog, state, planet, scenario)
			_emit(&"research.completed", planet.entity_id, &"", {"technology_id": String(tech.definition_id)})
			var owner := state.owner_participant_of_planet(planet.entity_id)
			if owner != null:
				owner.add_score(ScoreRules.RESEARCH, ScoreRules.PER_TECHNOLOGY)
	# 6. Chegada de naves (antes da recarga das defesas: cargas gastas no intervalo contam).
	_resolve_ship_arrivals()
	# 7. Recargas: defesas automáticas recuperam cargas.
	for planet: PlanetState in planets:
		planet.combat.intercept_charges = EconomyRules.intercept_charges_for(catalog, planet)
	# 8. Controle territorial (postos mantidos) e pontuação de território.
	for body in state.minor_bodies:
		if body.is_claimed():
			body.control_streak += 1
			var holder := state.get_participant(body.owner_participant_id)
			if holder != null:
				holder.add_score(ScoreRules.TERRITORY, catalog.minor_body(body.definition_id).control_points_per_round)
	for part in state.participants:
		ScoreRules.set_max_stat(state, part.entity_id, ScoreRules.STAT_MAX_BODIES, state.bodies_owned_by(part.entity_id).size())
	# 9. Objetivos secundários.
	_check_objectives()
	# 10. Diplomacia: fim da trégua.
	var d := state.diplomacy
	if d.relation == DiplomacyState.RELATION_TRUCE and state.round_number >= d.truce_end_round:
		d.relation = DiplomacyState.RELATION_WAR
		d.history.append({"round": state.round_number, "kind": "truce_ended", "actor": ""})
		_emit(&"diplomacy.truce_ended", &"", &"", {})
	# 11. Eventos dinâmicos: encerrar, iniciar e sortear o próximo.
	_update_dynamic_events(planets)
	# 12. Verificação final: controle do planetoide e limite de rodadas.
	state.phase = MatchState.Phase.CHECKING_TERMINATION
	_check_core_termination()
	if not state.is_finished():
		_check_control_victory()
	if not state.is_finished():
		_check_round_limit()
	_emit(&"round.closed", &"", &"", {"round": state.round_number})


## Estrutura recém-concluída: armas passam a existir e defesas recebem carga.
func _activate_structure(planet: PlanetState, st: StructureState) -> void:
	var sdef := catalog.structure(st.definition_id)
	if sdef.is_weapon():
		ScenarioBuilder.create_weapon(state, planet, st, sdef)
	if sdef.is_interceptor():
		planet.combat.intercept_charges += sdef.intercept_charges_per_round


func _resolve_ship_arrivals() -> void:
	var arriving: Array[ShipState] = []
	for s in state.ships:
		if s.arrival_round <= state.round_number + 1:
			arriving.append(s)
	arriving.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for ship in arriving:
		state.ships.erase(ship)
		var sdef := catalog.ship(ship.definition_id)
		var owner := state.get_participant(ship.owner_participant_id)
		var body := state.get_minor_body(ship.target_body_id)
		var target_planet := state.get_planet(ship.target_body_id)
		if target_planet != null:
			# Sonda sobre planeta: defesas automáticas podem abatê-la (contrajogo).
			var defense := _interceptor_of(target_planet)
			if defense != null and target_planet.combat.intercept_charges > 0:
				target_planet.combat.intercept_charges -= 1
				_emit(&"fleet.ship_destroyed", target_planet.entity_id, ship.entity_id, {"definition_id": String(ship.definition_id), "by": "point_defense"})
				continue
			owner.intel_until_round = maxi(owner.intel_until_round, state.round_number + sdef.intel_rounds)
			owner.add_score(ScoreRules.EXPLORATION, ScoreRules.PER_SURVEY)
			_emit(&"fleet.intel_gathered", owner.entity_id, target_planet.entity_id, {"until_round": owner.intel_until_round})
			continue
		if body == null:
			continue
		var bdef := catalog.minor_body(body.definition_id)
		if sdef.role == ShipDefinition.ROLE_PROBE:
			var home := state.get_planet(owner.home_planet_id)
			var gained := home.wallet.credit(EconomyRules.SCIENCE, 5)
			owner.add_score(ScoreRules.EXPLORATION, ScoreRules.PER_SURVEY)
			_emit(&"fleet.body_surveyed", owner.entity_id, body.entity_id, {"science": gained})
		elif not body.is_claimed():
			body.owner_participant_id = owner.entity_id
			body.outpost_integrity = bdef.outpost_integrity
			body.claimed_round = state.round_number + 1
			body.control_streak = 0
			_emit(&"body.claimed", owner.entity_id, body.entity_id, {"definition_id": String(body.definition_id)})
		elif body.owner_participant_id == owner.entity_id:
			body.outpost_integrity = bdef.outpost_integrity
			_emit(&"body.outpost_reinforced", owner.entity_id, body.entity_id, {"integrity": body.outpost_integrity})
		else:
			_emit(&"fleet.ship_lost", owner.entity_id, ship.entity_id, {"reason": "contested"})


## Objetivos públicos: o primeiro a cumprir recebe a recompensa (ordem de turno em empate).
func _check_objectives() -> void:
	if mode == null:
		return
	for oid in mode.objective_ids:
		var obj_id := StringName(oid)
		if state.objectives_done.has(String(obj_id)):
			continue
		var obj := catalog.objective(obj_id)
		for part in state.participants:
			if not _objective_met(obj, part):
				continue
			state.objectives_done[String(obj_id)] = String(part.entity_id)
			part.add_score(ScoreRules.OBJECTIVES, obj.reward_score)
			var credited := 0
			if obj.reward_amount > 0:
				credited = state.get_planet(part.home_planet_id).wallet.credit(obj.reward_resource_id, obj.reward_amount)
			_emit(&"objective.completed", part.entity_id, &"", {"objective_id": String(obj_id), "reward": credited,
				"score": obj.reward_score})
			break


func _objective_met(obj: ObjectiveDefinition, part: ParticipantState) -> bool:
	var planet := state.get_planet(part.home_planet_id)
	match obj.kind:
		ObjectiveDefinition.KIND_CLAIM_BODY:
			for b in state.bodies_owned_by(part.entity_id):
				if b.kind == obj.param:
					return true
		ObjectiveDefinition.KIND_RESEARCH_TIER:
			for t in planet.research.completed:
				if catalog.technology(t).tier >= obj.value:
					return true
		ObjectiveDefinition.KIND_DESTROY_STRUCTURE:
			var key := ScoreRules.STAT_WEAPONS_DESTROYED if obj.param == &"weapon" else ScoreRules.STAT_STRUCTURES_DESTROYED
			return ScoreRules.stat(state, part.entity_id, key) > 0
		ObjectiveDefinition.KIND_FIRST_CORE_HIT:
			return ScoreRules.stat(state, part.entity_id, ScoreRules.STAT_CORE_DAMAGE) > 0
		ObjectiveDefinition.KIND_HOLD_BODIES:
			return state.bodies_owned_by(part.entity_id).size() >= obj.value
	return false


func _update_dynamic_events(planets: Array) -> void:
	var next_round := state.round_number + 1
	for e in state.dynamic_events:
		var ed := catalog.dynamic_event(e.definition_id)
		if e.end_round == state.round_number:
			_emit(&"dynamic_event.ended", &"", e.entity_id, {"definition_id": String(e.definition_id)})
			if ed.effect_kind == DynamicEventDefinition.EFFECT_DEPOSIT_DISCOVERY:
				var body := state.get_minor_body(e.target_id)
				if body != null:
					body.bonus_yield = 0
		if e.start_round == next_round:
			_emit(&"dynamic_event.started", &"", e.entity_id, {"definition_id": String(e.definition_id), "end_round": e.end_round})
			_start_event_effect(e, ed, planets)
	# Remove eventos encerrados (o log de eventos preserva o histórico).
	var kept: Array[DynamicEventState] = []
	for e in state.dynamic_events:
		if e.end_round >= state.round_number:
			kept.append(e)
	state.dynamic_events = kept
	if scenario.event_definition_ids.is_empty() or next_round < scenario.event_first_round or next_round < state.next_event_round:
		return
	for e in state.dynamic_events:
		if e.end_round >= next_round:
			return
	var rng := RandomNumberGenerator.new()
	rng.state = int(state.rng_states.get("events", 0))
	var roll := rng.randi_range(0, 99)
	var chosen: DynamicEventDefinition = null
	if roll < scenario.event_chance_pct:
		var pool: Array[DynamicEventDefinition] = []
		var total := 0
		for eid in scenario.event_definition_ids:
			var ed := catalog.dynamic_event(StringName(eid))
			if ed.min_round <= next_round + ed.warning_rounds and _event_applicable(ed):
				pool.append(ed)
				total += ed.weight
		if total > 0:
			var pick := rng.randi_range(0, total - 1)
			for ed in pool:
				if pick < ed.weight:
					chosen = ed
					break
				pick -= ed.weight
	var ev: DynamicEventState = null
	if chosen != null:
		ev = DynamicEventState.new()
		ev.entity_id = state.allocate_entity_id()
		ev.definition_id = chosen.definition_id
		ev.announced_round = next_round
		ev.start_round = next_round + chosen.warning_rounds
		ev.end_round = ev.start_round + chosen.duration_rounds - 1
		# Alvos sorteados no anúncio: o aviso diz onde (contrajogo legível).
		if chosen.effect_kind == DynamicEventDefinition.EFFECT_METEOROID_STRIKE:
			var slots := 99
			for planet: PlanetState in planets:
				slots = mini(slots, planet.build_slots)
			ev.target_slot = rng.randi_range(0, maxi(slots, 1) - 1)
		elif chosen.effect_kind == DynamicEventDefinition.EFFECT_DEPOSIT_DISCOVERY:
			var asteroids := _bodies_of_kind(MinorBodyDefinition.KIND_ASTEROID)
			ev.target_id = asteroids[rng.randi_range(0, asteroids.size() - 1)].entity_id
	state.rng_states["events"] = rng.state
	if ev == null:
		return
	state.dynamic_events.append(ev)
	state.next_event_round = ev.end_round + scenario.event_min_gap_rounds
	_emit(&"dynamic_event.announced", &"", ev.entity_id, {"definition_id": String(chosen.definition_id),
		"start_round": ev.start_round, "end_round": ev.end_round, "target_id": String(ev.target_id), "target_slot": ev.target_slot})


func _bodies_of_kind(kind: StringName) -> Array[MinorBodyState]:
	var out: Array[MinorBodyState] = []
	for b in state.minor_bodies:
		if b.kind == kind:
			out.append(b)
	out.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	return out


func _event_applicable(ed: DynamicEventDefinition) -> bool:
	match ed.effect_kind:
		DynamicEventDefinition.EFFECT_DEPOSIT_DISCOVERY:
			return not _bodies_of_kind(MinorBodyDefinition.KIND_ASTEROID).is_empty()
		DynamicEventDefinition.EFFECT_VOLCANIC_ACTIVITY:
			for planet in state.owned_planets():
				if EconomyRules.is_volcanic(catalog, planet):
					return true
			return false
	return true


func _start_event_effect(e: DynamicEventState, ed: DynamicEventDefinition, planets: Array) -> void:
	match ed.effect_kind:
		DynamicEventDefinition.EFFECT_SHIELD_DRAIN:
			for planet: PlanetState in planets:
				var loss := mini(planet.combat.shield, ed.effect_value)
				planet.combat.shield -= loss
				_emit(&"planet.shield_drained", e.entity_id, planet.entity_id, {"amount": loss, "shield": planet.combat.shield})
		DynamicEventDefinition.EFFECT_METEOROID_STRIKE:
			# Simétrico: o mesmo slot dos dois planetas recebe o mesmo impacto (escudo primeiro).
			for planet: PlanetState in planets:
				var res := CombatRules.resolve_planet_impact(catalog, state, planet, ed.effect_value, &"kinetic", 0,
					e.target_slot, EconomyRules.mod(catalog, state, planet, FactionArchetype.MOD_SHIELD_ABSORB), 0)
				_add_crater(planet, TAU * float(e.target_slot) / float(maxi(planet.build_slots, 1)), ed.effect_value)
				_after_planet_damage(planet, &"", int(res["core"]), res["structures"])
				_emit(&"planet.meteoroid_impact", e.entity_id, planet.entity_id, {"slot": e.target_slot,
					"shield_damage": res["shield"], "core_damage": res["core"], "structures": res["structures"]})
			_check_core_termination()
		DynamicEventDefinition.EFFECT_DEPOSIT_DISCOVERY:
			var body := state.get_minor_body(e.target_id)
			if body != null:
				body.bonus_yield = ed.effect_value
		DynamicEventDefinition.EFFECT_LOGISTICS_DELAY:
			for ship in state.ships:
				ship.arrival_round += ed.effect_value
				ship.arrival_tick += ed.effect_value * state.participants.size() * state.turn_physics_ticks
				ship.end_uw = state.body_position(ship.target_body_id, ship.arrival_tick)
				_emit(&"fleet.ship_delayed", &"", ship.entity_id, {"arrival_round": ship.arrival_round})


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
