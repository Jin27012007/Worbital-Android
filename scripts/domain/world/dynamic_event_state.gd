class_name DynamicEventState
extends RefCounted
## Evento dinâmico agendado: anunciado, ativo entre start_round e end_round (inclusive).

var entity_id: StringName
var definition_id: StringName
var announced_round: int
var start_round: int
var end_round: int
## Alvo sorteado no anúncio (ex.: asteroide da descoberta de depósito, slot do meteoroide).
var target_id: StringName = &""
var target_slot: int = -1


func is_active(round_number: int) -> bool:
	return round_number >= start_round and round_number <= end_round


func is_pending(round_number: int) -> bool:
	return round_number < start_round


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"announced_round": announced_round, "start_round": start_round, "end_round": end_round,
		"target_id": String(target_id), "target_slot": target_slot}


static func from_dict(d: Dictionary) -> DynamicEventState:
	var e := DynamicEventState.new()
	e.entity_id = StringName(d.get("entity_id", ""))
	e.definition_id = StringName(d.get("definition_id", ""))
	e.announced_round = int(d.get("announced_round", 0))
	e.start_round = int(d.get("start_round", 0))
	e.end_round = int(d.get("end_round", -1))
	e.target_id = StringName(d.get("target_id", ""))
	e.target_slot = int(d.get("target_slot", -1))
	return e
