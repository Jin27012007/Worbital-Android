class_name CampaignDefinition
extends ContentDefinition
## Campanha roteirizada curta: grafo de missões por pré-requisitos (CAMPANHA §9, P0/P1).

@export var mission_ids: PackedStringArray = PackedStringArray()
@export var intro_key: StringName
@export var epilogue_key: StringName
## Limite dos bônus acumulados (anti-snowball entre missões).
@export var max_bonus_metal: int = 60
@export var max_bonus_crystal: int = 20


func expected_namespace() -> String:
	return "campaign"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if mission_ids.is_empty():
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".mission_ids")
	for m in mission_ids:
		if not c.has_definition_of(StringName(m), MissionDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".mission_ids", m)
