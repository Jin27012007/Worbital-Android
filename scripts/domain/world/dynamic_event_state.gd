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
## Massa temporária (anomalia gravitacional, cometa): posição no início, velocidade e tick inicial.
var mass_um: float = 0.0
var position_uw: Vector2 = Vector2.ZERO
var velocity_uw_s: Vector2 = Vector2.ZERO
var start_tick: int = -1


func is_active(round_number: int) -> bool:
	return round_number >= start_round and round_number <= end_round


func is_pending(round_number: int) -> bool:
	return round_number < start_round


func to_dict() -> Dictionary:
	var d := {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"announced_round": announced_round, "start_round": start_round, "end_round": end_round,
		"target_id": String(target_id), "target_slot": target_slot}
	if mass_um > 0.0:
		d["mass_um"] = mass_um
		d["position_uw"] = CanonicalJson.vec_to_array(position_uw)
		d["velocity_uw_s"] = CanonicalJson.vec_to_array(velocity_uw_s)
		d["start_tick"] = start_tick
	return d


static func from_dict(d: Dictionary) -> DynamicEventState:
	var e := DynamicEventState.new()
	e.entity_id = StringName(d.get("entity_id", ""))
	e.definition_id = StringName(d.get("definition_id", ""))
	e.announced_round = int(d.get("announced_round", 0))
	e.start_round = int(d.get("start_round", 0))
	e.end_round = int(d.get("end_round", -1))
	e.target_id = StringName(d.get("target_id", ""))
	e.target_slot = int(d.get("target_slot", -1))
	if d.has("mass_um"):
		e.mass_um = float(d["mass_um"])
		e.position_uw = CanonicalJson.array_to_vec(d["position_uw"])
		e.velocity_uw_s = CanonicalJson.array_to_vec(d["velocity_uw_s"])
		e.start_tick = int(d.get("start_tick", -1))
	return e
