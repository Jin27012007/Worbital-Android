class_name AmmoDefinition
extends ContentDefinition
## Munição de armas balísticas (SISTEMA_DE_COMBATE §7.1, P1). Altera dano, perfil e custo;
## a trajetória é a mesma da arma (a prévia continua exata).

@export var damage_pct: int = 100
## Parte do dano que ignora o escudo (perfurante).
@export var shield_bypass_pct: int = 0
## Tipo de dano resultante (vazio = o da arma). "explosive" atinge também slots vizinhos.
@export var damage_type_override: StringName = &""
@export var extra_metal_cost: int = 0
@export var extra_crystal_cost: int = 0
@export var required_technology_id: StringName


func expected_namespace() -> String:
	return "ammo"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if damage_pct < 50 or damage_pct > 150 or shield_bypass_pct < 0 or shield_bypass_pct > 60:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".damage")
	if extra_metal_cost < 0 or extra_crystal_cost < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	if not String(damage_type_override).is_empty() and not WeaponDefinition.DAMAGE_TYPES.has(damage_type_override):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".damage_type_override", damage_type_override)
	if not String(required_technology_id).is_empty() and not c.has_definition_of(required_technology_id, TechnologyDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_technology_id", required_technology_id)
