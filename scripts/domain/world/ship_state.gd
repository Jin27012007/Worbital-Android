class_name ShipState
extends RefCounted
## Nave em trânsito numa rota retilínea entre a posição de lançamento e a posição prevista
## do alvo no instante de chegada (órbitas analíticas: previsão exata e determinística).

var entity_id: StringName
var definition_id: StringName
var owner_participant_id: StringName
var origin_planet_id: StringName
var target_body_id: StringName
var launch_tick: int
var launch_round: int
var arrival_round: int
var arrival_tick: int
var start_uw: Vector2
var end_uw: Vector2
## Casco restante (0 = valor da definição, preenchido no lançamento).
var hull: int = 0
## Em posição (fragata em cerco, interceptador em patrulha) até esta rodada; -1 = em trânsito.
var stationed_until_round: int = -1


func is_stationed() -> bool:
	return stationed_until_round >= 0


## Posição de apresentação na rota (interpolação linear pelo relógio da simulação).
func position_at(tick: int) -> Vector2:
	if arrival_tick <= launch_tick:
		return end_uw
	return start_uw.lerp(end_uw, clampf(float(tick - launch_tick) / float(arrival_tick - launch_tick), 0.0, 1.0))


func eta_rounds(round_number: int) -> int:
	return maxi(0, arrival_round - round_number)


func to_dict() -> Dictionary:
	var d := {"entity_id": String(entity_id), "definition_id": String(definition_id),
		"owner_participant_id": String(owner_participant_id), "origin_planet_id": String(origin_planet_id),
		"target_body_id": String(target_body_id), "launch_tick": launch_tick, "launch_round": launch_round,
		"arrival_round": arrival_round, "arrival_tick": arrival_tick,
		"start_uw": CanonicalJson.vec_to_array(start_uw), "end_uw": CanonicalJson.vec_to_array(end_uw)}
	if hull != 0:
		d["hull"] = hull
	if stationed_until_round >= 0:
		d["stationed_until_round"] = stationed_until_round
	return d


static func from_dict(d: Dictionary) -> ShipState:
	var s := ShipState.new()
	s.entity_id = StringName(d.get("entity_id", ""))
	s.definition_id = StringName(d.get("definition_id", ""))
	s.owner_participant_id = StringName(d.get("owner_participant_id", ""))
	s.origin_planet_id = StringName(d.get("origin_planet_id", ""))
	s.target_body_id = StringName(d.get("target_body_id", ""))
	s.launch_tick = int(d.get("launch_tick", -1))
	s.launch_round = int(d.get("launch_round", -1))
	s.arrival_round = int(d.get("arrival_round", -1))
	s.arrival_tick = int(d.get("arrival_tick", -1))
	s.start_uw = CanonicalJson.array_to_vec(d.get("start_uw"))
	s.end_uw = CanonicalJson.array_to_vec(d.get("end_uw"))
	s.hull = int(d.get("hull", 0))
	s.stationed_until_round = int(d.get("stationed_until_round", -1))
	return s
