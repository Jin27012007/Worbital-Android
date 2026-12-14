class_name StructureState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var planet_id: StringName
var slot_index: int
var built_at_tick: int
## Primeira rodada em que a habilidade (estrutura exclusiva) está disponível.
var ability_ready_round: int = 0


func ability_ready(round_number: int) -> bool:
	return round_number >= ability_ready_round


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"planet_id": String(planet_id), "slot_index": slot_index, "built_at_tick": built_at_tick,
		"ability_ready_round": ability_ready_round}


static func from_dict(d: Dictionary) -> StructureState:
	var s := StructureState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.definition_id = StringName(d.get("definition_id", ""))
	s.planet_id = StringName(d.get("planet_id", ""))
	s.slot_index = int(d.get("slot_index", -1))
	s.built_at_tick = int(d.get("built_at_tick", -1))
	s.ability_ready_round = int(d.get("ability_ready_round", 0))
	return s
