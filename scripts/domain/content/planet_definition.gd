class_name PlanetDefinition
extends ContentDefinition
## Perfis de composição/atmosfera/superfície ficam para a etapa de Física Planetária;
## nesta fatia o planeta tem apenas propriedades físicas e visuais.

@export var base_mass_um: float = 1.0
@export var base_radius_uw: float = 1.0
@export var build_slots: int = 3
@export_group("Visual")
@export var base_color: Color = Color(0.3, 0.6, 1.0)
@export var accent_color: Color = Color(0.8, 0.9, 1.0)


func expected_namespace() -> String:
	return "planet"


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	r.check_positive(base_mass_um, p + ".base_mass_um")
	r.check_positive(base_radius_uw, p + ".base_radius_uw")
	if build_slots < 0 or build_slots > 12:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".build_slots")
