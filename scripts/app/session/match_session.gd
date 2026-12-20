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
		state.participants.size(), state.planets.size() - state.participants.size() - IncursionRules.spawned_count(state))
	mode = catalog.mode(state.mode_id)
	_rebuild_simulator()


## Refaz o simulador a partir do estado (corpo novo da fenda, estilhaços, lua capturada).
func _rebuild_simulator() -> void:
	simulator = ProjectileSimulator.from_match(state, catalog, scenario.gravitational_constant, scenario.region_radius_uw)
	sync_event_masses()


## Massas temporárias ativas nesta rodada (anomalia, cometa) passam para o simulador único.
func sync_event_masses() -> void:
	var masses := []
	for e in state.dynamic_events:
		if e.mass_um > 0.0 and e.start_tick >= 0 and e.is_active(state.round_number):
			masses.append({"gm": scenario.gravitational_constant * e.mass_um, "soft_r": EVENT_MASS_SOFTENING_UW,
				"p0": e.position_uw, "v": e.velocity_uw_s, "t0": e.start_tick})
	# Poços gravitacionais (projetor de singularidade), ativos da rodada seguinte ao disparo.
	for w in state.gravity_wells:
		if state.round_number >= int(w["start_round"]) and state.round_number <= int(w["end_round"]):
			masses.append({"gm": scenario.gravitational_constant * float(w["mass_um"]), "soft_r": GRAVITY_WELL_SOFTENING_UW,
				"p0": CanonicalJson.array_to_vec(w["position"]), "v": Vector2.ZERO, "t0": 0})
	# Lentes gravitacionais: massa negativa (repulsão) presa ao planeta, enquanto a estrutura opera.
	var planets := state.planets.duplicate()
	planets.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for planet: PlanetState in planets:
		var lens := 0.0
		for st in planet.operational_structures():
			var sd := catalog.structure(st.definition_id)
			if sd != null:
				lens += sd.gravity_lens_um
		if lens < 0.0:
			masses.append({"gm": scenario.gravitational_constant * lens, "soft_r": planet.radius_uw + GRAVITY_LENS_SOFTENING_UW,
				"p0": Vector2.ZERO, "v": Vector2.ZERO, "t0": 0, "body": simulator.body_index(planet.entity_id)})
	simulator.set_extra_masses(masses)


## Raio de suavização das massas de evento (UW): perto do centro a aceleração satura.
const EVENT_MASS_SOFTENING_UW: float = 28.0
const GRAVITY_WELL_SOFTENING_UW: float = 24.0
## Interceptadores em patrulha derrubam mísseis e foguetes até esta distância da superfície.
const PATROL_INTERCEPT_RANGE_UW: float = 110.0
## Somado ao raio do planeta: a repulsão da lente satura logo acima da superfície.
const GRAVITY_LENS_SOFTENING_UW: float = 14.0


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


## Fúria solar (relógio estourado): Energia extra por rodada para cada planeta.
const SOLAR_FURY_ENERGY_PER_ROUND: int = 60
const SOLAR_FURY_BASE_DAMAGE_MULT: float = 1.5
const SOLAR_FURY_DAMAGE_STEP: float = 0.5
const SOLAR_FURY_MAX_DAMAGE_MULT: float = 4.0


## Avança o relógio da partida (tempo real de jogo, chamado pela apresentação ou pelo simulador).
## Não muda a simulação por si: a fúria começa no próximo fim de turno (_check_solar_fury).
func advance_clock(ms: int) -> void:
	if state.is_finished() or ms <= 0:
		return
	state.match_clock_ms += ms


## Fúria solar: a tempestade supercarrega os projéteis, e mais a cada rodada (×1,5 e +0,5 por rodada, até ×4).
func solar_fury_damage_mult() -> float:
	if not state.is_solar_fury():
		return 1.0
	return minf(SOLAR_FURY_MAX_DAMAGE_MULT, SOLAR_FURY_BASE_DAMAGE_MULT + SOLAR_FURY_DAMAGE_STEP * float(state.round_number - state.solar_fury_round))


func _check_solar_fury() -> void:
	if state.star.is_black_hole():
		return
	if state.solar_fury_round >= 0 or state.clock_limit_ms <= 0 or state.match_clock_ms < state.clock_limit_ms:
		return
	state.solar_fury_round = state.round_number
	# Tempestades solares: escudos caem, antiaéreo e iscas desligam e as alianças se desfazem.
	for planet: PlanetState in _sorted_planets():
		planet.combat.shield = 0
		planet.combat.intercept_charges = 0
		planet.combat.decoy_charges = 0
	var broken := state.diplomacy.alliances.size()
	state.diplomacy.alliances.clear()
	if state.diplomacy.has_pending() and StringName(state.diplomacy.pending_kind) != DiplomacyState.PROPOSAL_TRADE:
		state.diplomacy.pending_kind = &""
		state.diplomacy.pending_from = &""
		state.diplomacy.pending_to = &""
		state.diplomacy.pending_terms = {}
	if state.diplomacy.relation == DiplomacyState.RELATION_TRUCE:
		state.diplomacy.relation = DiplomacyState.RELATION_WAR
	_emit(&"star.solar_fury_started", &"", &"", {"round": state.round_number, "clock_ms": state.match_clock_ms,
		"alliances_broken": broken})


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
	if not String(sdef.required_technology_id).is_empty() and not planet.research.has_completed(sdef.required_technology_id):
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
	elif sdef.role == ShipDefinition.ROLE_INTERCEPTOR:
		var guarded := state.get_planet(target_id)
		if guarded == null or guarded.is_neutral():
			return &"ERR_INVALID_TARGET"
		var guarded_owner := state.owner_participant_of_planet(target_id)
		if guarded_owner == null or guarded_owner.is_eliminated:
			return &"ERR_INVALID_TARGET"
		if guarded_owner.entity_id != owner.entity_id and not state.diplomacy.are_allied(owner.entity_id, guarded_owner.entity_id):
			return &"ERR_INVALID_TARGET"
	elif sdef.role == ShipDefinition.ROLE_CORVETTE or sdef.role == ShipDefinition.ROLE_FRIGATE:
		var enemy_planet := state.get_planet(target_id)
		if enemy_planet == null or enemy_planet.is_neutral() or enemy_planet.entity_id == planet_id:
			return &"ERR_INVALID_TARGET"
		var enemy_owner := state.owner_participant_of_planet(target_id)
		if enemy_owner == null or enemy_owner.is_eliminated or not state.enemies_of(owner.entity_id).has(enemy_owner):
			return &"ERR_INVALID_TARGET"
		if state.diplomacy.truce_active(state.round_number) and not state.is_multi():
			return &"ERR_TREATY_ACTIVE"
	elif sdef.role == ShipDefinition.ROLE_CARGO:
		if body == null or body.owner_participant_id != owner.entity_id:
			return &"ERR_INVALID_TARGET"
		if catalog.minor_body(body.definition_id).yield_per_round <= 0:
			return &"ERR_INVALID_TARGET"
	elif sdef.role == ShipDefinition.ROLE_MINE:
		if body == null or body.mine_owner_id == owner.entity_id:
			return &"ERR_INVALID_TARGET"
		if body.is_claimed() and body.owner_participant_id != owner.entity_id:
			return &"ERR_INVALID_TARGET"
	else:
		var target_planet := state.get_planet(target_id)
		if body == null and (target_planet == null or target_planet.entity_id == planet_id):
			return &"ERR_INVALID_TARGET"
	if not planet.wallet.can_afford(EconomyRules.ship_costs(sdef, catalog, state, planet)):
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
		GameCommand.RESEARCH_PAUSE:
			required = {"planet_id": TYPE_STRING}
	if cmd.command_type == GameCommand.DIPLO_PROPOSE and String(cmd.payload.get("kind", "")) == String(DiplomacyState.PROPOSAL_TRADE):
		required = {"kind": TYPE_STRING, "give_resource": TYPE_STRING, "give_amount": TYPE_INT,
			"get_resource": TYPE_STRING, "get_amount": TYPE_INT}
	var optional := {}
	if cmd.command_type == GameCommand.FIRE:
		optional = {"target_hint_id": true, "ammo_id": true}
	elif cmd.command_type == GameCommand.REPAIR:
		optional = {"structure_id": true}
	elif cmd.command_type == GameCommand.DIPLO_PROPOSE or cmd.command_type == GameCommand.DIPLO_DECLARE_WAR:
		optional = {"to_participant_id": true}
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
		GameCommand.RESEARCH_PAUSE:
			var planet := state.get_planet(StringName(p["planet_id"]))
			if planet == null:
				return &"ERR_ENTITY_NOT_FOUND"
			if planet.entity_id != actor.home_planet_id:
				return &"ERR_NOT_OWNER"
			if String(planet.research.active_technology_id).is_empty():
				return &"ERR_REQUIREMENT_NOT_MET"
			return &""
		GameCommand.DIPLO_PROPOSE when StringName(p["kind"]) == DiplomacyState.PROPOSAL_TRADE:
			# Economia de moeda única: não há o que trocar.
			if ResourceWalletState.UNIFIED:
				return &"ERR_REQUIREMENT_NOT_MET"
			return trade_block_reason(actor.entity_id, p)
		GameCommand.DIPLO_PROPOSE when StringName(p["kind"]) == DiplomacyState.PROPOSAL_ALLIANCE:
			return alliance_block_reason(actor.entity_id, StringName(p.get("to_participant_id", "")))
		GameCommand.DIPLO_DECLARE_WAR when not String(p.get("to_participant_id", "")).is_empty():
			# Romper aliança (com vários participantes).
			if not state.diplomacy.are_allied(actor.entity_id, StringName(p["to_participant_id"])):
				return &"ERR_REQUIREMENT_NOT_MET"
			return &""
		GameCommand.DIPLO_PROPOSE:
			var d := state.diplomacy
			if state.is_multi():
				return &"ERR_REQUIREMENT_NOT_MET"  # trégua bilateral só no duelo
			if StringName(p["kind"]) != DiplomacyState.PROPOSAL_TRUCE:
				return &"ERR_INVALID_PAYLOAD"
			if state.is_solar_fury():
				return &"ERR_SOLAR_FURY"
			if d.has_pending() or d.relation != DiplomacyState.RELATION_WAR:
				return &"ERR_REQUIREMENT_NOT_MET"
			if state.round_number < d.next_proposal_round:
				return &"ERR_COOLDOWN"
			return &""
		GameCommand.DIPLO_RESPOND:
			var d := state.diplomacy
			if not d.has_pending() or d.pending_from == actor.entity_id:
				return &"ERR_REQUIREMENT_NOT_MET"
			if not String(d.pending_to).is_empty() and d.pending_to != actor.entity_id:
				return &"ERR_NOT_ACTIVE_PARTICIPANT"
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
			if state.is_solar_fury():
				return &"ERR_SOLAR_FURY"  # mata-mata: sem reparo de núcleo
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
			if not String(planet.research.active_technology_id).is_empty() and not planet.research.paused:
				return &"ERR_LIMIT_REACHED"
			if planet.research.active_technology_id == tech.definition_id:
				return &"ERR_REQUIREMENT_NOT_MET"
			if not String(tech.required_structure_id).is_empty() and not planet.has_structure(tech.required_structure_id):
				return &"ERR_REQUIREMENT_NOT_MET"
			for pre in tech.prerequisites:
				if not planet.research.has_completed(StringName(pre)):
					return &"ERR_REQUIREMENT_NOT_MET"
			if not planet.research.shelved.has(String(tech.definition_id)) and not planet.wallet.can_afford(EconomyRules.research_start_costs(tech)):
				return &"ERR_INSUFFICIENT_RESOURCE"
			return &""
	return &"ERR_INVALID_PAYLOAD"


