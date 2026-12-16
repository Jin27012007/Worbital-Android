class_name ShipDefinition
extends ContentDefinition
## Nave do primeiro protótipo orbital (NAVES_FROTAS P0/P1): rota em linha entre dois pontos
## orbitais com ETA em rodadas, sem física newtoniana. Sonda dá informação; extrator ocupa
## um corpo menor. Pode ser abatida por defesas automáticas do planeta-alvo ao chegar.

const ROLE_PROBE: StringName = &"probe"
const ROLE_EXTRACTOR: StringName = &"extractor"
## P1: corveta ataca o planeta-alvo ao chegar; cargueiro traz várias rodadas de rendimento de um
## posto próprio; mina orbital fica num corpo menor e destrói a próxima nave inimiga que chegar lá.
const ROLE_CORVETTE: StringName = &"corvette"
const ROLE_CARGO: StringName = &"cargo"
const ROLE_MINE: StringName = &"mine"
## P2: fragata fica em órbita do planeta inimigo e ataca a cada rodada (cerco), com casco que o
## antiaéreo e os interceptadores desgastam; interceptador patrulha um planeta próprio ou aliado,
## soma carga de interceptação e enfrenta as naves inimigas que chegam.
const ROLE_FRIGATE: StringName = &"frigate"
const ROLE_INTERCEPTOR: StringName = &"interceptor"
const ROLES: Array[StringName] = [ROLE_PROBE, ROLE_EXTRACTOR, ROLE_CORVETTE, ROLE_CARGO, ROLE_MINE, ROLE_FRIGATE, ROLE_INTERCEPTOR]
const ATTACK_ROLES: Array[StringName] = [ROLE_CORVETTE, ROLE_FRIGATE, ROLE_INTERCEPTOR]

@export var role: StringName = ROLE_PROBE
@export var metal_cost: int = 0
@export var energy_cost: int = 0
@export var crystal_cost: int = 0
## Distância percorrida por rodada (UW).
@export var speed_uw_per_round: float = 250.0
@export var required_structure_id: StringName
## Sonda: rodadas de informação sobre o planeta visitado.
@export var intel_rounds: int = 0
@export var max_active_per_owner: int = 2
@export var required_technology_id: StringName
## Corveta: dano do ataque na chegada (escudo primeiro, como um impacto cinético).
@export var attack_damage: int = 0
## Cargueiro: rodadas de rendimento do posto entregues na chegada.
@export var cargo_rounds: int = 0
## Pontos de casco: cada carga de antiaéreo ou ataque de interceptador tira 1 (ou `attack_damage`).
@export var hull_points: int = 1
## Rodadas em posição depois de chegar (cerco da fragata, patrulha do interceptador).
@export var station_rounds: int = 0


func is_stationed_role() -> bool:
	return role == ROLE_FRIGATE or role == ROLE_INTERCEPTOR


func expected_namespace() -> String:
	return "ship"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not ROLES.has(role):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".role", role)
	if not String(required_technology_id).is_empty() and not c.has_definition_of(required_technology_id, TechnologyDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_technology_id", required_technology_id)
	if ATTACK_ROLES.has(role) != (attack_damage > 0) or (role == ROLE_CARGO) != (cargo_rounds > 0):
		r.add_error(&"ERR_RELATION", p + ".role", "parâmetros do papel")
	if hull_points < 1 or is_stationed_role() != (station_rounds > 0):
		r.add_error(&"ERR_RELATION", p + ".role", "parâmetros do papel")
	if metal_cost < 0 or energy_cost < 0 or crystal_cost < 0 or intel_rounds < 0 or max_active_per_owner < 1:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	r.check_positive(speed_uw_per_round, p + ".speed_uw_per_round")
	if not String(required_structure_id).is_empty() and not c.has_definition_of(required_structure_id, StructureDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_structure_id", required_structure_id)
