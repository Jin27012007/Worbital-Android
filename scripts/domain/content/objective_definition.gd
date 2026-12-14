class_name ObjectiveDefinition
extends ContentDefinition
## Objetivo secundário público (CONDICOES_DE_VITORIA §5, P1): o primeiro lado a cumpri-lo
## recebe a recompensa. Tem custo de oportunidade e não substitui a condição principal.

const KIND_CLAIM_BODY: StringName = &"objective.claim_body_kind"         # param = tipo do corpo
const KIND_RESEARCH_TIER: StringName = &"objective.research_tier"        # value = nível
const KIND_DESTROY_STRUCTURE: StringName = &"objective.destroy_enemy_structure"  # param = categoria ("" = qualquer)
const KIND_FIRST_CORE_HIT: StringName = &"objective.first_core_hit"
const KIND_HOLD_BODIES: StringName = &"objective.hold_bodies"            # value = quantidade simultânea
const KINDS: Array[StringName] = [KIND_CLAIM_BODY, KIND_RESEARCH_TIER, KIND_DESTROY_STRUCTURE, KIND_FIRST_CORE_HIT, KIND_HOLD_BODIES]

@export var kind: StringName = KIND_FIRST_CORE_HIT
@export var param: StringName = &""
@export var value: int = 0
@export var reward_resource_id: StringName = &""
@export var reward_amount: int = 0
@export var reward_score: int = 10


func expected_namespace() -> String:
	return "objective"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not KINDS.has(kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".kind", kind)
	if reward_amount < 0 or reward_score < 0 or value < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".reward")
	if reward_amount > 0 and not c.has_definition_of(reward_resource_id, ResourceDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".reward_resource_id", reward_resource_id)
	if kind == KIND_CLAIM_BODY and not MinorBodyDefinition.KINDS.has(param):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".param", param)
