class_name TechnologyDefinition
extends ContentDefinition
## Tecnologia de um ramo e nível (CONCEITO_BASE §7.5). Melhorias numéricas são moderadas;
## várias tecnologias apenas desbloqueiam estruturas/armas (efeito `unlock.structure`).

const EFFECT_KINETIC_DAMAGE_BONUS: StringName = &"combat.kinetic_damage_bonus"
const EFFECT_ENERGY_DAMAGE_BONUS: StringName = &"combat.energy_damage_bonus"
const EFFECT_SHIELD_MAX_BONUS: StringName = &"combat.shield_max_bonus"
const EFFECT_METAL_PER_MINE: StringName = &"economy.metal_per_producer_bonus"
const EFFECT_ENERGY_PER_REACTOR: StringName = &"economy.energy_per_producer_bonus"
const EFFECT_PREVIEW_HORIZON: StringName = &"sensor.preview_horizon_bonus"
const EFFECT_INTERCEPT_CHARGES: StringName = &"defense.intercept_charges_bonus"
const EFFECT_UNLOCK_STRUCTURE: StringName = &"unlock.structure"
const EFFECT_EXPLOSIVE_DAMAGE_BONUS: StringName = &"combat.explosive_damage_bonus"
const EFFECT_STRUCTURE_ARMOR: StringName = &"defense.structure_armor_pct"
const EFFECT_SHIP_SPEED: StringName = &"logistics.ship_speed_pct"
const EFFECT_EXTRACTION_BONUS: StringName = &"logistics.extraction_bonus"
const EFFECT_UNLOCK_SHIP: StringName = &"unlock.ship"
const KNOWN_EFFECTS: Array[StringName] = [EFFECT_KINETIC_DAMAGE_BONUS, EFFECT_ENERGY_DAMAGE_BONUS,
	EFFECT_SHIELD_MAX_BONUS, EFFECT_METAL_PER_MINE, EFFECT_ENERGY_PER_REACTOR, EFFECT_PREVIEW_HORIZON,
	EFFECT_INTERCEPT_CHARGES, EFFECT_UNLOCK_STRUCTURE, EFFECT_EXPLOSIVE_DAMAGE_BONUS, EFFECT_STRUCTURE_ARMOR,
	EFFECT_SHIP_SPEED, EFFECT_EXTRACTION_BONUS, EFFECT_UNLOCK_SHIP]
const BRANCHES: Array[StringName] = [&"industry", &"energy", &"artillery", &"defense"]

@export var branch: StringName = &"artillery"
@export_range(1, 4) var tier: int = 1
@export var data_cost: int = 24
@export var max_data_per_round: int = 6
@export var energy_start_cost: int = 0
@export var crystal_start_cost: int = 0
@export var required_structure_id: StringName = &"structure.basic_laboratory"
@export var prerequisites: PackedStringArray = PackedStringArray()
@export var effect_kind: StringName
@export var effect_value: int = 0
## Alvo do efeito (estrutura desbloqueada).
@export var effect_target_id: StringName


func expected_namespace() -> String:
	return "technology"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if data_cost <= 0 or max_data_per_round <= 0 or energy_start_cost < 0 or crystal_start_cost < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	if not BRANCHES.has(branch):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".branch", branch)
	if tier < 1 or tier > 4:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".tier")
	if not KNOWN_EFFECTS.has(effect_kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".effect_kind", effect_kind)
	if effect_kind == EFFECT_UNLOCK_STRUCTURE:
		var s := c.structure(effect_target_id)
		if s == null or s.required_technology_id != definition_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".effect_target_id", effect_target_id)
	if effect_kind == EFFECT_UNLOCK_SHIP:
		var sh := c.ship(effect_target_id)
		if sh == null or sh.required_technology_id != definition_id:
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".effect_target_id", effect_target_id)
	if not String(required_structure_id).is_empty() and not c.has_definition_of(required_structure_id, StructureDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_structure_id", required_structure_id)
	for pre in prerequisites:
		if not c.has_definition_of(StringName(pre), TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".prerequisites", pre)
		elif c.technology(StringName(pre)).tier > tier:
			r.add_error(&"ERR_RELATION", p + ".prerequisites", "pré-requisito de nível superior")