func _apply(cmd: GameCommand) -> void:
	var actor := state.active_participant()
	var p := cmd.payload
	match cmd.command_type:
		GameCommand.PASS:
			_emit(&"turn.passed", actor.entity_id, &"", {})
		GameCommand.RESEARCH_PAUSE:
			var r := state.get_planet(StringName(p["planet_id"])).research
			r.paused = not r.paused
			_emit(&"research.paused" if r.paused else &"research.resumed", actor.home_planet_id, &"",
				{"technology_id": String(r.active_technology_id), "progress": r.progress})
		GameCommand.DIPLO_PROPOSE when StringName(p["kind"]) == DiplomacyState.PROPOSAL_TRADE:
			var d := state.diplomacy
			var to := _trade_partner(actor.entity_id, p)
			d.pending_kind = DiplomacyState.PROPOSAL_TRADE
			d.pending_from = actor.entity_id
			d.pending_to = to
			d.pending_round = state.round_number
			d.pending_terms = {"give_resource": String(p["give_resource"]), "give_amount": int(p["give_amount"]),
				"get_resource": String(p["get_resource"]), "get_amount": int(p["get_amount"])}
			d.history.append({"round": state.round_number, "kind": "proposed_trade", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.proposed", actor.entity_id, to, {"kind": "trade", "terms": d.pending_terms.duplicate()})
		GameCommand.DIPLO_RESPOND when state.diplomacy.pending_kind == DiplomacyState.PROPOSAL_TRADE:
			_respond_trade(actor, bool(p["accept"]))
		GameCommand.DIPLO_PROPOSE when StringName(p["kind"]) == DiplomacyState.PROPOSAL_ALLIANCE:
			var d := state.diplomacy
			var to := StringName(p["to_participant_id"])
			d.pending_kind = DiplomacyState.PROPOSAL_ALLIANCE
			d.pending_from = actor.entity_id
			d.pending_to = to
			d.pending_round = state.round_number
			d.history.append({"round": state.round_number, "kind": "proposed_alliance", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.proposed", actor.entity_id, to, {"kind": "alliance"})
		GameCommand.DIPLO_RESPOND when state.diplomacy.pending_kind == DiplomacyState.PROPOSAL_ALLIANCE:
			var d := state.diplomacy
			var accept := bool(p["accept"])
			var from := d.pending_from
			d.pending_kind = &""
			d.pending_from = &""
			d.pending_to = &""
			# Recusa (ou outra aliança que fecharia o jogo entre aliados) só esfria a proposta.
			if accept and alliance_block_reason(from, actor.entity_id, true) == &"":
				d.add_alliance(from, actor.entity_id)
				d.history.append({"round": state.round_number, "kind": "allied", "actor": String(actor.entity_id)})
				_emit(&"diplomacy.alliance_formed", actor.entity_id, from, {})
			else:
				d.next_alliance_round = state.round_number + 2
				d.history.append({"round": state.round_number, "kind": "rejected_alliance", "actor": String(actor.entity_id)})
				_emit(&"diplomacy.proposal_rejected", actor.entity_id, from, {"kind": "alliance"})
		GameCommand.DIPLO_DECLARE_WAR when not String(p.get("to_participant_id", "")).is_empty():
			var d := state.diplomacy
			var other := StringName(p["to_participant_id"])
			d.remove_alliance(actor.entity_id, other)
			d.next_alliance_round = state.round_number + DiplomacyState.ALLIANCE_COOLDOWN_ROUNDS
			d.history.append({"round": state.round_number, "kind": "alliance_broken", "actor": String(actor.entity_id)})
			_emit(&"diplomacy.alliance_broken", actor.entity_id, other, {})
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
			planet.wallet.debit(EconomyRules.ship_costs(sdef, catalog, state, planet))
			var ship := _make_ship(planet, sdef, StringName(p["target_body_id"]), actor.entity_id)
			state.ships.append(ship)
			_emit(&"fleet.launched", planet.entity_id, ship.entity_id, {"definition_id": String(sdef.definition_id),
				"target_body_id": String(ship.target_body_id), "arrival_round": ship.arrival_round})
		GameCommand.SURRENDER:
			actor.is_eliminated = true
			_emit(&"faction.surrendered", actor.entity_id, actor.faction_id, {})
			var alive := state.others_alive(actor.entity_id)
			if state.ai_coalition:
				_check_coalition_end(MatchResult.REASON_SURRENDER)
			elif alive.size() == 1:
				_finish(MatchResult.OUTCOME_VICTORY, alive[0].entity_id, MatchResult.REASON_SURRENDER)
			else:
				_check_alliance_victory()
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
			if EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_OVERCHARGE, state.round_number) != null:
				_consume_ability(planet, StructureDefinition.ABILITY_OVERCHARGE)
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
			var r := planet.research
			if not String(r.active_technology_id).is_empty():
				# Projeto pausado vai para a prateleira com o progresso (retoma sem novo custo).
				r.shelved[String(r.active_technology_id)] = r.progress
			var key := String(tech.definition_id)
			var resumed := r.shelved.has(key)
			if resumed:
				r.progress = int(r.shelved[key])
				r.shelved.erase(key)
			else:
				planet.wallet.debit(EconomyRules.research_start_costs(tech))
				r.progress = 0
			r.active_technology_id = tech.definition_id
			r.paused = false
			_emit(&"research.started", planet.entity_id, &"", {"technology_id": key, "resumed": resumed, "progress": r.progress})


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
	s.hull = sdef.hull_points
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
	# Doutrina (Sitiante +10%) e Paiol de cerco pronto (sobrecarga do próximo disparo).
	var dmg_pct := EconomyRules.mod(catalog, state, planet, FactionArchetype.MOD_DAMAGE_PCT)
	var over := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_OVERCHARGE, state.round_number)
	if over != null:
		dmg_pct += catalog.structure(over.definition_id).ability_value
	if dmg_pct != 0:
		proj.damage = maxi(1, EconomyRules.apply_pct(proj.damage, dmg_pct))
	if state.is_solar_fury():
		proj.damage = int(round(float(proj.damage) * solar_fury_damage_mult()))
	proj.damage_type = CombatRules.damage_type_of(wdef, ammo)
	proj.drag_factor = wdef.drag_factor
	proj.shield_bypass_pct = wdef.shield_bypass_pct
	proj.structure_share_pct = wdef.structure_share_pct
	proj.splash_pct = wdef.splash_pct
	proj.splash_radius_slots = wdef.splash_radius_slots
	proj.proximity_fuse_uw = wdef.proximity_fuse_uw
	proj.emp_rounds = wdef.emp_rounds
	proj.gravity_well_um = wdef.gravity_well_um
	proj.gravity_well_rounds = wdef.gravity_well_rounds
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
						"fraction": simulator.hit_fraction, "position": simulator.hit_position, "velocity": simulator.hit_velocity})
				ProjectileSimulator.Step.OUT_OF_BOUNDS:
					removed.append(proj)
					_emit(&"projectile.out_of_bounds", proj.owner_participant_id, proj.entity_id, {}, tick, 1.0)
				ProjectileSimulator.Step.EXPIRED:
					removed.append(proj)
					_emit(&"projectile.expired", proj.owner_participant_id, proj.entity_id, {}, tick, 1.0)
					_open_gravity_well(proj, proj.position_uw, tick)
		state.phase = MatchState.Phase.RESOLVING_STEP_EVENTS
		_resolve_interceptions(tick, hits, removed)
		for h in hits:
			_resolve_impact(h, tick)
			removed.append(h["projectile"])
			_open_gravity_well(h["projectile"], h["position"], tick)
		for r in removed:
			state.projectiles.erase(r)
		state.simulation_tick += 1
		if (state.simulation_tick - _playback.start_tick) % _playback.sample_every == 0:
			_capture_frame()
		if _incursion_tracking():
			_check_incursion_contact(state.simulation_tick)
			if state.is_finished():
				break
		if _check_black_hole_capture(state.simulation_tick):
			_check_core_termination(MatchResult.REASON_BLACK_HOLE)
			if state.is_finished():
				break
		if not hits.is_empty():
			state.phase = MatchState.Phase.CHECKING_TERMINATION
			_check_core_termination()
			if state.is_finished():
				break
		state.phase = MatchState.Phase.ADVANCING_TIME
	if not state.is_finished() and not state.incursions.is_empty():
		_incursion_end_of_turn()
	_capture_frame()
	_playback.end_tick = state.simulation_tick


