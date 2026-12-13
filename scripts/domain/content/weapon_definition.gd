class_name WeaponDefinition
extends ContentDefinition

@export var weapon_class: StringName = &"ballistic"
@export var damage_type: StringName = &"kinetic"
@export var base_damage: int = 25
@export var energy_cost: int = 10
@export var metal_cost: int = 0
@export var min_speed_uw_s: float = 70.0
@export var max_speed_uw_s: float = 240.0
@export var projectile_lifetime_ticks: int = 900
@export var spawn_offset_uw: float = 2.0
@export var max_active_projectiles_per_owner: int = 3


func expected_namespace() -> String:
	return "weapon"


func speed_for_power(power: float) -> float:
	return lerpf(min_speed_uw_s, max_speed_uw_s, clampf(power, 0.0, 1.0))


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	if base_damage <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".base_damage")
	if energy_cost < 0 or metal_cost < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	r.check_positive(min_speed_uw_s, p + ".min_speed_uw_s")
	r.check_positive(max_speed_uw_s, p + ".max_speed_uw_s")
	if max_speed_uw_s < min_speed_uw_s:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_speed_uw_s", "menor que min")
	if projectile_lifetime_ticks <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".projectile_lifetime_ticks")
	r.check_non_negative(spawn_offset_uw, p + ".spawn_offset_uw")
	if max_active_projectiles_per_owner <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_active_projectiles_per_owner")
