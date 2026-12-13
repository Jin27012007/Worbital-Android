class_name StarSystemState
extends RefCounted

var entity_id: StringName
var star_id: StringName
var body_ids: Array[StringName] = []
var system_seed: int


func to_dict() -> Dictionary:
	var b := []
	for id in body_ids:
		b.append(String(id))
	return {"entity_id": String(entity_id), "star_id": String(star_id), "body_ids": b, "system_seed": system_seed}


static func from_dict(d: Dictionary) -> StarSystemState:
	var s := StarSystemState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.star_id = StringName(d.get("star_id", ""))
	s.system_seed = int(d.get("system_seed", 0))
	for id in d.get("body_ids", []):
		s.body_ids.append(StringName(id))
	return s