## Projetor de singularidade: o fim do projétil abre um poço gravitacional que entra no simulador
## no início da rodada seguinte (a prévia da rodada atual continua exata) e dura `gravity_well_rounds`.
func _open_gravity_well(proj: ProjectileState, pos: Vector2, tick: int) -> void:
	if proj.gravity_well_um <= 0.0:
		return
	var w := {"position": CanonicalJson.vec_to_array(pos), "mass_um": proj.gravity_well_um,
		"owner": String(proj.owner_participant_id), "start_round": state.round_number + 1,
		"end_round": state.round_number + proj.gravity_well_rounds}
	state.gravity_wells.append(w)
	_emit(&"combat.gravity_well_opened", proj.owner_participant_id, proj.entity_id, {"position_uw": w["position"],
		"start_round": w["start_round"], "end_round": w["end_round"]}, tick, 1.0)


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
			var reach := defense.intercept_range_uw if defense != null else PATROL_INTERCEPT_RANGE_UW
			if defense == null and patrol_count(planet) == 0:
				continue
			if owner != null and state.diplomacy.are_allied(owner.entity_id, proj.owner_participant_id):
				continue
			var center := state.planet_position(planet.entity_id, tick + 1)
			if proj.position_uw.distance_to(center) - planet.radius_uw > reach:
				continue
			var cost := {EconomyRules.ENERGY: defense.intercept_energy_cost if defense != null else 0}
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
	var best: StructureDefinition = null
	for s in planet.operational_structures():
		var d := catalog.structure(s.definition_id)
		if d != null and d.is_interceptor() and (best == null or d.intercept_range_uw > best.intercept_range_uw):
			best = d
	return best


## Redução passiva de dano de impacto pelo tipo (blindagem reativa, campo de dispersão), até 50%.
func damage_reduction_pct(planet: PlanetState, damage_type: StringName) -> int:
	var pct := 0
	for s in planet.operational_structures():
		var d := catalog.structure(s.definition_id)
		if d != null and d.damage_reduction_pct > 0 and d.damage_reduction_types.has(String(damage_type)):
			pct += d.damage_reduction_pct
	return mini(pct, 50)


func _resolve_impact(hit: Dictionary, tick: int) -> void:
	var proj: ProjectileState = hit["projectile"]
	var body_id: StringName = hit["body"]
	var planet := state.get_planet(body_id)
	var payload := {"body_id": String(body_id), "position_uw": CanonicalJson.vec_to_array(hit["position"]), "damage": 0}
	var dealt := 0
	if planet != null and planet.is_neutral() and not IncursionRules.is_rogue_planet(state, body_id):
		# Planeta neutro: obstáculo inerte; só marca a cratera (errantes da fenda levam dano).
		var npdef := catalog.planet(planet.definition_id)
		var ncenter := state.body_position(body_id, tick, hit["fraction"])
		var nwhere := PlanetSurface.impact_slot(ncenter, hit["position"], planet.build_slots, npdef.rotation_period_ticks, tick, hit["fraction"])
		_add_crater(planet, float(nwhere["local_angle"]), proj.damage)
	elif planet != null and proj.interceptable and planet.combat.decoy_charges > 0 \
			and state.owner_participant_of_planet(planet.entity_id) != null \
			and state.owner_participant_of_planet(planet.entity_id).entity_id != proj.owner_participant_id:
		# Isca: o míssil/foguete persegue o chamariz e detona fora do planeta.
		planet.combat.decoy_charges -= 1
		payload["decoyed"] = true
		_emit(&"projectile.decoyed", planet.entity_id, proj.entity_id, {"charges_left": planet.combat.decoy_charges}, tick, hit["fraction"])
		_emit(&"projectile.impact_resolved", proj.entity_id, body_id, payload, tick, hit["fraction"])
		_playback.impacts.append({"tick": tick, "position": hit["position"], "body_id": body_id,
			"projectile_id": proj.entity_id, "damage": 0, "kind": "intercept"})
		return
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
		var passive := damage_reduction_pct(planet, proj.damage_type)
		if passive > 0:
			var before := dmg
			dmg = maxi(1, dmg * (100 - passive) / 100)
			payload["countermeasure_reduced"] = before - dmg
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
		var rogue := IncursionRules.entry_for_planet(state, planet.entity_id)
		if IncursionRules.entry_active(rogue):
			# Incursão: o impacto empurra o planeta errante (o escudo não segura o momento).
			var dv := IncursionRules.impact_delta_v(catalog, planet, proj, hit.get("velocity", proj.velocity_uw_s))
			if dv.length_squared() > 0.0:
				state.orbit_of_body(planet.entity_id).add_impulse(tick, dv)
				simulator.invalidate_frames()
				rogue["deflection_uw_s"] = float(rogue["deflection_uw_s"]) + dv.length()
				payload["deflection_uw_s"] = snappedf(dv.length(), 0.001)
		_after_planet_damage(planet, proj.owner_participant_id, int(res["core"]), res["structures"])
	elif body_id == state.star.entity_id:
		dealt = _damage_star(proj, hit, tick, payload)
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
		"projectile_id": proj.entity_id, "damage": dealt, "kind": "star" if body_id == state.star.entity_id else "impact"})


# ---------------------------------------------------------------- Estrela destrutível

## Bombardeio da estrela: tira integridade; ao zerar, colapsa em buraco negro no próprio tick.
## Depois do colapso, o que cai no horizonte simplesmente some.
func _damage_star(proj: ProjectileState, hit: Dictionary, tick: int, payload: Dictionary) -> int:
	var star := state.star
	if star.is_black_hole():
		payload["absorbed"] = true
		return 0
	var loss := mini(star.integrity, proj.damage)
	star.integrity -= loss
	payload["star_damage"] = loss
	payload["star_integrity"] = star.integrity
	_emit(&"star.damaged", proj.owner_participant_id, star.entity_id, {"damage": loss, "integrity": star.integrity}, tick, hit["fraction"])
	if star.integrity <= 0:
		_collapse_star(proj.owner_participant_id, tick)
	return loss


func _collapse_star(by: StringName, tick: int) -> void:
	var star := state.star
	star.integrity = 0
	star.collapsed_tick = tick + 1
	if star.original_radius_uw <= 0.0:
		star.original_radius_uw = star.radius_uw
	star.radius_uw = star.original_radius_uw * StarCollapseRules.HORIZON_FRACTION
	star.mass_um *= StarCollapseRules.MASS_FACTOR
	simulator.set_body(star.entity_id, scenario.gravitational_constant * star.mass_um, star.radius_uw)
	var alive := 0
	for p in state.participants:
		if not p.is_eliminated:
			alive += 1
	# Toda órbita da estrela vira espiral a partir do tick seguinte (contínua com a circular).
	for o in state.orbits:
		if o.parent_body_id != star.entity_id or o.is_incursion():
			continue
		o.decay_t0 = star.collapsed_tick
		o.decay_ticks = StarCollapseRules.decay_ticks(state, o.semi_major_axis_uw, alive)
	simulator.invalidate_frames()
	_emit(&"star.collapsed", by, star.entity_id, {"horizon_uw": snappedf(star.radius_uw, 0.01), "mass_um": star.mass_um}, tick, 1.0)
	if _playback != null:
		_playback.impacts.append({"tick": tick, "position": star.position_uw, "body_id": star.entity_id,
		"projectile_id": &"", "damage": 0, "kind": "collapse"})


## Captura pelo buraco negro (uma vez por tick): planetas engolidos perdem o núcleo.
func _check_black_hole_capture(tick: int) -> bool:
	var star := state.star
	if not star.is_black_hole() or tick <= star.collapsed_tick:
		return false
	var any_core := false
	var bodies := []
	for p in state.planets:
		bodies.append([p.entity_id, p.radius_uw, p])
	for b in state.minor_bodies:
		bodies.append([b.entity_id, b.radius_uw, null])
	for e in bodies:
		var id: StringName = e[0]
		if star.is_consumed(id):
			continue
		var o := state.orbit_of_body(id)
		if o == null or not o.is_decaying():
			continue
		if OrbitalModel.radius_at(o, tick) > StarCollapseRules.capture_radius(state, float(e[1])):
			continue
		star.consumed[String(id)] = tick
		simulator.set_body(id, 0.0, 0.0)
		var planet: PlanetState = e[2]
		if planet != null:
			planet.combat.core = 0
			planet.combat.shield = 0
			if state.owner_participant_of_planet(id) != null:
				any_core = true
		else:
			var mb := state.get_minor_body(id)
			if mb != null:
				mb.owner_participant_id = &""
				mb.control_streak = 0
		_emit(&"body.consumed", star.entity_id, id, {}, tick, 0.0)
		if _playback != null:
			_playback.impacts.append({"tick": tick, "position": star.position_uw, "body_id": id,
			"projectile_id": &"", "damage": 0, "kind": "consumed"})
	return any_core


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

