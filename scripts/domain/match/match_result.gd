class_name MatchResult
extends RefCounted

const OUTCOME_VICTORY: StringName = &"victory"
const OUTCOME_DRAW: StringName = &"draw"

const REASON_CORE_DESTROYED: StringName = &"core_destroyed"
const REASON_SIMULTANEOUS: StringName = &"simultaneous_core_destruction"
const REASON_ROUND_LIMIT_TIEBREAK: StringName = &"round_limit_tiebreak"
const REASON_ROUND_LIMIT_DRAW: StringName = &"round_limit_draw"
const REASON_SURRENDER: StringName = &"surrender"
const REASON_CONTROL: StringName = &"control_held"
const REASON_POINTS: StringName = &"points_at_limit"
const REASON_SURVIVED: StringName = &"survived"
const REASON_ECONOMY: StringName = &"economic_domination"
const REASON_ALLIANCE: StringName = &"alliance_victory"
const REASON_REPELLED: StringName = &"incursion_repelled"
const REASON_INCURSION_IMPACT: StringName = &"incursion_impact"
const REASON_BLACK_HOLE: StringName = &"black_hole"

var outcome: StringName
var winner_participant_id: StringName = &""
var reason: StringName
var finished_at_tick: int
var finished_round: int
## Vitória de aliança: os outros aliados vivos, que vencem junto com o vencedor nominal.
var co_winner_ids: Array = []


func is_winner(participant_id: StringName) -> bool:
	return winner_participant_id == participant_id or co_winner_ids.has(String(participant_id))


func to_dict() -> Dictionary:
	return {"outcome": String(outcome), "winner_participant_id": String(winner_participant_id),
		"reason": String(reason), "finished_at_tick": finished_at_tick, "finished_round": finished_round, "co_winner_ids": co_winner_ids.duplicate()}


static func from_dict(d: Dictionary) -> MatchResult:
	var r := MatchResult.new()
	r.outcome = StringName(d.get("outcome", ""))
	r.winner_participant_id = StringName(d.get("winner_participant_id", ""))
	r.reason = StringName(d.get("reason", ""))
	r.finished_at_tick = int(d.get("finished_at_tick", 0))
	r.finished_round = int(d.get("finished_round", 0))
	for x in d.get("co_winner_ids", []) as Array:
		r.co_winner_ids.append(String(x))
	return r
