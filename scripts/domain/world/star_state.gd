class_name StarState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var system_id: StringName
var mass_um: float
var radius_uw: float
var temperature_k: float
var luminosity: float
var position_uw: Vector2 = Vector2.ZERO


func to_dict() -> Dictionary:
	return {
		"entity_id": String(entity_id), "definition_id": String(definition_id), "system_id": String(system_id),
		"mass_um": mass_um, "radius_uw": radius_uw, "temperature_k": temperature_k,
		"luminosity": luminosity, "position_uw": CanonicalJson.vec_to_array(position_uw),
	}


static func from_dict(d: Dictionary) -> StarState:
	var s := StarState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.definition_id = StringName(d.get("definition_id", ""))
	s.system_id = StringName(d.get("system_id", ""))
	s.mass_um = float(d.get("mass_um", NAN))
	s.radius_uw = float(d.get("radius_uw", NAN))
	s.temperature_k = float(d.get("temperature_k", NAN))
	s.luminosity = float(d.get("luminosity", NAN))
	s.position_uw = CanonicalJson.array_to_vec(d.get("position_uw"))
	return s
