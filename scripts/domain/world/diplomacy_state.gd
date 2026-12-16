class_name DiplomacyState
extends RefCounted
## Relação entre os dois lados do duelo (DIPLOMACIA P0): guerra ou trégua, proposta pendente,
## histórico e intervalo mínimo entre propostas. Trégua impede disparos dos dois lados;
## projéteis já lançados continuam. Declarar guerra encerra a trégua na rodada seguinte.

const RELATION_WAR: StringName = &"war"
const RELATION_TRUCE: StringName = &"truce"
const PROPOSAL_TRUCE: StringName = &"truce"
## Comércio (DIPLOMACIA P1): troca única de recursos, aceita ou recusada pelo destinatário.
const PROPOSAL_TRADE: StringName = &"trade"
const TRADE_MIN: int = 5
const TRADE_MAX: int = 120
const TRADE_COOLDOWN_ROUNDS: int = 2
const TRUCE_ROUNDS: int = 3
const PROPOSAL_COOLDOWN_ROUNDS: int = 4
## Aliança (DIPLOMACIA P2, só com 3+ participantes): aliados não se atacam, a IA não os mira e,
## se só restarem aliados, eles vencem juntos. Romper é imediato e bloqueia nova aliança por um tempo.
const PROPOSAL_ALLIANCE: StringName = &"alliance"
const ALLIANCE_COOLDOWN_ROUNDS: int = 3

var relation: StringName = RELATION_WAR
## Última rodada coberta pela trégua (inclusive).
var truce_end_round: int = 0
var pending_kind: StringName = &""
var pending_from: StringName = &""
var pending_round: int = 0
var next_proposal_round: int = 1
## Proposta de comércio: destinatário e termos {give_resource, give_amount, get_resource, get_amount}.
var pending_to: StringName = &""
var pending_terms: Dictionary = {}
var next_trade_round: int = 1
## Pares aliados "a|b" (ids em ordem) e rodada a partir da qual uma nova aliança pode ser proposta.
var alliances: Array = []
var next_alliance_round: int = 1
## Entradas {round, kind, actor} (somente primitivos).
var history: Array = []


func has_pending() -> bool:
	return not String(pending_kind).is_empty()


static func pair_key(a: StringName, b: StringName) -> String:
	return "%s|%s" % [a, b] if String(a) < String(b) else "%s|%s" % [b, a]


func are_allied(a: StringName, b: StringName) -> bool:
	return a != b and alliances.has(pair_key(a, b))


func allies_of(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for k in alliances:
		var parts := String(k).split("|")
		if parts[0] == String(id):
			out.append(StringName(parts[1]))
		elif parts[1] == String(id):
			out.append(StringName(parts[0]))
	return out


func add_alliance(a: StringName, b: StringName) -> void:
	var k := pair_key(a, b)
	if not alliances.has(k):
		alliances.append(k)
		alliances.sort()


func remove_alliance(a: StringName, b: StringName) -> void:
	alliances.erase(pair_key(a, b))


func truce_active(round_number: int) -> bool:
	return relation == RELATION_TRUCE and round_number <= truce_end_round


func to_dict() -> Dictionary:
	return {"relation": String(relation), "truce_end_round": truce_end_round, "pending_kind": String(pending_kind),
		"pending_from": String(pending_from), "pending_round": pending_round,
		"next_proposal_round": next_proposal_round, "history": history.duplicate(true),
		"pending_to": String(pending_to), "pending_terms": pending_terms.duplicate(), "next_trade_round": next_trade_round,
		"alliances": alliances.duplicate(), "next_alliance_round": next_alliance_round}


static func from_dict(d: Dictionary) -> DiplomacyState:
	var s := DiplomacyState.new()
	s.relation = StringName(d.get("relation", "war"))
	s.truce_end_round = int(d.get("truce_end_round", 0))
	s.pending_kind = StringName(d.get("pending_kind", ""))
	s.pending_from = StringName(d.get("pending_from", ""))
	s.pending_round = int(d.get("pending_round", 0))
	s.next_proposal_round = int(d.get("next_proposal_round", 1))
	s.pending_to = StringName(d.get("pending_to", ""))
	var t: Dictionary = d.get("pending_terms", {})
	for k in t:
		s.pending_terms[String(k)] = String(t[k]) if String(k).ends_with("resource") else int(t[k])
	s.next_trade_round = int(d.get("next_trade_round", 1))
	for k in d.get("alliances", []) as Array:
		s.alliances.append(String(k))
	s.next_alliance_round = int(d.get("next_alliance_round", 1))
	s.history = []
	for h in d.get("history", []) as Array:
		var e: Dictionary = (h as Dictionary).duplicate(true)
		e["round"] = int(e.get("round", 0))  # JSON devolve float
		s.history.append(e)
	return s
