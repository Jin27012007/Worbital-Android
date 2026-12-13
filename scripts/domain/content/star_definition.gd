class_name StarDefinition
extends ContentDefinition

@export var spectral_class: StringName = &"G"
@export var base_mass_um: float = 1.0
@export var base_radius_uw: float = 1.0
@export var base_temperature_k: float = 5800.0
@export var base_luminosity: float = 1.0
@export_group("Visual")
@export var core_color: Color = Color(1.0, 0.85, 0.45)
@export var glow_color: Color = Color(1.0, 0.6, 0.2, 0.35)

const SPECTRAL_CLASSES: Array[StringName] = [&"O", &"B", &"A", &"F", &"G", &"K", &"M"]


func expected_namespace() -> String:
	return "star"


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	if not SPECTRAL_CLASSES.has(spectral_class):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".spectral_class", spectral_class)
	r.check_positive(base_mass_um, p + ".base_mass_um")
	r.check_positive(base_radius_uw, p + ".base_radius_uw")
	r.check_positive(base_temperature_k, p + ".base_temperature_k")
	r.check_non_negative(base_luminosity, p + ".base_luminosity")