## `reason`: motivo a usar no encerramento (colisão da incursão); vazio = núcleo destruído.
func _check_core_termination(reason: StringName = &"") -> void:
	# Errantes com o núcleo zerado (armas, evento, buraco negro) se estilhaçam antes do balanço.
	if not state.incursions.is_empty():
		_check_rogue_destroyed(state.simulation_tick)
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
		if IncursionRules.is_active(state) and String(part.entity_id) == String(state.incursion["invader"]):
			_end_incursion(IncursionRules.STATUS_DESTROYED, &"", state.simulation_tick)
		# O alvo caiu por outra mão: os errantes rumo a ele param onde estão.
		for e in IncursionRules.threats_to(state, part.home_planet_id):
			_end_entry(e, IncursionRules.STATUS_TARGET_LOST, part.home_planet_id, state.simulation_tick)
	var why := reason if not String(reason).is_empty() else MatchResult.REASON_CORE_DESTROYED
	if state.ai_coalition:
		_check_coalition_end(why)
		return
	if alive.size() == 1:
		if _defer_end(why):
			return
		_finish(MatchResult.OUTCOME_VICTORY, alive[0].entity_id, why)
	elif alive.is_empty() and reason == MatchResult.REASON_INCURSION_IMPACT:
		# O intruso cumpriu a missão: o alvo foi despedaçado junto com ele.
		_finish(MatchResult.OUTCOME_VICTORY, StringName(state.incursion["invader"]), reason)
	elif alive.is_empty():
		_finish(MatchResult.OUTCOME_DRAW, &"", MatchResult.REASON_SIMULTANEOUS)
	else:
		_check_alliance_victory()


func _check_round_limit() -> void:
	if state.round_number < max_rounds():
		return
	if _victory_kind() == MatchModeDefinition.VICTORY_SURVIVAL:
		for part in state.participants:
			if not part.is_ai() and not part.is_eliminated:
				_finish(MatchResult.OUTCOME_VICTORY, part.entity_id, MatchResult.REASON_SURVIVED)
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
		MatchModeDefinition.VICTORY_ECONOMY:
			return [int(part.score.get(ScoreRules.ECONOMY, 0)), core_pm, score]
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


func _finish(outcome: StringName, winner: StringName, reason: StringName, co_winners: Array = []) -> void:
	var r := MatchResult.new()
	r.co_winner_ids = co_winners.duplicate()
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
	if d.has_pending() and d.pending_from != ending.entity_id and (String(d.pending_to).is_empty() or d.pending_to == ending.entity_id):
		d.history.append({"round": state.round_number, "kind": "expired_" + String(d.pending_kind), "actor": String(ending.entity_id)})
		_emit(&"diplomacy.proposal_expired", ending.entity_id, d.pending_from, {})
		if d.pending_kind == DiplomacyState.PROPOSAL_TRADE:
			d.next_trade_round = state.round_number + DiplomacyState.TRADE_COOLDOWN_ROUNDS
		elif d.pending_kind == DiplomacyState.PROPOSAL_ALLIANCE:
			d.next_alliance_round = state.round_number + 2
		else:
			d.next_proposal_round = state.round_number + DiplomacyState.PROPOSAL_COOLDOWN_ROUNDS
		d.pending_kind = &""
		d.pending_from = &""
		d.pending_to = &""
		d.pending_terms = {}
	_emit(&"turn.ended", ending.entity_id, &"", {})
	_check_solar_fury()
	# Pula eliminados antes de decidir se a rodada fecha: se o último da ordem saiu, a rodada
	# precisa fechar ao passar por ele (senão a vez volta ao primeiro e a rodada nunca termina).
	var next := state.active_participant_index + 1
	while next < state.participants.size() and state.participants[next].is_eliminated:
		next += 1
	if next >= state.participants.size():
		_round_upkeep()
		state.state_revision += 1
		if state.is_finished():
			return
		state.round_number += 1
		next = 0
		var open_wells := []
		for w in state.gravity_wells:
			if int(w["end_round"]) >= state.round_number:
				open_wells.append(w)
		state.gravity_wells = open_wells
		sync_event_masses()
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
	# 2b. Fúria solar: a tempestade carrega os planetas de Energia.
	if state.is_solar_fury():
		for planet: PlanetState in planets:
			var surge := planet.wallet.credit(EconomyRules.ENERGY, SOLAR_FURY_ENERGY_PER_ROUND)
			planet.combat.shield = 0
			_emit(&"economy.solar_surge", planet.entity_id, &"", {"amount": surge})
	# 3. Habilidades periódicas: Banco de Capacitores libera Energia.
	for planet: PlanetState in planets:
		var bank := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_ENERGY_RELEASE, state.round_number)
		if bank != null:
			var amount := planet.wallet.credit(EconomyRules.ENERGY, catalog.structure(bank.definition_id).ability_value)
			_consume_ability(planet, StructureDefinition.ABILITY_ENERGY_RELEASE)
			_emit(&"economy.energy_released", planet.entity_id, bank.entity_id, {"amount": amount})
		# Doca de pilhagem: Metal periódico. Ressonador cristalino: escudo restaurado de uma vez.
		var dock := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_METAL_RELEASE, state.round_number)
		if dock != null:
			var got := planet.wallet.credit(EconomyRules.METAL, catalog.structure(dock.definition_id).ability_value)
			_consume_ability(planet, StructureDefinition.ABILITY_METAL_RELEASE)
			_emit(&"economy.metal_released", planet.entity_id, dock.entity_id, {"amount": got})
		var res := EconomyRules.ready_ability(catalog, planet, StructureDefinition.ABILITY_SHIELD_BURST, state.round_number)
		if res != null and planet.combat.shield < planet.combat.shield_max and not state.is_solar_fury():
			var add := mini(catalog.structure(res.definition_id).ability_value, planet.combat.shield_max - planet.combat.shield)
			planet.combat.shield += add
			_consume_ability(planet, StructureDefinition.ABILITY_SHIELD_BURST)
			_emit(&"planet.shield_burst", planet.entity_id, res.entity_id, {"amount": add, "shield": planet.combat.shield})
	# 4. Recarga de escudos (após uma rodada sem dano; consome Energia; bloqueada por vulcanismo ativo).
	for planet: PlanetState in planets:
		var c := planet.combat
		if CombatRules.shield_recharge_eligible(c, state.round_number) and not EconomyRules.shield_recharge_blocked(catalog, state, planet) \
				and not is_emp_active(planet) and not state.is_solar_fury():
			var cost := EconomyRules.shield_recharge_cost(catalog, state, planet, scenario)
			if planet.wallet.can_afford(cost):
				planet.wallet.debit(cost)
				var amount := mini(EconomyRules.shield_recharge_for(catalog, planet, scenario), c.shield_max - c.shield)
				c.shield += amount
				_emit(&"planet.shield_recharged", planet.entity_id, planet.entity_id, {"amount": amount, "shield": c.shield})
	# 4b. Reparador automático: integridade para a estrutura operacional mais avariada.
	for planet: PlanetState in planets:
		var amount := 0
		for st in planet.operational_structures():
			amount += catalog.structure(st.definition_id).auto_repair_per_round
		if amount <= 0:
			continue
		var worst: StructureState = null
		for st in planet.structures:
			if st.is_destroyed() or not st.is_complete() or st.integrity >= st.integrity_max:
				continue
			if worst == null or st.integrity * worst.integrity_max < worst.integrity * st.integrity_max:
				worst = st
		if worst != null:
			var healed := mini(amount, worst.integrity_max - worst.integrity)
			worst.integrity += healed
			_emit(&"structure.auto_repaired", planet.entity_id, worst.entity_id, {"amount": healed, "integrity": worst.integrity})
	# 5. Pesquisa (efeito vale a partir da rodada seguinte).
	for planet: PlanetState in planets:
		var r := planet.research
		if String(r.active_technology_id).is_empty() or r.paused:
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
		planet.combat.intercept_charges = EconomyRules.intercept_charges_for(catalog, planet) + patrol_count(planet)
		planet.combat.decoy_charges = EconomyRules.decoy_charges_for(catalog, planet)
		if state.is_solar_fury():
			planet.combat.intercept_charges = 0
			planet.combat.decoy_charges = 0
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
		_check_economy_victory()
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
	planet.combat.decoy_charges += sdef.decoy_charges_per_round


