class_name FactionState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var participant_id: StringName
var lifecycle_state: StringName = &"active"


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"participant_id": String(participant_id), "lifecycle_state": String(lifecycle_state)}


static func from_dict(d: Dictionary) -> FactionState:
	var f := FactionState.new()
	f.entity_id = StringName(d.get("entity_id", ""))
	f.definition_id = StringName(d.get("definition_id", ""))
	f.participant_id = StringName(d.get("participant_id", ""))
	f.lifecycle_state = StringName(d.get("lifecycle_state", ""))
	return f
