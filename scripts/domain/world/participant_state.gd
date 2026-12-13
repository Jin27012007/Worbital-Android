class_name ParticipantState
extends RefCounted

const KIND_HUMAN: StringName = &"human"
const KIND_LOCAL_AI: StringName = &"local_ai"

var entity_id: StringName
var participant_kind: StringName
var faction_id: StringName
var home_planet_id: StringName
var turn_order_index: int
var is_eliminated: bool = false
var ai_profile_id: StringName = &""
## Estado da IA necessário para continuidade e diagnóstico (somente primitivos).
var ai_state: Dictionary = {}


func is_ai() -> bool:
	return participant_kind == KIND_LOCAL_AI


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "participant_kind": String(participant_kind),
		"faction_id": String(faction_id), "home_planet_id": String(home_planet_id),
		"turn_order_index": turn_order_index, "is_eliminated": is_eliminated,
		"ai_profile_id": String(ai_profile_id), "ai_state": ai_state.duplicate(true)}


static func from_dict(d: Dictionary) -> ParticipantState:
	var p := ParticipantState.new()
	p.entity_id = StringName(d.get("entity_id", ""))
	p.participant_kind = StringName(d.get("participant_kind", ""))
	p.faction_id = StringName(d.get("faction_id", ""))
	p.home_planet_id = StringName(d.get("home_planet_id", ""))
	p.turn_order_index = int(d.get("turn_order_index", -1))
	p.is_eliminated = bool(d.get("is_eliminated", false))
	p.ai_profile_id = StringName(d.get("ai_profile_id", ""))
	p.ai_state = (d.get("ai_state", {}) as Dictionary).duplicate(true)
	return p
