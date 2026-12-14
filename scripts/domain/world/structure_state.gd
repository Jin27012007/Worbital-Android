class_name StructureState
extends RefCounted

var entity_id: StringName
var definition_id: StringName
var planet_id: StringName
var slot_index: int
var built_at_tick: int
## Primeira rodada em que a habilidade (estrutura exclusiva) está disponível.
var ability_ready_round: int = 0
var integrity: int = 1
var integrity_max: int = 1
## Rodada em que a obra termina (0 = concluída). Em obra a estrutura não opera.
var complete_round: int = 0


func is_complete() -> bool:
	return complete_round == 0


func is_destroyed() -> bool:
	return integrity <= 0


## Opera somente concluída e não destruída (destroços ocupam o slot até a reciclagem).
func is_operational() -> bool:
	return complete_round == 0 and integrity > 0


## Estado legível: operational / damaged (≤50%) / critical (≤25%) / destroyed / building.
const CONDITION_OPERATIONAL: StringName = &"operational"
const CONDITION_DAMAGED: StringName = &"damaged"
const CONDITION_CRITICAL: StringName = &"critical"
const CONDITION_DESTROYED: StringName = &"destroyed"
const CONDITION_BUILDING: StringName = &"building"


func condition() -> StringName:
	if integrity <= 0:
		return CONDITION_DESTROYED
	if complete_round > 0:
		return CONDITION_BUILDING
	if integrity * 4 <= integrity_max:
		return CONDITION_CRITICAL
	if integrity * 2 <= integrity_max:
		return CONDITION_DAMAGED
	return CONDITION_OPERATIONAL


## Eficiência de produção conforme o dano (Danificada 50%, Crítica 25%).
func efficiency_pct() -> int:
	match condition():
		&"operational":
			return 100
		&"damaged":
			return 50
		&"critical":
			return 25
	return 0


func ability_ready(round_number: int) -> bool:
	return round_number >= ability_ready_round


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"planet_id": String(planet_id), "slot_index": slot_index, "built_at_tick": built_at_tick,
		"ability_ready_round": ability_ready_round, "integrity": integrity, "integrity_max": integrity_max,
		"complete_round": complete_round}


static func from_dict(d: Dictionary) -> StructureState:
	var s := StructureState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.definition_id = StringName(d.get("definition_id", ""))
	s.planet_id = StringName(d.get("planet_id", ""))
	s.slot_index = int(d.get("slot_index", -1))
	s.built_at_tick = int(d.get("built_at_tick", -1))
	s.ability_ready_round = int(d.get("ability_ready_round", 0))
	s.integrity = int(d.get("integrity", -1))
	s.integrity_max = int(d.get("integrity_max", 0))
	s.complete_round = int(d.get("complete_round", 0))
	return s