func _resolve_ship_arrivals() -> void:
	_resolve_stationed_ships()
	var arriving: Array[ShipState] = []
	for s in state.ships:
		if not s.is_stationed() and s.arrival_round <= state.round_number + 1:
			arriving.append(s)
	arriving.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for ship in arriving:
		state.ships.erase(ship)
		var sdef := catalog.ship(ship.definition_id)
		var owner := state.get_participant(ship.owner_participant_id)
		var body := state.get_minor_body(ship.target_body_id)
		var target_planet := state.get_planet(ship.target_body_id)
		if owner == null or owner.is_eliminated:
			continue
		if body != null and not String(body.mine_owner_id).is_empty() and body.mine_owner_id != owner.entity_id:
			# Mina orbital: destrói a nave inimiga que chega e se consome.
			var mine_owner := body.mine_owner_id
			body.mine_owner_id = &""
			_emit(&"fleet.ship_destroyed", mine_owner, ship.entity_id, {"definition_id": String(ship.definition_id), "by": "orbital_mine",
				"body_id": String(body.entity_id)})
			continue
		if target_planet != null:
			if sdef.role == ShipDefinition.ROLE_INTERCEPTOR:
				# Interceptador chega ao planeta guardado e entra em patrulha.
				var guard_owner := state.owner_participant_of_planet(target_planet.entity_id)
				if guard_owner == null or guard_owner.is_eliminated or (guard_owner.entity_id != owner.entity_id \
						and not state.diplomacy.are_allied(owner.entity_id, guard_owner.entity_id)):
					_emit(&"fleet.ship_lost", owner.entity_id, ship.entity_id, {"reason": "not_friendly"})
					continue
				_station(ship, sdef, target_planet)
				_emit(&"fleet.patrol_started", owner.entity_id, target_planet.entity_id, {"ship_id": String(ship.entity_id),
					"until_round": ship.stationed_until_round})
				continue
			var hostile := _hostile_to_planet(owner.entity_id, target_planet)
			# Nave sobre planeta hostil: interceptadores em patrulha e defesas automáticas podem abatê-la.
			if hostile and not _survives_defenses(ship, target_planet):
				continue
			if sdef.role == ShipDefinition.ROLE_CORVETTE:
				_corvette_attack(ship, sdef, owner, target_planet)
				continue
			if sdef.role == ShipDefinition.ROLE_FRIGATE:
				if not hostile:
					_emit(&"fleet.ship_lost", owner.entity_id, ship.entity_id, {"reason": "not_hostile"})
					continue
				_corvette_attack(ship, sdef, owner, target_planet)
				_station(ship, sdef, target_planet)
				_emit(&"fleet.siege_started", owner.entity_id, target_planet.entity_id, {"ship_id": String(ship.entity_id),
					"until_round": ship.stationed_until_round, "hull": ship.hull})
				continue
			owner.intel_until_round = maxi(owner.intel_until_round, state.round_number + sdef.intel_rounds)
			owner.add_score(ScoreRules.EXPLORATION, ScoreRules.PER_SURVEY)
			_emit(&"fleet.intel_gathered", owner.entity_id, target_planet.entity_id, {"until_round": owner.intel_until_round})
			continue
		if body == null:
			continue
		var bdef := catalog.minor_body(body.definition_id)
		if sdef.role == ShipDefinition.ROLE_MINE:
			body.mine_owner_id = owner.entity_id
			_emit(&"body.mine_laid", owner.entity_id, body.entity_id, {})
		elif sdef.role == ShipDefinition.ROLE_CARGO:
			if body.owner_participant_id != owner.entity_id:
				_emit(&"fleet.ship_lost", owner.entity_id, ship.entity_id, {"reason": "contested"})
				continue
			var home := state.get_planet(owner.home_planet_id)
			var amount := (bdef.yield_per_round + body.bonus_yield) * sdef.cargo_rounds
			var got := home.wallet.credit(bdef.yield_resource_id, amount)
			_emit(&"fleet.cargo_delivered", owner.entity_id, body.entity_id, {"resource_id": String(bdef.yield_resource_id), "amount": got})
		elif sdef.role == ShipDefinition.ROLE_PROBE:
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


## Planeta com dono inimigo de `owner_id` (aliados e planetas neutros não contam).
func _hostile_to_planet(owner_id: StringName, planet: PlanetState) -> bool:
	var victim := state.owner_participant_of_planet(planet.entity_id)
	return victim != null and victim.entity_id != owner_id and state.enemies_of(owner_id).has(victim)


## Nave em posição (cerco ou patrulha): volta à lista de naves presa ao planeta.
func _station(ship: ShipState, sdef: ShipDefinition, planet: PlanetState) -> void:
	ship.stationed_until_round = state.round_number + sdef.station_rounds
	ship.end_uw = state.body_position(planet.entity_id, state.simulation_tick)
	if not state.ships.has(ship):
		state.ships.append(ship)


## Interceptadores em patrulha no planeta que são hostis ao dono da nave, em ordem estável.
func _patrol_defenders(planet: PlanetState, hostile_owner: StringName) -> Array[ShipState]:
	var out: Array[ShipState] = []
	for s in state.ships:
		if not s.is_stationed() or s.target_body_id != planet.entity_id or s.owner_participant_id == hostile_owner:
			continue
		if catalog.ship(s.definition_id).role != ShipDefinition.ROLE_INTERCEPTOR:
			continue
		if state.enemies_of(s.owner_participant_id).has(state.get_participant(hostile_owner)):
			out.append(s)
	out.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	return out


## Interceptadores amigos em patrulha no planeta (dono ou aliados): cada um soma 1 carga de interceptação.
func patrol_count(planet: PlanetState) -> int:
	var owner := state.owner_participant_of_planet(planet.entity_id)
	if owner == null:
		return 0
	var n := 0
	for s in state.ships:
		if s.is_stationed() and s.target_body_id == planet.entity_id \
				and catalog.ship(s.definition_id).role == ShipDefinition.ROLE_INTERCEPTOR \
				and (s.owner_participant_id == owner.entity_id or state.diplomacy.are_allied(s.owner_participant_id, owner.entity_id)):
			n += 1
	return n


## Combate de chegada ou de cerco: interceptadores trocam-se pelo casco da nave (cada um tira
## `attack_damage` e é perdido); depois cada carga do antiaéreo tira 1. Devolve se a nave sobrevive.
func _survives_defenses(ship: ShipState, planet: PlanetState) -> bool:
	var hull := ship.hull if ship.hull > 0 else catalog.ship(ship.definition_id).hull_points
	for guard in _patrol_defenders(planet, ship.owner_participant_id):
		if hull <= 0:
			break
		hull -= catalog.ship(guard.definition_id).attack_damage
		state.ships.erase(guard)
		_emit(&"fleet.ship_destroyed", guard.owner_participant_id, guard.entity_id, {"definition_id": String(guard.definition_id),
			"by": "dogfight", "against": String(ship.entity_id)})
		if hull <= 0:
			state.ships.erase(ship)
			_emit(&"fleet.ship_destroyed", guard.owner_participant_id, ship.entity_id, {"definition_id": String(ship.definition_id), "by": "interceptor"})
			return false
	var defense := _interceptor_of(planet)
	if defense != null:
		while hull > 0 and planet.combat.intercept_charges > 0:
			planet.combat.intercept_charges -= 1
			hull -= 1
		if hull <= 0:
			state.ships.erase(ship)
			_emit(&"fleet.ship_destroyed", planet.entity_id, ship.entity_id, {"definition_id": String(ship.definition_id), "by": "point_defense"})
			return false
	if hull < ship.hull:
		_emit(&"fleet.ship_damaged", planet.entity_id, ship.entity_id, {"hull": hull})
	ship.hull = hull
	return true


## Naves em posição no fechamento da rodada: a fragata enfrenta as defesas e volta a atacar;
## quem termina o tempo em posição volta à doca (sai do mapa).
func _resolve_stationed_ships() -> void:
	var stationed: Array[ShipState] = []
	for s in state.ships:
		if s.is_stationed():
			stationed.append(s)
	stationed.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for ship in stationed:
		if not state.ships.has(ship):
			continue
		var sdef := catalog.ship(ship.definition_id)
		var owner := state.get_participant(ship.owner_participant_id)
		var planet := state.get_planet(ship.target_body_id)
		var planet_owner := state.owner_participant_of_planet(ship.target_body_id) if planet != null else null
		if owner == null or owner.is_eliminated or planet == null or planet_owner == null or planet_owner.is_eliminated:
			state.ships.erase(ship)
			continue
		if sdef.role == ShipDefinition.ROLE_FRIGATE:
			if not _hostile_to_planet(owner.entity_id, planet):
				state.ships.erase(ship)
				_emit(&"fleet.siege_ended", owner.entity_id, planet.entity_id, {"ship_id": String(ship.entity_id), "reason": "not_hostile"})
				continue
			if not _survives_defenses(ship, planet):
				continue
			_corvette_attack(ship, sdef, owner, planet)
			if state.round_number >= ship.stationed_until_round:
				state.ships.erase(ship)
				_emit(&"fleet.siege_ended", owner.entity_id, planet.entity_id, {"ship_id": String(ship.entity_id), "reason": "done"})
		elif state.round_number >= ship.stationed_until_round:
			state.ships.erase(ship)
			_emit(&"fleet.patrol_ended", owner.entity_id, planet.entity_id, {"ship_id": String(ship.entity_id)})


## Corveta: ataque cinético no slot sob a órbita de chegada (escudo primeiro, como um impacto).
func _corvette_attack(ship: ShipState, sdef: ShipDefinition, owner: ParticipantState, planet: PlanetState) -> void:
	var slot := (state.round_number * 7 + int(String(ship.entity_id).hash() & 0xff)) % maxi(planet.build_slots, 1)
	var res := CombatRules.resolve_planet_impact(catalog, state, planet, sdef.attack_damage, &"kinetic", 0, slot,
		EconomyRules.mod(catalog, state, planet, FactionArchetype.MOD_SHIELD_ABSORB), 0)
	_add_crater(planet, TAU * float(slot) / float(maxi(planet.build_slots, 1)), sdef.attack_damage)
	_after_planet_damage(planet, owner.entity_id, int(res["core"]), res["structures"])
	_emit(&"fleet.corvette_attack", owner.entity_id, planet.entity_id, {"slot": slot, "ship_id": String(ship.entity_id),
		"definition_id": String(ship.definition_id), "shield_damage": res["shield"],
		"core_damage": res["core"], "structures": res["structures"]})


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
		elif chosen.is_mass_event():
			_place_mass_event(ev, chosen, rng)
		elif chosen.effect_kind == DynamicEventDefinition.EFFECT_COSMIC_RIFT:
			# Alvo sorteado no anúncio entre os planetas vivos: o aviso diz quem está na mira.
			var alive := []
			for planet: PlanetState in planets:
				if planet.combat.core > 0:
					alive.append(planet)
			ev.target_id = alive[rng.randi_range(0, alive.size() - 1)].entity_id
			ev.target_slot = rng.randi_range(0, 1)
	state.rng_states["events"] = rng.state
	if ev == null:
		return
	state.dynamic_events.append(ev)
	state.next_event_round = ev.end_round + scenario.event_min_gap_rounds
	_emit(&"dynamic_event.announced", &"", ev.entity_id, {"definition_id": String(chosen.definition_id),
		"start_round": ev.start_round, "end_round": ev.end_round, "target_id": String(ev.target_id), "target_slot": ev.target_slot})


