class_name StructureDefinition
extends ContentDefinition

@export var metal_cost: int = 0
@export var energy_cost: int = 0
@export var produces_resource_id: StringName
@export var production_per_round: int = 0


func expected_namespace() -> String:
	return "structure"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if metal_cost < 0 or energy_cost < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	if production_per_round < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".production_per_round")
	if not String(produces_resource_id).is_empty() and not c.has_definition_of(produces_resource_id, ResourceDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".produces_resource_id", produces_resource_id)
