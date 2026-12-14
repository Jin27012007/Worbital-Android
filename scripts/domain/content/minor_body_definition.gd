class_name MinorBodyDefinition
extends ContentDefinition
## Corpo menor (DINAMICA_ORBITAL §4–6, P1): lua, asteroide ou planetoide. Bloqueia projéteis,
## pode ter gravidade própria e oferece um ponto de extração que rende por rodada depois
## de ocupado por um extrator. Um impacto inimigo destrói o posto e devolve o corpo à neutralidade.

const KIND_MOON: StringName = &"moon"
const KIND_ASTEROID: StringName = &"asteroid"
const KIND_PLANETOID: StringName = &"planetoid"
const KINDS: Array[StringName] = [KIND_MOON, KIND_ASTEROID, KIND_PLANETOID]

@export var kind: StringName = KIND_ASTEROID
@export var composition: StringName = &"rocky"
@export var base_mass_um: float = 0.0
@export var base_radius_uw: float = 6.0
@export_group("Extração")
@export var yield_resource_id: StringName = &"resource.metal"
@export var yield_per_round: int = 0
## Pontos de controle por rodada ocupada (modo de controle e pontuação territorial).
@export var control_points_per_round: int = 1
@export var outpost_integrity: int = 20
@export_group("Visual")
@export var base_color: Color = Color(0.6, 0.55, 0.5)


func expected_namespace() -> String:
	return "body"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not KINDS.has(kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".kind", kind)
	if not PlanetDefinition.COMPOSITIONS.has(composition):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".composition", composition)
	r.check_non_negative(base_mass_um, p + ".base_mass_um")
	r.check_positive(base_radius_uw, p + ".base_radius_uw")
	if yield_per_round < 0 or control_points_per_round < 0 or outpost_integrity <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".yield")
	if yield_per_round > 0 and not c.has_definition_of(yield_resource_id, ResourceDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".yield_resource_id", yield_resource_id)
