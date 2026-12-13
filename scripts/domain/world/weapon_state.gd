class_name WeaponState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var planet_id: StringName


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id), "planet_id": String(planet_id)}


static func from_dict(d: Dictionary) -> WeaponState:
	var w := WeaponState.new()
	w.entity_id = StringName(d.get("entity_id", ""))
	w.definition_id = StringName(d.get("definition_id", ""))
	w.planet_id = StringName(d.get("planet_id", ""))
	return w
