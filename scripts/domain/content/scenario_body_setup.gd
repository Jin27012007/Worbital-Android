class_name ScenarioBodySetup
extends Resource
## Corpo menor dentro de um cenário. `parent` = "star" ou "planet:<índice do planeta no cenário>".

@export var body_definition_id: StringName
@export var parent: String = "star"
@export var orbit_radius_uw: float = 400.0
@export var period_ticks: int = 8000
@export var initial_phase_rad: float = 0.0


func parent_planet_index() -> int:
	return parent.substr(7).to_int() if parent.begins_with("planet:") else -1


func to_canonical_dict() -> Dictionary:
	return {"body_definition_id": String(body_definition_id), "parent": parent,
		"orbit_radius_uw": orbit_radius_uw, "period_ticks": period_ticks, "initial_phase_rad": initial_phase_rad}
