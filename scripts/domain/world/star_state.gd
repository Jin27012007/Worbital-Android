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
## Estrela destrutível: bombardeada até a integridade zerar, colapsa num buraco negro no
## tick `collapsed_tick` (-1 = estrela intacta). O raio passa a ser o do horizonte de eventos.
const INTEGRITY_MAX: int = 420
var integrity: int = INTEGRITY_MAX
var collapsed_tick: int = -1
## Raio da estrela antes do colapso (para a vista e para o raio de captura).
var original_radius_uw: float = 0.0
## Corpos engolidos pelo buraco negro: id → tick.
var consumed: Dictionary = {}


func is_black_hole() -> bool:
	return collapsed_tick >= 0


func is_consumed(body_id: StringName) -> bool:
	return consumed.has(String(body_id))


func to_dict() -> Dictionary:
	return {
		"entity_id": String(entity_id), "definition_id": String(definition_id), "system_id": String(system_id),
		"mass_um": mass_um, "radius_uw": radius_uw, "temperature_k": temperature_k,
		"luminosity": luminosity, "position_uw": CanonicalJson.vec_to_array(position_uw),
		"integrity": integrity, "collapsed_tick": collapsed_tick, "original_radius_uw": original_radius_uw,
		"consumed": consumed.duplicate(),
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
	s.integrity = int(d.get("integrity", INTEGRITY_MAX))
	s.collapsed_tick = int(d.get("collapsed_tick", -1))
	s.original_radius_uw = float(d.get("original_radius_uw", s.radius_uw))
	var c: Dictionary = d.get("consumed", {})
	for k in c:
		s.consumed[String(k)] = int(c[k])
	return s
