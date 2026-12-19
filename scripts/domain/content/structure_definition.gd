class_name StructureDefinition
extends ContentDefinition
## Estrutura planetária (CONCEITO_BASE §7.3). Ocupa um slot. Armas e defesas automáticas
## também são estruturas: um planeta só dispara com uma estrutura de arma instalada.

const CATEGORY_ECONOMIC: StringName = &"economic"
const CATEGORY_RESEARCH: StringName = &"research"
const CATEGORY_SUPPORT: StringName = &"support"
const CATEGORY_DEFENSE: StringName = &"defense"
const CATEGORY_WEAPON: StringName = &"weapon"
const CATEGORIES: Array[StringName] = [CATEGORY_ECONOMIC, CATEGORY_RESEARCH, CATEGORY_SUPPORT, CATEGORY_DEFENSE, CATEGORY_WEAPON]

## Habilidades com recarga em rodadas (estruturas exclusivas, §7.6.1).
const ABILITY_BUILD_DISCOUNT: StringName = &"ability.build_discount_pct"
const ABILITY_ENERGY_RELEASE: StringName = &"ability.energy_release"
const ABILITY_FREE_SHOT_METAL: StringName = &"ability.free_shot_metal"
const ABILITY_IMPACT_REDUCTION: StringName = &"ability.impact_reduction_pct"
const ABILITY_INTEL: StringName = &"ability.intel"
const ABILITY_FREE_RECYCLE: StringName = &"ability.free_recycle"
const ABILITY_METAL_RELEASE: StringName = &"ability.metal_release"      # +N Metal no fechamento da rodada
const ABILITY_SHIELD_BURST: StringName = &"ability.shield_burst"        # restaura N de escudo no fechamento
const ABILITY_OVERCHARGE: StringName = &"ability.overcharge_pct"        # próximo disparo com +N% de dano
const ABILITIES: Array[StringName] = [ABILITY_BUILD_DISCOUNT, ABILITY_ENERGY_RELEASE, ABILITY_FREE_SHOT_METAL,
	ABILITY_IMPACT_REDUCTION, ABILITY_INTEL, ABILITY_FREE_RECYCLE, ABILITY_METAL_RELEASE, ABILITY_SHIELD_BURST, ABILITY_OVERCHARGE]

@export var category: StringName = CATEGORY_ECONOMIC
@export_group("Custos")
@export var metal_cost: int = 0
@export var energy_cost: int = 0
@export var crystal_cost: int = 0
@export var max_per_planet: int = 0  # 0 = sem limite além dos slots
@export var recyclable: bool = true
## Rodadas de obra (0 = instalada ao confirmar). Em obra, a estrutura não funciona.
@export var build_rounds: int = 0
## Integridade (dano localizado, FISICA_PLANETARIA §17).
@export var integrity: int = 40
@export_group("Requisitos")
@export var required_structure_id: StringName
@export var required_technology_id: StringName
## Estrutura exclusiva de um arquétipo (máx. 1, não concedida gratuitamente).
@export var exclusive_archetype_id: StringName
@export_group("Efeitos")
@export var produces_resource_id: StringName
@export var production_per_round: int = 0
@export var storage_bonus: int = 0
@export var shield_max_bonus: int = 0
@export var shield_recharge_bonus: int = 0
@export var repair_bonus: int = 0
@export var preview_horizon_bonus_ticks: int = 0
@export var grants_weapon_id: StringName
@export_group("Defesa automática")
@export var intercept_range_uw: float = 0.0
@export var intercept_charges_per_round: int = 0
@export var intercept_energy_cost: int = 0
@export_group("Contramedidas")
## Blindagem reativa / campo de dispersão: reduz o dano de impacto dos tipos listados (soma limitada a 50%).
@export var damage_reduction_types: PackedStringArray = PackedStringArray()
@export var damage_reduction_pct: int = 0
## Reparador automático: integridade devolvida por rodada à estrutura mais avariada.
@export var auto_repair_per_round: int = 0
## Lançador de iscas: mísseis e foguetes desviados por rodada antes do impacto.
@export var decoy_charges_per_round: int = 0
## Lente gravitacional: massa negativa (UM) presa ao planeta; repele projéteis que passam perto.
@export var gravity_lens_um: float = 0.0
## Errantes da fenda: propulsor que corrige a rota rumo ao alvo (UW/s por correção). Não se constrói.
@export var thruster_dv_uw_s: float = 0.0
## false: só aparece instalada pelo jogo (propulsores dos errantes), nunca no menu de obras.
@export var buildable: bool = true
@export_group("Habilidade")
@export var ability_kind: StringName
@export var ability_value: int = 0
@export var ability_cooldown_rounds: int = 0


func expected_namespace() -> String:
	return "structure"


func is_weapon() -> bool:
	return category == CATEGORY_WEAPON


func is_interceptor() -> bool:
	return intercept_charges_per_round > 0


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not CATEGORIES.has(category):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".category", category)
	if build_rounds < 0 or build_rounds > 4 or integrity <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".build")
	if metal_cost < 0 or energy_cost < 0 or crystal_cost < 0 or max_per_planet < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	for v in [production_per_round, storage_bonus, shield_max_bonus, shield_recharge_bonus, repair_bonus,
			preview_horizon_bonus_ticks, intercept_charges_per_round, intercept_energy_cost, ability_value, ability_cooldown_rounds,
			damage_reduction_pct, auto_repair_per_round, decoy_charges_per_round]:
		if int(v) < 0:
			r.add_error(&"ERR_OUT_OF_RANGE", p + ".effects", str(v))
	if gravity_lens_um > 0.0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".gravity_lens_um", "a lente só repele (valor <= 0)")
	if not String(produces_resource_id).is_empty() and not c.has_definition_of(produces_resource_id, ResourceDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".produces_resource_id", produces_resource_id)
	if not String(required_structure_id).is_empty() and not c.has_definition_of(required_structure_id, StructureDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_structure_id", required_structure_id)
	if not String(required_technology_id).is_empty() and not c.has_definition_of(required_technology_id, TechnologyDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".required_technology_id", required_technology_id)
	if not String(exclusive_archetype_id).is_empty():
		if not c.has_definition_of(exclusive_archetype_id, FactionArchetype):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".exclusive_archetype_id", exclusive_archetype_id)
		if max_per_planet != 1:
			r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_per_planet", "exclusiva exige máximo 1")
	if is_weapon() != not String(grants_weapon_id).is_empty():
		r.add_error(&"ERR_RELATION", p + ".grants_weapon_id", "estrutura de arma exige arma e vice-versa")
	if not String(grants_weapon_id).is_empty() and not c.has_definition_of(grants_weapon_id, WeaponDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".grants_weapon_id", grants_weapon_id)
	if is_interceptor():
		r.check_positive(intercept_range_uw, p + ".intercept_range_uw")
	if damage_reduction_pct > 50 or (damage_reduction_pct > 0) != (not damage_reduction_types.is_empty()):
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".damage_reduction")
	for t in damage_reduction_types:
		if not WeaponDefinition.DAMAGE_TYPES.has(StringName(t)):
			r.add_error(&"ERR_UNKNOWN_ENUM", p + ".damage_reduction_types", t)
	if not String(ability_kind).is_empty() and not ABILITIES.has(ability_kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".ability_kind", ability_kind)
