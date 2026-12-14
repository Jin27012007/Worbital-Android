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
const KNOWN_TYPES: Array[StringName] = [FIRE, REPAIR, BUILD, RESEARCH, PASS, RECYCLE, SURRENDER]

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
