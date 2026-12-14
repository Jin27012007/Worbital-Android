class_name SimConstants
extends RefCounted
## Constantes de simulação compartilhadas. Parâmetros de balanceamento NÃO ficam aqui:
## eles pertencem aos Resources de cenário e de conteúdo.

const TICKS_PER_SECOND: int = 60
const DT: float = 1.0 / 60.0
const GAME_VERSION: String = "0.3.0"
const GAME_RULES_VERSION: int = 3
const SIMULATION_VERSION: int = 2
const COMMAND_SCHEMA_VERSION: int = 1
const EVENT_SCHEMA_VERSION: int = 1


static func ticks_to_seconds(ticks: float) -> float:
	return ticks / float(TICKS_PER_SECOND)
