class_name FactionArchetype
extends ContentDefinition
## Arquétipo planetário (especialização/doutrina, CONCEITO_BASE §7.6). Escolhido antes da partida.
## Bônus e limitações são modificadores percentuais aditivos e limitados (§7.6.1, §7.7):
## nunca se multiplicam entre doutrina, tecnologia e estrutura.

## Chaves de modificador aceitas (valor em pontos percentuais, inteiro).
const MOD_PRODUCTION_METAL: StringName = &"production.metal_pct"       # sobre Minas/Refinarias
const MOD_PRODUCTION_ENERGY: StringName = &"production.energy_pct"     # sobre Reatores
const MOD_PRODUCTION_SCIENCE: StringName = &"production.science_pct"   # sobre Laboratórios
const MOD_COST_WEAPON_METAL: StringName = &"cost.weapon_metal_pct"     # construir qualquer estrutura de arma
const MOD_COST_ADV_WEAPON_METAL: StringName = &"cost.advanced_weapon_metal_pct"  # armas com tag weapon.advanced
const MOD_COST_ECONOMIC_METAL: StringName = &"cost.economic_metal_pct" # construir estruturas econômicas
const MOD_COST_DEFENSE_METAL: StringName = &"cost.defense_metal_pct"   # construir defesas
const MOD_COST_RESEARCH_METAL: StringName = &"cost.research_metal_pct" # construir Laboratório
const MOD_FIRE_METAL: StringName = &"cost.fire_metal_pct"              # munição por disparo
const MOD_ACTIVE_ENERGY: StringName = &"cost.active_energy_pct"        # escudo e armas energéticas
const MOD_SHIELD_ABSORB: StringName = &"defense.shield_absorb_pct"
const MOD_REPAIR: StringName = &"defense.repair_pct"
const MOD_STORAGE: StringName = &"storage.capacity_pct"
const MOD_RESEARCH_TIER1_COST: StringName = &"research.tier1_data_cost_pct"
const MOD_RECYCLE_REFUND: StringName = &"recycle.refund_pct"
const MOD_REACTOR_DAMAGE: StringName = &"defense.reactor_damage_pct"   # dano recebido por Reatores
const MOD_SHIP_SPEED: StringName = &"logistics.ship_speed_pct"         # velocidade de naves
const MOD_DISPERSION_PCT: StringName = &"combat.dispersion_pct"        # dispersão das armas (negativo = mais precisa)
const MOD_PRODUCTION_CRYSTAL: StringName = &"production.crystal_pct"   # sobre Refinarias
const MOD_COST_SHIP_METAL: StringName = &"cost.ship_metal_pct"         # cascos de naves
const MOD_COST_GRAVITIC_METAL: StringName = &"cost.gravitic_metal_pct" # armas gravíticas e lentes gravitacionais
const MOD_DAMAGE_PCT: StringName = &"combat.damage_pct"                # dano de cada projétil
const KNOWN_MODIFIERS: Array[StringName] = [
	MOD_PRODUCTION_METAL, MOD_PRODUCTION_ENERGY, MOD_PRODUCTION_SCIENCE, MOD_COST_WEAPON_METAL, MOD_COST_ADV_WEAPON_METAL,
	MOD_COST_ECONOMIC_METAL, MOD_COST_DEFENSE_METAL, MOD_COST_RESEARCH_METAL, MOD_FIRE_METAL,
	MOD_ACTIVE_ENERGY, MOD_SHIELD_ABSORB, MOD_REPAIR, MOD_STORAGE, MOD_RESEARCH_TIER1_COST,
	MOD_RECYCLE_REFUND, MOD_REACTOR_DAMAGE, MOD_SHIP_SPEED, MOD_DISPERSION_PCT,
	MOD_PRODUCTION_CRYSTAL, MOD_COST_SHIP_METAL, MOD_COST_GRAVITIC_METAL, MOD_DAMAGE_PCT,
]
## Limite absoluto de cada modificador (anti-snowball).
const MAX_ABS_MODIFIER: int = 25

@export var doctrine_id: StringName = &"doctrine.balanced"
@export var personality_profile_id: StringName = &"personality.neutral"
@export var display_color: Color = Color.WHITE
## Uma das três doutrinas do primeiro protótipo de progressão (§7.6.3); as demais são experimentais.
@export var prototype_core: bool = false
## Chave de modificador -> pontos percentuais.
@export var modifiers: Dictionary = {}
@export var exclusive_structure_id: StringName
@export var signature_technology_ids: PackedStringArray = PackedStringArray()
## Estruturas já instaladas no início. Nem toda doutrina começa com arma.
@export var starting_structure_ids: PackedStringArray = PackedStringArray()
@export var bonus_key: StringName
@export var limitation_key: StringName
@export var playstyle_key: StringName
@export var counterplay_key: StringName
## Ordem de preferência de construção/pesquisa da IA que usar este arquétipo.
@export var ai_build_bias: PackedStringArray = PackedStringArray()
@export var ai_research_bias: PackedStringArray = PackedStringArray()


func expected_namespace() -> String:
	return "faction"


func modifier(key: StringName) -> int:
	return int(modifiers.get(String(key), modifiers.get(key, 0)))


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	for k in modifiers:
		if not KNOWN_MODIFIERS.has(StringName(k)):
			r.add_error(&"ERR_UNKNOWN_ENUM", p + ".modifiers", str(k))
		var v: Variant = modifiers[k]
		if typeof(v) != TYPE_INT or absi(int(v)) > MAX_ABS_MODIFIER:
			r.add_error(&"ERR_OUT_OF_RANGE", p + ".modifiers." + str(k), str(v))
	if not String(exclusive_structure_id).is_empty():
		var sdef := c.structure(exclusive_structure_id)
		if sdef == null:
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".exclusive_structure_id", exclusive_structure_id)
		elif sdef.exclusive_archetype_id != definition_id:
			r.add_error(&"ERR_RELATION", p + ".exclusive_structure_id", "estrutura não aponta de volta")
	for id in signature_technology_ids:
		if not c.has_definition_of(StringName(id), TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".signature_technology_ids", id)
	for id in starting_structure_ids:
		var sdef := c.structure(StringName(id))
		if sdef == null:
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".starting_structure_ids", id)
		elif not String(sdef.exclusive_archetype_id).is_empty():
			r.add_error(&"ERR_RELATION", p + ".starting_structure_ids", "estrutura exclusiva não é concedida gratuitamente")
	for id in ai_build_bias:
		if not c.has_definition_of(StringName(id), StructureDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".ai_build_bias", id)
	for id in ai_research_bias:
		if not c.has_definition_of(StringName(id), TechnologyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".ai_research_bias", id)
