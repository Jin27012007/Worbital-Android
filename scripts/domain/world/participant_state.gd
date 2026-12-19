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
## Pontuação pública por categoria (CONDICOES_DE_VITORIA §6).
var score: Dictionary = {}
## Última rodada com informação de sonda sobre o planeta adversário.
var intel_until_round: int = 0
## Nome do governo escolhido pela pessoa antes da partida (vazio = nome padrão da interface).
var government_name: String = ""


func score_total() -> int:
	var t := 0
	for k in score:
		t += int(score[k])
	return t


func add_score(category: String, amount: int) -> void:
	if amount != 0:
		score[category] = int(score.get(category, 0)) + amount


func is_ai() -> bool:
	return participant_kind == KIND_LOCAL_AI


func to_dict() -> Dictionary:
	var d := {"entity_id": String(entity_id), "participant_kind": String(participant_kind),
		"faction_id": String(faction_id), "home_planet_id": String(home_planet_id),
		"turn_order_index": turn_order_index, "is_eliminated": is_eliminated,
		"ai_profile_id": String(ai_profile_id), "ai_state": ai_state.duplicate(true),
		"score": score.duplicate(), "intel_until_round": intel_until_round}
	if not government_name.is_empty():
		d["government_name"] = government_name
	return d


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
	var sc: Dictionary = d.get("score", {})
	for k in sc:
		p.score[String(k)] = int(sc[k])
	p.intel_until_round = int(d.get("intel_until_round", 0))
	p.government_name = String(d.get("government_name", ""))
	return p
