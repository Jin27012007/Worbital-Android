class_name TechnologyDefinition
extends ContentDefinition

const EFFECT_KINETIC_DAMAGE_BONUS: StringName = &"combat.kinetic_damage_bonus"
const EFFECT_SHIELD_MAX_BONUS: StringName = &"combat.shield_max_bonus"
const KNOWN_EFFECTS: Array[StringName] = [EFFECT_KINETIC_DAMAGE_BONUS, EFFECT_SHIELD_MAX_BONUS]

@export var data_cost: int = 24
@export var max_data_per_round: int = 6
@export var energy_start_cost: int = 0
@export var required_structure_id: StringName = &"structure.basic_laboratory"
@export var prerequisites: PackedStringArray = PackedStringArray()
@export var effect_kind: StringName
@export var effect_value: int = 0


func expected_namespace() -> String:
	return "technology"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if data_cost <= 0 or max_data_per_round <= 0 or energy_start_cost < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	if not KNOWN_EFFECTS.has(effect_kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".effect_kind", effect_kind)
	if not String(required_structure_id).is_empty() and not c.has_definition_of(required_structure_id, StructureDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_structure_id", required_structure_id)
	for pre in prerequisites:
		if not c.has_definition_of(StringName(pre), TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".prerequisites", pre)
