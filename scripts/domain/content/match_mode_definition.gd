class_name MatchModeDefinition
extends ContentDefinition
## Modo/variante de duelo (CONDICOES_DE_VITORIA §4.1, P0/P1). A destruição do núcleo sempre
## encerra a partida; o modo define o que decide no limite de rodadas e condições extras.

const VICTORY_CORE: StringName = &"core"         # clássico: desempate por pontuação e núcleo
const VICTORY_POINTS: StringName = &"points"     # maior pontuação no limite
const VICTORY_CONTROL: StringName = &"control"   # manter o planetoide N rodadas seguidas
const VICTORY_SURVIVAL: StringName = &"survival" # P4: resistir até o limite contra a coalizão das IAs
const VICTORY_ECONOMY: StringName = &"economy"   # P3: domínio econômico (pontos de economia acumulados)
const VICTORY_INCURSION: StringName = &"incursion" # repelir ou destruir o planeta errante da fenda
const VICTORY_KINDS: Array[StringName] = [VICTORY_CORE, VICTORY_POINTS, VICTORY_CONTROL, VICTORY_SURVIVAL, VICTORY_ECONOMY, VICTORY_INCURSION]

@export var victory_kind: StringName = VICTORY_CORE
## 0 = usa o limite do cenário.
@export var max_rounds: int = 0
@export var control_rounds_to_win: int = 6
@export var objective_ids: PackedStringArray = PackedStringArray()
## Combate livre: disparos sem custo de Energia/Metal/Cristal (munições incluídas).
@export var free_fire: bool = false
## Combate livre: todas as estruturas de arma instaladas no início e todas as munições liberadas.
@export var full_arsenal: bool = false
## Sobrevivência: IAs aliadas entre si contra os humanos.
@export var ai_coalition: bool = false
## Domínio econômico: pontos de economia para vencer.
@export var economy_target: int = 0
## Incursão: rodadas até o planeta errante chegar ao alvo pela rota nominal.
@export var incursion_eta_rounds: int = 0
## Incursão tripla: errantes neutros extras (de outras fendas) além do intruso.
@export var incursion_escorts: int = 0
## Incursão: tecnologias que o planeta alvo já começa sabendo (o prazo é curto demais para pesquisar do zero).
@export var target_starting_technology_ids: PackedStringArray = PackedStringArray()

## Limite de rodadas tratado como "sem limite" na interface.
const UNLIMITED_ROUNDS: int = 999


func expected_namespace() -> String:
	return "mode"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not VICTORY_KINDS.has(victory_kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".victory_kind", victory_kind)
	if victory_kind == VICTORY_ECONOMY and economy_target <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".economy_target")
	if victory_kind == VICTORY_INCURSION and incursion_eta_rounds <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".incursion_eta_rounds")
	if max_rounds < 0 or control_rounds_to_win < 1:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".limits")
	for tid in target_starting_technology_ids:
		if not c.has_definition_of(StringName(tid), TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".target_starting_technology_ids", tid)
	for oid in objective_ids:
		if not c.has_definition_of(StringName(oid), ObjectiveDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".objective_ids", oid)
