class_name ScoreRules
extends RefCounted
## Pontuação pública por categoria (CONDICOES_DE_VITORIA §6). Critérios fixos e visíveis:
## militar recompensa dano real ao núcleo e destruição de ativos; território recompensa
## controle mantido; economia usa produção (não estoque); pesquisa, exploração e objetivos.

const MILITARY: String = "military"
const TERRITORY: String = "territory"
const ECONOMY: String = "economy"
const RESEARCH: String = "research"
const EXPLORATION: String = "exploration"
const OBJECTIVES: String = "objectives"
const CATEGORIES: Array[String] = [MILITARY, TERRITORY, ECONOMY, RESEARCH, EXPLORATION, OBJECTIVES]

const PER_STRUCTURE_DESTROYED: int = 5
const PER_OUTPOST_DESTROYED: int = 5
const PER_TECHNOLOGY: int = 5
const PER_SURVEY: int = 3
## 1 ponto a cada N unidades produzidas na rodada.
const ECONOMY_DIVISOR: int = 10

## Estatísticas acumuladas por participante (objetivos de evento).
const STAT_CORE_DAMAGE: String = "core_damage_dealt"
const STAT_STRUCTURES_DESTROYED: String = "structures_destroyed"
const STAT_WEAPONS_DESTROYED: String = "weapon_structures_destroyed"
const STAT_MAX_BODIES: String = "max_bodies_held"


static func add_stat(state: MatchState, participant_id: StringName, key: String, amount: int) -> void:
	var d: Dictionary = state.stats.get(String(participant_id), {})
	d[key] = int(d.get(key, 0)) + amount
	state.stats[String(participant_id)] = d


static func stat(state: MatchState, participant_id: StringName, key: String) -> int:
	return int((state.stats.get(String(participant_id), {}) as Dictionary).get(key, 0))


static func set_max_stat(state: MatchState, participant_id: StringName, key: String, value: int) -> void:
	if value > stat(state, participant_id, key):
		var d: Dictionary = state.stats.get(String(participant_id), {})
		d[key] = value
		state.stats[String(participant_id)] = d
