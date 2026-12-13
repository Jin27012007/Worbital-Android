class_name ResourceDefinition
extends ContentDefinition

@export var unit_kind: StringName = &"unit"
@export var precision_digits: int = 0
@export var is_stockpilable: bool = true
@export var enabled_in_scenario_slice: bool = true


func expected_namespace() -> String:
	return "resource"


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	if precision_digits != 0:
		# A fatia atual usa saldos inteiros; outras precisões exigem decisão explícita.
		r.add_error(&"ERR_UNSUPPORTED_PRECISION", p + ".precision_digits")