## Anomalia: ponto entre as órbitas dos planetas (raio sorteado). Cometa: entra pela borda da
## região e cruza o sistema perto da estrela durante a duração do evento. Anunciados com posição.
func _place_mass_event(ev: DynamicEventState, ed: DynamicEventDefinition, rng: RandomNumberGenerator) -> void:
	var r_min := INF
	var r_max := 0.0
	for p in state.planets:
		var o := state.orbit_of_body(p.entity_id)
		if o != null:
			r_min = minf(r_min, o.semi_major_axis_uw)
			r_max = maxf(r_max, o.semi_major_axis_uw)
	if r_min == INF:
		r_min = 400.0
		r_max = 900.0
	var ang := rng.randf_range(-PI, PI)
	ev.mass_um = float(ed.effect_value) * 1000.0
	if ed.effect_kind == DynamicEventDefinition.EFFECT_GRAVITY_ANOMALY:
		var r := rng.randf_range(r_min * 0.75, r_max * 1.1)
		ev.position_uw = state.star.position_uw + Vector2.from_angle(ang) * r
		ev.velocity_uw_s = Vector2.ZERO
	else:
		var edge := scenario.region_radius_uw * 0.95
		var start := state.star.position_uw + Vector2.from_angle(ang) * edge
		# Passa ao lado da estrela (deslocamento lateral sorteado), atravessando em `duration_rounds`.
		var miss := rng.randf_range(r_min * 0.35, r_min * 0.8) * (1.0 if rng.randi_range(0, 1) == 0 else -1.0)
		var aim := state.star.position_uw + Vector2.from_angle(ang + PI / 2.0) * miss
		var dir := (aim - start).normalized()
		var seconds := SimConstants.ticks_to_seconds(float(ed.duration_rounds * state.participants.size() * state.turn_physics_ticks))
		ev.position_uw = start
		ev.velocity_uw_s = dir * (edge * 2.0 / maxf(seconds, 1.0))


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
		DynamicEventDefinition.EFFECT_COSMIC_RIFT:
			# Uma fenda por partida, e nunca no modo Incursão (que já tem a sua).
			return state.incursions.is_empty() and mode.incursion_eta_rounds <= 0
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
		DynamicEventDefinition.EFFECT_GRAVITY_ANOMALY, DynamicEventDefinition.EFFECT_COMET:
			e.start_tick = state.simulation_tick
			_emit(&"dynamic_event.mass_appeared", e.entity_id, &"", {"definition_id": String(e.definition_id),
				"position_uw": CanonicalJson.vec_to_array(e.position_uw), "mass_um": e.mass_um})
		DynamicEventDefinition.EFFECT_COSMIC_RIFT:
			var target := state.get_planet(e.target_id)
			if target == null or target.combat.core <= 0:
				return
			var rogue := IncursionRules.spawn_rogue(state, catalog, scenario, {"kind": IncursionRules.KIND_EVENT,
				"target": e.target_id, "eta_rounds": IncursionRules.EVENT_ETA_ROUNDS, "side": 1.0 if e.target_slot == 0 else -1.0,
				"impact_frac": IncursionRules.EVENT_IMPACT_FRAC, "blocking": false, "thrusters": 1})
			_rebuild_simulator()
			_emit(&"incursion.rift_opened", e.entity_id, e.target_id, {"planet": rogue["planet"], "kind": rogue["kind"],
				"rift": rogue["rift"], "eta_tick": rogue["eta_tick"]})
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


# ---------------------------------------------------------------- Comércio (DIPLOMACIA P1)

## Destinatário da proposta: o indicado (vários participantes) ou o adversário do duelo.
func _trade_partner(from: StringName, p: Dictionary) -> StringName:
	var to := StringName(p.get("to_participant_id", ""))
	if String(to).is_empty():
		var opp := state.opponent_of(from)
		to = opp.entity_id if opp != null else &""
	return to


## Motivo pelo qual a proposta de comércio não pode ser feita ("" = pode).
## Motivo pelo qual `from` não pode propor aliança a `to` ("" = pode). `on_accept`: revalida na resposta
## (a proposta pendente não conta). Só com 3+ participantes, fora da coalizão, e nunca a aliança que
## deixaria todos os vivos aliados entre si (a vitória conjunta vem de vencer os outros).
func alliance_block_reason(from: StringName, to: StringName, on_accept: bool = false) -> StringName:
	var d := state.diplomacy
	if not state.is_multi() or state.ai_coalition:
		return &"ERR_REQUIREMENT_NOT_MET"
	if state.is_solar_fury():
		return &"ERR_SOLAR_FURY"
	var other := state.get_participant(to)
	if other == null or other.is_eliminated or to == from:
		return &"ERR_INVALID_TARGET"
	if d.are_allied(from, to):
		return &"ERR_REQUIREMENT_NOT_MET"
	if not on_accept:
		if d.has_pending():
			return &"ERR_REQUIREMENT_NOT_MET"
		if state.round_number < d.next_alliance_round:
			return &"ERR_COOLDOWN"
	var alive := []
	for part in state.participants:
		if not part.is_eliminated:
			alive.append(part.entity_id)
	var everyone := true
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			var a: StringName = alive[i]
			var b: StringName = alive[j]
			var pair_allied := d.are_allied(a, b) or (a == from and b == to) or (a == to and b == from)
			if not pair_allied:
				everyone = false
	if everyone:
		return &"ERR_REQUIREMENT_NOT_MET"
	return &""


func trade_block_reason(from: StringName, p: Dictionary) -> StringName:
	var d := state.diplomacy
	var to := _trade_partner(from, p)
	var partner := state.get_participant(to)
	if partner == null or partner.is_eliminated or to == from:
		return &"ERR_INVALID_TARGET"
	if d.has_pending():
		return &"ERR_REQUIREMENT_NOT_MET"
	if state.round_number < d.next_trade_round:
		return &"ERR_COOLDOWN"
	var give := StringName(p["give_resource"])
	var get := StringName(p["get_resource"])
	if not EconomyRules.SLICE_RESOURCES.has(give) or not EconomyRules.SLICE_RESOURCES.has(get) or give == get:
		return &"ERR_INVALID_PAYLOAD"
	for k in ["give_amount", "get_amount"]:
		if int(p[k]) < DiplomacyState.TRADE_MIN or int(p[k]) > DiplomacyState.TRADE_MAX:
			return &"ERR_OUT_OF_RANGE"
	if state.home_planet(from).wallet.get_balance(give) < int(p["give_amount"]):
		return &"ERR_INSUFFICIENT_RESOURCE"
	return &""


func _respond_trade(actor: ParticipantState, accept: bool) -> void:
	var d := state.diplomacy
	var from := d.pending_from
	var t := d.pending_terms.duplicate()
	d.pending_kind = &""
	d.pending_from = &""
	d.pending_to = &""
	d.pending_terms = {}
	d.next_trade_round = state.round_number + DiplomacyState.TRADE_COOLDOWN_ROUNDS
	var a := state.home_planet(from).wallet
	var b := state.home_planet(actor.entity_id).wallet
	var give := StringName(t["give_resource"])
	var get := StringName(t["get_resource"])
	# Os dois lados precisam ter o que prometeram no momento da resposta.
	var ok := accept and a.get_balance(give) >= int(t["give_amount"]) and b.get_balance(get) >= int(t["get_amount"])
	if ok:
		a.debit({give: int(t["give_amount"])})
		b.debit({get: int(t["get_amount"])})
		var got_b := b.credit(give, int(t["give_amount"]))
		var got_a := a.credit(get, int(t["get_amount"]))
		t["received_by_proposer"] = got_a
		t["received_by_partner"] = got_b
	d.history.append({"round": state.round_number, "kind": "accepted_trade" if ok else "rejected_trade", "actor": String(actor.entity_id)})
	_emit(&"diplomacy.trade_completed" if ok else &"diplomacy.proposal_rejected", actor.entity_id, from, {"kind": "trade", "terms": t})


# ---------------------------------------------------------------- Sobrevivência (coalizão das IAs)

## Fim da partida com coalizão: humanos todos fora = vitória da coalizão; IAs todas fora = humanos vencem.
func _check_coalition_end(reason: StringName) -> void:
	var humans: Array[ParticipantState] = []
	var ais: Array[ParticipantState] = []
	for part in state.participants:
		if part.is_eliminated:
			continue
		if part.is_ai():
			ais.append(part)
		else:
			humans.append(part)
	if humans.is_empty() and ais.is_empty():
		_finish(MatchResult.OUTCOME_DRAW, &"", MatchResult.REASON_SIMULTANEOUS)
	elif humans.is_empty():
		_finish(MatchResult.OUTCOME_VICTORY, ais[0].entity_id, reason)
	elif ais.is_empty():
		_finish(MatchResult.OUTCOME_VICTORY, humans[0].entity_id, reason)


## Só restam aliados (todos com todos): vitória conjunta; o vencedor nominal é o de maior pontuação
## e os demais entram como covencedores no resultado.
func _check_alliance_victory() -> void:
	var alive: Array[ParticipantState] = []
	for part in state.participants:
		if not part.is_eliminated:
			alive.append(part)
	if alive.size() < 2:
		return
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			if not state.diplomacy.are_allied(alive[i].entity_id, alive[j].entity_id):
				return
	var best := alive[0]
	for part in alive:
		if part.score_total() > best.score_total():
			best = part
	var co := []
	for part in alive:
		if part != best:
			co.append(String(part.entity_id))
	_finish(MatchResult.OUTCOME_VICTORY, best.entity_id, MatchResult.REASON_ALLIANCE, co)


