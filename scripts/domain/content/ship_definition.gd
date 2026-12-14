class_name ShipDefinition
extends ContentDefinition
## Nave do primeiro protótipo orbital (NAVES_FROTAS P0/P1): rota em linha entre dois pontos
## orbitais com ETA em rodadas, sem física newtoniana. Sonda dá informação; extrator ocupa
## um corpo menor. Pode ser abatida por defesas automáticas do planeta-alvo ao chegar.

const ROLE_PROBE: StringName = &"probe"
const ROLE_EXTRACTOR: StringName = &"extractor"
const ROLES: Array[StringName] = [ROLE_PROBE, ROLE_EXTRACTOR]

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


func expected_namespace() -> String:
	return "ship"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not ROLES.has(role):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".role", role)
	if metal_cost < 0 or energy_cost < 0 or crystal_cost < 0 or intel_rounds < 0 or max_active_per_owner < 1:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	r.check_positive(speed_uw_per_round, p + ".speed_uw_per_round")
	if not String(required_structure_id).is_empty() and not c.has_definition_of(required_structure_id, StructureDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_structure_id", required_structure_id)
