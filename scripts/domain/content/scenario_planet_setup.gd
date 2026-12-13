class_name ScenarioPlanetSetup
extends Resource
## Configuração de um planeta dentro de um cenário (sub-resource de ScenarioDefinition).

@export var planet_definition_id: StringName
@export var orbit_radius_uw: float = 300.0
@export var period_ticks: int = 5400
@export var initial_phase_rad: float = 0.0
@export var participant_kind: StringName = &"human"
@export var faction_archetype_id: StringName
@export var ai_profile_id: StringName


func to_canonical_dict() -> Dictionary:
	return {
		"planet_definition_id": String(planet_definition_id),
		"orbit_radius_uw": orbit_radius_uw,
		"period_ticks": period_ticks,
		"initial_phase_rad": initial_phase_rad,
		"participant_kind": String(participant_kind),
		"faction_archetype_id": String(faction_archetype_id),
		"ai_profile_id": String(ai_profile_id),
	}