func _check_economy_victory() -> void:
	if _victory_kind() != MatchModeDefinition.VICTORY_ECONOMY:
		return
	var best: ParticipantState = null
	for part in state.participants:
		if part.is_eliminated or int(part.score.get(ScoreRules.ECONOMY, 0)) < mode.economy_target:
			continue
		if best == null or int(part.score[ScoreRules.ECONOMY]) > int(best.score[ScoreRules.ECONOMY]):
			best = part
	if best != null:
		_finish(MatchResult.OUTCOME_VICTORY, best.entity_id, MatchResult.REASON_ECONOMY)


# ---------------------------------------------------------------- Incursão

## Colisões dos planetas errantes são checadas enquanto estão inteiros e em voo (também depois de
## repelidos: desviados, eles podem cair na estrela ou em outro planeta).
func _incursion_tracking() -> bool:
	for e in state.incursions:
		if IncursionRules.is_tracking(e):
			var p := state.get_planet(StringName(e["planet"]))
			if p != null and p.combat.core > 0:
				return true
	return false


func _check_incursion_contact(tick: int) -> void:
	var star := state.star
	var planets := state.planets.duplicate()
	planets.sort_custom(func(a, b): return String(a.entity_id) < String(b.entity_id))
	for e in state.incursions.duplicate():
		if state.is_finished():
			return
		if not IncursionRules.is_tracking(e):
			continue
		var pid := StringName(e["planet"])
		var inv := state.get_planet(pid)
		if inv == null or inv.combat.core <= 0:
			continue
		var pos := state.body_position(pid, tick)
		var r_star := pos.distance_to(star.position_uw)
		# A estrela é desenhada 3,2× maior com órbitas 1,75× afastadas: contato visual ≈ 1,8 raio.
		if r_star < star.radius_uw * 1.8 + inv.radius_uw * IncursionRules.CONTACT_SCALE:
			_incursion_collide(e, star.entity_id, tick, pos)
			continue
		# Repelido e fora da região: some no espaço profundo.
		if not IncursionRules.entry_active(e) and r_star > scenario.region_radius_uw * 1.05:
			_rogue_lost(e, tick)
			continue
		for other: PlanetState in planets:
			# Errantes não se chocam entre si (estilhaços saem juntos do mesmo corpo).
			if other.entity_id == pid or other.combat.core <= 0 or IncursionRules.is_rogue_planet(state, other.entity_id):
				continue
			var c := state.body_position(other.entity_id, tick)
			if pos.distance_to(c) < IncursionRules.contact_distance(inv.radius_uw, other.radius_uw):
				if IncursionRules.entry_active(e) and other.entity_id == StringName(e["target"]) and _capturable(e, tick):
					_incursion_capture(e, tick)
				else:
					_incursion_collide(e, other.entity_id, tick, c.lerp(pos, other.radius_uw / (other.radius_uw + inv.radius_uw)))
				break


## Chega devagar o bastante para ser capturado? (estilhaços não: são pedaços soltos).
func _capturable(e: Dictionary, tick: int) -> bool:
	if String(e["kind"]) == IncursionRules.KIND_FRAGMENT or IncursionRules.capture_speed(e) <= 0.0:
		return false
	var rel := state.body_velocity(StringName(e["planet"]), tick) - state.body_velocity(StringName(e["target"]), tick)
	return rel.length() < IncursionRules.capture_speed(e)


## Choque do planeta errante: os dois corpos se despedaçam (com a estrela, só o errante). Errantes
## menores (`impact_frac` < 1) só arrancam essa fração do núcleo máximo de quem atingem.
func _incursion_collide(e: Dictionary, other_id: StringName, tick: int, pos: Vector2) -> void:
	var pid := StringName(e["planet"])
	var inv := state.get_planet(pid)
	var was_active := IncursionRules.entry_active(e)
	var hit_target := other_id == StringName(e["target"])
	var other := state.get_planet(other_id)
	var frac := float(e.get("impact_frac", 1.0))
	inv.combat.core = 0
	inv.combat.shield = 0
	var partial := false
	var loss := 0
	if other != null:
		if frac >= 1.0:
			loss = other.combat.core
			other.combat.core = 0
			other.combat.shield = 0
		else:
			partial = true
			loss = mini(other.combat.core, int(ceil(float(other.combat.core_max) * frac)))
			other.combat.core -= loss
			other.combat.shield = 0
			var odef := catalog.planet(other.definition_id)
			var where := PlanetSurface.impact_slot(state.body_position(other_id, tick), pos, other.build_slots, odef.rotation_period_ticks, tick, 0.0)
			_add_crater(other, float(where["local_angle"]), 400)
	var invader := StringName(e["invader"]) if not String(e["invader"]).is_empty() else pid
	_emit(&"incursion.collision", invader, other_id, {"planet": String(pid), "kind": String(e["kind"]),
		"position_uw": CanonicalJson.vec_to_array(pos), "target": hit_target, "partial": partial, "core_loss": loss}, tick - 1, 1.0)
	_playback.impacts.append({"tick": tick, "position": pos, "body_id": other_id, "projectile_id": pid,
		"damage": loss, "kind": "collision", "partial": partial})
	if was_active:
		_end_entry(e, IncursionRules.STATUS_IMPACT if hit_target else IncursionRules.STATUS_CRASHED, other_id, tick)
	else:
		_stop_rogue(e, tick)
	var main := String(e["kind"]) == IncursionRules.KIND_MAIN
	var reason := &""
	if hit_target and (main or bool(e.get("blocking", false))):
		reason = MatchResult.REASON_INCURSION_IMPACT
	elif main:
		reason = MatchResult.REASON_REPELLED
	_check_core_termination(reason)


## Captura: o errante chega devagar ao alvo e passa a orbitá-lo como lua; o alvo extrai recursos
## dele e ganha pontos. O intruso principal capturado está fora da guerra.
func _incursion_capture(e: Dictionary, tick: int) -> void:
	var pid := StringName(e["planet"])
	var tid := StringName(e["target"])
	var inv := state.get_planet(pid)
	var target := state.get_planet(tid)
	var o := state.orbit_of_body(pid)
	var off := state.body_position(pid, tick) - state.body_position(tid, tick)
	o.orbit_model = OrbitState.MODEL_CIRCULAR
	o.parent_body_id = tid
	o.semi_major_axis_uw = maxf(off.length(), (inv.radius_uw + target.radius_uw) * 1.6)
	o.period_ticks = IncursionRules.CAPTURE_ORBIT_ROUNDS * IncursionRules.ticks_per_round(state)
	o.epoch_tick = tick
	o.mean_anomaly_at_epoch_rad = off.angle()
	o.impulses = []
	o.decay_t0 = -1
	e["status"] = IncursionRules.STATUS_CAPTURED
	e["other"] = String(tid)
	e["end_round"] = state.round_number
	e["end_tick"] = tick
	var owner := state.owner_participant_of_planet(tid)
	if owner != null:
		var m := target.wallet.credit(EconomyRules.METAL, IncursionRules.CAPTURE_METAL)
		var c := target.wallet.credit(EconomyRules.CRYSTAL, IncursionRules.CAPTURE_CRYSTAL)
		owner.add_score(ScoreRules.MILITARY, IncursionRules.SCORE_CAPTURED)
		e["reward"] = {"metal": m, "crystal": c}
	_rebuild_simulator()
	var invader := StringName(e["invader"]) if not String(e["invader"]).is_empty() else pid
	_emit(&"incursion.captured", invader, tid, {"planet": String(pid), "kind": String(e["kind"]),
		"round": state.round_number, "reward": e.get("reward", {})}, tick - 1, 1.0)
	_playback.impacts.append({"tick": tick, "position": state.body_position(pid, tick), "body_id": pid,
		"projectile_id": &"", "damage": 0, "kind": "capture"})
	if String(e["kind"]) == IncursionRules.KIND_MAIN:
		var part := state.get_participant(StringName(e["invader"]))
		if part != null and not part.is_eliminated:
			part.is_eliminated = true
			_emit(&"faction.eliminated", part.entity_id, part.faction_id, {"reason": "captured"})
		_after_main_resolved(MatchResult.REASON_REPELLED)


## Saiu da região depois de repelido: deixa de existir para a física e para a vista.
func _rogue_lost(e: Dictionary, tick: int) -> void:
	var pid := StringName(e["planet"])
	var p := state.get_planet(pid)
	_stop_rogue(e, tick)
	e["status"] = IncursionRules.STATUS_LOST
	e["end_round"] = state.round_number
	e["end_tick"] = tick
	if String(e["kind"]) != IncursionRules.KIND_MAIN:
		p.combat.core = 0
		p.combat.shield = 0
		simulator.set_body(pid, 0.0, 0.0)
	_emit(&"incursion.lost", pid, &"", {"planet": String(pid), "kind": String(e["kind"])}, tick - 1, 1.0)


func _stop_rogue(e: Dictionary, tick: int) -> void:
	var o := state.orbit_of_body(StringName(e.get("planet", "")))
	if o == null or not o.is_incursion():
		return
	o.add_impulse(tick - 1, -OrbitalModel.track_velocity(o, tick, 0.5))
	simulator.invalidate_frames()


func _stop_invader(tick: int) -> void:
	_stop_rogue(state.incursion, tick)


func _end_incursion(status: String, other_id: StringName, tick: int) -> void:
	_end_entry(state.incursion, status, other_id, tick)


