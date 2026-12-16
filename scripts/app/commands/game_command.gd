class_name GameCommand
extends RefCounted
## Envelope de comando (CONTRATOS_OPERACIONAIS §6.1).

const FIRE: StringName = &"combat.fire"
const REPAIR: StringName = &"planet.repair_core"
const BUILD: StringName = &"construction.build"
const RESEARCH: StringName = &"research.start_or_advance"
const PASS: StringName = &"turn.pass"
const RECYCLE: StringName = &"construction.recycle"
const SURRENDER: StringName = &"match.surrender"
const LAUNCH_SHIP: StringName = &"fleet.launch"
const DIPLO_PROPOSE: StringName = &"diplomacy.propose"
const DIPLO_RESPOND: StringName = &"diplomacy.respond"
const DIPLO_DECLARE_WAR: StringName = &"diplomacy.declare_war"
const RESEARCH_PAUSE: StringName = &"research.toggle_pause"
const KNOWN_TYPES: Array[StringName] = [FIRE, REPAIR, BUILD, RESEARCH, PASS, RECYCLE, SURRENDER, LAUNCH_SHIP,
	DIPLO_PROPOSE, DIPLO_RESPOND, DIPLO_DECLARE_WAR, RESEARCH_PAUSE]
## Ações livres (SISTEMA_DE_COMBATE §3.3 / DIPLOMACIA P0): não consomem a ação principal nem avançam o tempo.
const FREE_TYPES: Array[StringName] = [DIPLO_PROPOSE, DIPLO_RESPOND, DIPLO_DECLARE_WAR, RESEARCH_PAUSE]


func is_free_action() -> bool:
	return FREE_TYPES.has(command_type)

var schema_version: int = SimConstants.COMMAND_SCHEMA_VERSION
var match_id: StringName
var command_id: StringName
var issuer_id: StringName
var expected_state_revision: int
var turn_number: int
var command_type: StringName
var payload: Dictionary = {}


static func create(state: MatchState, issuer: StringName, type: StringName, p_payload: Dictionary, p_command_id: StringName) -> GameCommand:
	var c := GameCommand.new()
	c.match_id = state.match_id
	c.command_id = p_command_id
	c.issuer_id = issuer
	c.expected_state_revision = state.state_revision
	c.turn_number = state.turn_number
	c.command_type = type
	c.payload = p_payload.duplicate(true)
	return c


func to_dict() -> Dictionary:
	return {"schema_version": schema_version, "match_id": String(match_id), "command_id": String(command_id),
		"issuer_id": String(issuer_id), "expected_state_revision": expected_state_revision,
		"turn_number": turn_number, "command_type": String(command_type), "payload": payload.duplicate(true)}
