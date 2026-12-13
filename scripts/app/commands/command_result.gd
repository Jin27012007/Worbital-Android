class_name CommandResult
extends RefCounted

var accepted: bool = false
var error_code: StringName = &""
var detail: String = ""
var command_id: StringName
var duplicate_of_processed: bool = false
var state_revision: int = 0
var events: Array[DomainEvent] = []
## Dados transitórios de apresentação do intervalo T_turn (não fazem parte do estado).
var playback: TurnPlayback = null


static func rejected(cmd_id: StringName, code: StringName, p_detail: String, revision: int) -> CommandResult:
	var r := CommandResult.new()
	r.command_id = cmd_id
	r.error_code = code
	r.detail = p_detail
	r.state_revision = revision
	return r


func summary() -> Dictionary:
	return {"accepted": accepted, "error_code": String(error_code), "state_revision": state_revision}