func _end_entry(e: Dictionary, status: String, other_id: StringName, tick: int) -> void:
	if e.is_empty():
		return
	e["status"] = status
	e["other"] = String(other_id)
	e["end_round"] = state.round_number
	e["end_tick"] = tick
	if status != IncursionRules.STATUS_REPELLED:
		_stop_rogue(e, tick)
	var actor := StringName(e["invader"]) if not String(e["invader"]).is_empty() else StringName(e["planet"])
	_emit(StringName("incursion." + status), actor, other_id, {"round": state.round_number,
		"planet": String(e["planet"]), "kind": String(e.get("kind", "main"))})


## Núcleo de um errante zerado pelas armas: ele se estilhaça (os estilhaços seguem a rota).
func _check_rogue_destroyed(tick: int) -> void:
	for e in state.incursions.duplicate():
		if not IncursionRules.is_tracking(e):
			continue
		var p := state.get_planet(StringName(e["planet"]))
		if p == null or p.combat.core > 0:
			continue
		var o := state.orbit_of_body(p.entity_id)
		var pos := state.body_position(p.entity_id, tick)
		var vel := OrbitalModel.track_velocity(o, tick) if o.is_incursion() else Vector2.ZERO
		var aimed := IncursionRules.entry_active(e)
		if aimed:
			_end_entry(e, IncursionRules.STATUS_DESTROYED, &"", tick)
		else:
			e["status"] = IncursionRules.STATUS_DESTROYED
			_stop_rogue(e, tick)
		if String(e["kind"]) != IncursionRules.KIND_FRAGMENT:
			_fragment_rogue(e, p, pos, vel, tick, aimed)


## Estilhaços: pedaços leves que saem do corpo destruído com a mesma velocidade, abrindo em leque.
## Se o errante ainda vinha para o alvo, eles seguem vindo (com dano parcial no choque).
func _fragment_rogue(e: Dictionary, p: PlanetState, pos: Vector2, vel: Vector2, tick: int, aimed: bool) -> void:
	if vel.length_squared() < 0.0001:
		return
	var dir := vel.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var n := IncursionRules.FRAGMENT_COUNT
	var ids := []
	var target := state.get_planet(StringName(e["target"]))
	for i in n:
		var k := float(i) - float(n - 1) / 2.0
		var dv := perp * (k * IncursionRules.FRAGMENT_SPREAD_UW_S) - dir * (absf(k) * 2.0)
		var fe := IncursionRules.spawn_rogue(state, catalog, scenario, {"kind": IncursionRules.KIND_FRAGMENT,
			"target": e["target"], "p0": pos - state.star.position_uw + perp * (k * p.radius_uw * 1.4), "v": vel + dv,
			"t0": tick, "eta_tick": int(e["eta_tick"]), "mass_um": p.mass_um * IncursionRules.FRAGMENT_MASS_K,
			"radius_uw": p.radius_uw * IncursionRules.FRAGMENT_RADIUS_K,
			"core": int(round(float(p.combat.core_max) * 0.15)), "definition_id": String(p.definition_id),
			"impact_frac": IncursionRules.FRAGMENT_IMPACT_FRAC, "blocking": bool(e.get("blocking", false)), "thrusters": 0})
		fe["parent"] = String(p.entity_id)
		if target == null or target.combat.core <= 0 or not aimed:
			fe["status"] = IncursionRules.STATUS_REPELLED
		ids.append(fe["planet"])
	e["fragments"] = ids
	_rebuild_simulator()
	_emit(&"incursion.fragmented", StringName(e["planet"]), &"", {"planet": String(e["planet"]), "fragments": ids}, tick - 1, 1.0)


## Propulsores do errante: a cada poucas rodadas corrigem a rota de volta para o alvo.
func _rogue_thrust(e: Dictionary, now: int) -> void:
	var next := int(e.get("thrust_next_round", -1))
	if next < 0 or state.round_number < next:
		return
	e["thrust_next_round"] = state.round_number + IncursionRules.THRUST_EVERY_ROUNDS
	var pid := StringName(e["planet"])
	var p := state.get_planet(pid)
	var total := 0.0
	var n := 0
	for st in p.operational_structures():
		var sd := catalog.structure(st.definition_id)
		if sd != null and sd.thruster_dv_uw_s > 0.0:
			total += sd.thruster_dv_uw_s
			n += 1
	if total <= 0.0:
		return
	var f := IncursionRules.forecast(state, e)
	if f.is_empty() or int(f["rounds_left"]) < 2:
		return
	var tpr := IncursionRules.ticks_per_round(state)
	# Mira a chegada combinada (prazo original); se ela já passou, o ponto de maior aproximação.
	var t_aim := int(e["eta_tick"]) if int(e["eta_tick"]) >= now + 2 * tpr else maxi(int(f["min_tick"]), now + 2 * tpr)
	var o := state.orbit_of_body(pid)
	var pos := state.body_position(pid, now)
	var want := (state.body_position(StringName(e["target"]), t_aim) - pos) / (float(t_aim - now) * SimConstants.DT)
	var dv := want - OrbitalModel.track_velocity(o, now)
	if dv.length() > total:
		dv = dv.normalized() * total
	if dv.length() < 0.05:
		return
	o.add_impulse(now - 1, dv)
	simulator.invalidate_frames()
	_emit(&"incursion.thrust", pid, StringName(e["target"]), {"planet": String(pid), "dv": CanonicalJson.vec_to_array(dv),
		"thrusters": n, "kind": String(e["kind"])})


## Fim de turno: poços gravitacionais e lentes puxam/empurram os errantes, os propulsores corrigem
## a rota; quem já passou do alvo sem tocar foi repelido.
func _incursion_end_of_turn() -> void:
	var now := state.simulation_tick
	for e in state.incursions.duplicate():
		if state.is_finished():
			return
		if not IncursionRules.entry_active(e):
			continue
		var pid := StringName(e["planet"])
		var inv := state.get_planet(pid)
		if inv == null or inv.combat.core <= 0:
			continue
		var tid := StringName(e["target"])
		var target := state.get_planet(tid)
		if target == null or target.combat.core <= 0:
			_end_entry(e, IncursionRules.STATUS_TARGET_LOST, tid, now)
			continue
		_field_pull(e, inv, now)
		_rogue_thrust(e, now)
		var f := IncursionRules.forecast(state, e)
		if f.is_empty() or not bool(f["receding"]) or bool(f["collision"]):
			continue
		_end_entry(e, IncursionRules.STATUS_REPELLED, &"", now)
		var owner := state.owner_participant_of_planet(tid)
		var main := String(e["kind"]) == IncursionRules.KIND_MAIN
		if owner != null and String(e["kind"]) != IncursionRules.KIND_FRAGMENT:
			@warning_ignore("integer_division")
			owner.add_score(ScoreRules.MILITARY, IncursionRules.SCORE_REPELLED if main else IncursionRules.SCORE_REPELLED / 2)
		if main:
			var invader := state.get_participant(StringName(e["invader"]))
			invader.is_eliminated = true
			_emit(&"faction.eliminated", invader.entity_id, invader.faction_id, {"reason": "repelled"})
			_after_main_resolved(MatchResult.REASON_REPELLED)
	_resume_deferred_end()


func _field_pull(e: Dictionary, inv: PlanetState, now: int) -> void:
	var pid := inv.entity_id
	var pos := state.body_position(pid, now)
	var g := scenario.gravitational_constant
	var acc := Vector2.ZERO
	for w in state.gravity_wells:
		if state.round_number >= int(w["start_round"]) and state.round_number <= int(w["end_round"]):
			var d := CanonicalJson.array_to_vec(w["position"]) - pos
			var r := maxf(d.length(), maxf(GRAVITY_WELL_SOFTENING_UW, inv.radius_uw * 2.0))
			acc += d / r * (g * float(w["mass_um"]) / (r * r))
	for planet: PlanetState in _sorted_planets():
		if planet.entity_id == pid:
			continue
		var lens := 0.0
		for st in planet.operational_structures():
			var sd := catalog.structure(st.definition_id)
			if sd != null:
				lens += sd.gravity_lens_um
		if lens < 0.0:
			var d := state.body_position(planet.entity_id, now) - pos
			var r := maxf(d.length(), planet.radius_uw + GRAVITY_LENS_SOFTENING_UW + inv.radius_uw)
			acc += d / r * (g * lens / (r * r))
	var dv := acc * (float(state.turn_physics_ticks) * SimConstants.DT * IncursionRules.FIELD_PULL_SCALE)
	if dv.length() > 0.0001:
		state.orbit_of_body(pid).add_impulse(now - 1, dv)
		simulator.invalidate_frames()
		e["deflection_uw_s"] = float(e["deflection_uw_s"]) + dv.length()
		_emit(&"incursion.field_pull", &"", pid, {"dv": CanonicalJson.vec_to_array(dv)})


## O intruso principal saiu da guerra (repelido ou capturado): fecha a partida se só sobrou um,
## a não ser que ainda haja errantes a caminho do alvo.
func _after_main_resolved(reason: StringName) -> void:
	var alive: Array[ParticipantState] = []
	for part in state.participants:
		if not part.is_eliminated:
			alive.append(part)
	if state.ai_coalition:
		_check_coalition_end(reason)
	elif alive.size() == 1:
		if _defer_end(reason):
			return
		_finish(MatchResult.OUTCOME_VICTORY, alive[0].entity_id, reason)
	else:
		_check_alliance_victory()


## Incursão: com errantes ainda rumo ao alvo, a vitória espera eles se resolverem.
func _defer_end(reason: StringName) -> bool:
	if state.incursion.is_empty() or not IncursionRules.blocking_active(state):
		return false
	state.incursion["end_deferred"] = String(reason)
	return true


func _resume_deferred_end() -> void:
	var main := state.incursion
	if state.is_finished() or main.is_empty() or not main.has("end_deferred") or IncursionRules.blocking_active(state):
		return
	var reason := StringName(main["end_deferred"])
	main.erase("end_deferred")
	_after_main_resolved(reason)
