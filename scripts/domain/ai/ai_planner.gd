class_name AIPlanner
extends RefCounted
## Decisão da IA espalhada por vários quadros (a versão web roda numa única thread):
## cada step() gasta no máximo o orçamento de tempo e pode começar ainda durante a animação
## do turno anterior. O resultado é idêntico ao de SimpleAI.decide síncrono: as buscas de mira
## são as mesmas, só calculadas aos poucos e guardadas num cache por turno/tick.

var session: MatchSession
var participant_id: StringName
var result: Dictionary = {}
var done: bool = false
var _cache: Dictionary = {}
var _search: SimpleAI.ShotSearch = null
## Avaliações de trajetória por fatia de verificação do relógio.
const EVALS_PER_CHECK: int = 2


func _init(p_session: MatchSession, p_participant: StringName) -> void:
	session = p_session
	participant_id = p_participant


## Avança o planejamento por até budget_usec microssegundos. Retorna true quando a decisão está pronta.
## Chamar de novo depois de uma ação livre (diplomacia) recalcula com o estado atual.
func step(budget_usec: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget_usec:
		if _search != null:
			if _search.step(EVALS_PER_CHECK):
				_cache[_search.key] = _search.best.duplicate()
				_search = null
			continue
		var pending := _probe()
		if pending.is_empty():
			_with_cache(false)
			result = SimpleAI.decide(session, participant_id)
			SimpleAI._cache = null
			done = true
			return true
		var r: Array = pending[0]
		_search = SimpleAI.ShotSearch.new(session, r[0], r[1], r[2], r[3], r[4])
	return false


## Roda a decisão em modo de pré-busca: lista as buscas de mira que ainda não estão no cache.
func _probe() -> Array:
	_with_cache(true)
	SimpleAI._pending = []
	SimpleAI.decide(session, participant_id)
	var out := SimpleAI._pending
	SimpleAI._pending = []
	SimpleAI._prefetch = false
	SimpleAI._cache = null
	return out


func _with_cache(prefetch: bool) -> void:
	SimpleAI._cache = _cache
	SimpleAI._prefetch = prefetch


## Decide tudo de uma vez (testes e ferramentas).
func run_to_end() -> Dictionary:
	while not step(1 << 30):
		pass
	return result
