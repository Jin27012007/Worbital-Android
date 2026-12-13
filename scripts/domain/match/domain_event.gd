class_name DomainEvent
extends RefCounted
## Fato ocorrido. Eventos não são comandos e não são rejeitados após publicados.

var schema_version: int = SimConstants.EVENT_SCHEMA_VERSION
var event_id: StringName
var match_id: StringName
var sequence: int
var simulation_tick: int
var simulation_fraction: float = 0.0
var round_number: int
var turn_number: int
var phase: StringName
var event_type: StringName
var source_entity_id: StringName = &""
var target_entity_id: StringName = &""
var payload: Dictionary = {}


func simulation_time() -> float:
	return SimConstants.ticks_to_seconds(float(simulation_tick) + simulation_fraction)


func to_dict() -> Dictionary:
	return {"schema_version": schema_version, "event_id": String(event_id), "match_id": String(match_id),
		"sequence": sequence, "simulation_tick": simulation_tick, "simulation_fraction": simulation_fraction,
		"simulation_time": simulation_time(), "round_number": round_number, "turn_number": turn_number,
		"phase": String(phase), "event_type": String(event_type),
		"source_entity_id": String(source_entity_id), "target_entity_id": String(target_entity_id),
		"payload": payload.duplicate(true)}


static func from_dict(d: Dictionary) -> DomainEvent:
	var e := DomainEvent.new()
	e.schema_version = int(d.get("schema_version", 0))
	e.event_id = StringName(d.get("event_id", ""))
	e.match_id = StringName(d.get("match_id", ""))
	e.sequence = int(d.get("sequence", -1))
	e.simulation_tick = int(d.get("simulation_tick", -1))
	e.simulation_fraction = float(d.get("simulation_fraction", 0.0))
	e.round_number = int(d.get("round_number", 0))
	e.turn_number = int(d.get("turn_number", 0))
	e.phase = StringName(d.get("phase", ""))
	e.event_type = StringName(d.get("event_type", ""))
	e.source_entity_id = StringName(d.get("source_entity_id", ""))
	e.target_entity_id = StringName(d.get("target_entity_id", ""))
	e.payload = (d.get("payload", {}) as Dictionary).duplicate(true)
	return e
