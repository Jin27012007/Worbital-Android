class_name StructureState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var planet_id: StringName
var slot_index: int
var built_at_tick: int


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"planet_id": String(planet_id), "slot_index": slot_index, "built_at_tick": built_at_tick}


static func from_dict(d: Dictionary) -> StructureState:
	var s := StructureState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.definition_id = StringName(d.get("definition_id", ""))
	s.planet_id = StringName(d.get("planet_id", ""))
	s.slot_index = int(d.get("slot_index", -1))
	s.built_at_tick = int(d.get("built_at_tick", -1))
	return s
