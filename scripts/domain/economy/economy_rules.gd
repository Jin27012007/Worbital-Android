class_name EconomyRules
extends RefCounted
## Regras derivadas do planeta: custos, produção, capacidade, escudo, sensores e habilidades.
## Modificadores de arquétipo são aditivos, inteiros e limitados (FactionArchetype.MAX_ABS_MODIFIER);
## arredondamento único "meio para cima" em inteiros para preservar o determinismo.

const ENERGY: StringName = &"resource.energy"
const METAL: StringName = &"resource.metal"
const CRYSTAL: StringName = &"resource.crystal"
const SCIENCE: StringName = &"resource.science_data"
const SLICE_RESOURCES: Array[StringName] = [ENERGY, METAL, CRYSTAL, SCIENCE]
const ADVANCED_WEAPON_TAG: String = "weapon.advanced"
const BASE_RECYCLE_REFUND_PCT: int = 50
const MIN_PREVIEW_HORIZON_TICKS: int = 30
## Cancelar obra devolve 75% do Metal; reciclar destroços devolve 25%.
const CANCEL_REFUND_PCT: int = 75
const DEBRIS_REFUND_PCT: int = 25
## Reparo de estrutura: custo em Metal proporcional ao custo de construção.
const STRUCTURE_REPAIR_METAL_PCT: int = 40


## value * (100 + pct) / 100, arredondado meio para cima; nunca negativo.
static func apply_pct(value: int, pct: int) -> int:
	if pct == 0 or value <= 0:
		return value
	@warning_ignore("integer_division")
	return maxi(0, (value * (100 + pct) + 50) / 100)


static func archetype(catalog: ContentCatalog, state: MatchState, planet: PlanetState) -> FactionArchetype:
	return catalog.faction(state.archetype_id_of_planet(planet.entity_id))


static func mod(catalog: ContentCatalog, state: MatchState, planet: PlanetState, key: StringName) -> int:
	var a := archetype(catalog, state, planet)
	return a.modifier(key) if a != null else 0


static func tech_bonus(catalog: ContentCatalog, planet: PlanetState, effect_kind: StringName) -> int:
	var total := 0
	for tid in planet.research.completed:
		var t := catalog.technology(tid)
		if t != null and t.effect_kind == effect_kind:
			total += t.effect_value
	return total


## Primeira estrutura do planeta com a habilidade pronta nesta rodada, ou null.
static func ready_ability(catalog: ContentCatalog, planet: PlanetState, kind: StringName, round_number: int) -> StructureState:
	for s in planet.structures:
		if not s.is_operational():
			continue
		var d := catalog.structure(s.definition_id)
		if d != null and d.ability_kind == kind and s.ability_ready(round_number):
			return s
	return null


static func has_ability(catalog: ContentCatalog, planet: PlanetState, kind: StringName) -> bool:
	for s in planet.structures:
		if not s.is_operational():
			continue
		var d := catalog.structure(s.definition_id)
		if d != null and d.ability_kind == kind:
			return true
	return false


# ---------------------------------------------------------------- Custos

static func structure_costs(catalog: ContentCatalog, state: MatchState, planet: PlanetState, def: StructureDefinition) -> Dictionary:
	var pct := 0
	match def.category:
		StructureDefinition.CATEGORY_WEAPON:
			pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_WEAPON_METAL)
			if def.tags.has(ADVANCED_WEAPON_TAG):
				pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_ADV_WEAPON_METAL)
		StructureDefinition.CATEGORY_ECONOMIC:
			pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_ECONOMIC_METAL)
		StructureDefinition.CATEGORY_RESEARCH:
			pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_RESEARCH_METAL)
		StructureDefinition.CATEGORY_DEFENSE:
			pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_DEFENSE_METAL)
	if def.gravity_lens_um < 0.0 or (def.is_weapon() and catalog.weapon(def.grants_weapon_id) != null \
			and catalog.weapon(def.grants_weapon_id).weapon_class == &"gravitic"):
		pct += mod(catalog, state, planet, FactionArchetype.MOD_COST_GRAVITIC_METAL)
	var metal := apply_pct(def.metal_cost, pct)
	var discount := ready_ability(catalog, planet, StructureDefinition.ABILITY_BUILD_DISCOUNT, state.round_number)
	if discount != null:
		metal = apply_pct(metal, -catalog.structure(discount.definition_id).ability_value)
	var out := {METAL: metal, ENERGY: def.energy_cost}
	if def.crystal_cost > 0:
		out[CRYSTAL] = def.crystal_cost
	return out


## Modo de combate livre ativo (disparos sem custo).
static func is_free_fire(catalog: ContentCatalog, state: MatchState) -> bool:
	var m := catalog.mode(state.mode_id)
	return m != null and m.free_fire


static func fire_costs(catalog: ContentCatalog, state: MatchState, planet: PlanetState, wdef: WeaponDefinition) -> Dictionary:
	var metal := apply_pct(wdef.metal_cost, mod(catalog, state, planet, FactionArchetype.MOD_FIRE_METAL))
	var energy := wdef.energy_cost
	if wdef.damage_type in [&"energy", &"thermal", &"electromagnetic"]:
		energy = apply_pct(energy, mod(catalog, state, planet, FactionArchetype.MOD_ACTIVE_ENERGY))
	if metal > 0 and ready_ability(catalog, planet, StructureDefinition.ABILITY_FREE_SHOT_METAL, state.round_number) != null:
		metal = 0
	if state.is_solar_fury():
		metal = 0  # fúria solar: a estrela alimenta as armas, só a Energia paga o disparo
	return {METAL: metal, ENERGY: energy}


static func research_data_cost(catalog: ContentCatalog, state: MatchState, planet: PlanetState, tech: TechnologyDefinition) -> int:
	if tech.tier == 1:
		return maxi(1, apply_pct(tech.data_cost, mod(catalog, state, planet, FactionArchetype.MOD_RESEARCH_TIER1_COST)))
	return tech.data_cost


static func research_start_costs(tech: TechnologyDefinition) -> Dictionary:
	var out := {ENERGY: tech.energy_start_cost}
	if tech.crystal_start_cost > 0:
		out[CRYSTAL] = tech.crystal_start_cost
	return out


static func recycle_refund(catalog: ContentCatalog, state: MatchState, planet: PlanetState, def: StructureDefinition,
		st: StructureState = null) -> Dictionary:
	var metal := 0
	if st != null and st.is_destroyed():
		@warning_ignore("integer_division")
		return {METAL: def.metal_cost * DEBRIS_REFUND_PCT / 100}
	if st != null and not st.is_complete():
		@warning_ignore("integer_division")
		return {METAL: structure_costs(catalog, state, planet, def)[METAL] * CANCEL_REFUND_PCT / 100}
	if ready_ability(catalog, planet, StructureDefinition.ABILITY_FREE_RECYCLE, state.round_number) != null:
		metal = def.metal_cost
	else:
		var pct := BASE_RECYCLE_REFUND_PCT + mod(catalog, state, planet, FactionArchetype.MOD_RECYCLE_REFUND)
		@warning_ignore("integer_division")
		metal = def.metal_cost * pct / 100
	# Cristal e Dados não são devolvidos (CONCEITO_BASE §7.4).
	return {METAL: metal}


# ---------------------------------------------------------------- Produção e capacidade

## Produção bruta por recurso, em ordem estável.
static func production_for(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> Dictionary:
	var by_structures := {ENERGY: 0, METAL: 0, CRYSTAL: 0, SCIENCE: 0}
	var metal_tech := tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_METAL_PER_MINE)
	var energy_tech := tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_ENERGY_PER_REACTOR)
	var pdef := catalog.planet(planet.definition_id)
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def == null or String(def.produces_resource_id).is_empty():
			continue
		var amount := def.production_per_round
		if def.produces_resource_id == METAL:
			amount += metal_tech + (pdef.mine_bonus if pdef != null and def.definition_id == &"structure.basic_mine" else 0)
		elif def.produces_resource_id == ENERGY:
			amount += energy_tech + (pdef.reactor_bonus if pdef != null else 0)
		elif def.produces_resource_id == SCIENCE:
			amount += pdef.laboratory_bonus if pdef != null else 0
		# Estruturas danificadas produzem menos (FISICA_PLANETARIA §17.2).
		@warning_ignore("integer_division")
		amount = (amount * s.efficiency_pct() + 50) / 100
		by_structures[def.produces_resource_id] = int(by_structures.get(def.produces_resource_id, 0)) + amount
	by_structures[METAL] = apply_pct(by_structures[METAL], mod(catalog, state, planet, FactionArchetype.MOD_PRODUCTION_METAL))
	by_structures[ENERGY] = apply_pct(by_structures[ENERGY], mod(catalog, state, planet, FactionArchetype.MOD_PRODUCTION_ENERGY))
	by_structures[SCIENCE] = apply_pct(by_structures[SCIENCE], mod(catalog, state, planet, FactionArchetype.MOD_PRODUCTION_SCIENCE))
	by_structures[CRYSTAL] = apply_pct(by_structures[CRYSTAL], mod(catalog, state, planet, FactionArchetype.MOD_PRODUCTION_CRYSTAL))
	var prod := {
		ENERGY: scenario.base_energy_per_round + int(by_structures[ENERGY]),
		METAL: scenario.base_metal_per_round + int(by_structures[METAL]),
		CRYSTAL: int(by_structures[CRYSTAL]),
		SCIENCE: int(by_structures[SCIENCE]),
	}
	# Postos de extração em corpos menores ocupados pelo dono do planeta.
	var owner := state.owner_participant_of_planet(planet.entity_id)
	if owner != null:
		var extraction := tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_EXTRACTION_BONUS)
		for b in state.bodies_owned_by(owner.entity_id):
			var bdef := catalog.minor_body(b.definition_id)
			if bdef == null or bdef.yield_per_round <= 0:
				continue
			var res := bdef.yield_resource_id
			prod[res] = int(prod.get(res, 0)) + bdef.yield_per_round + b.bonus_yield + extraction
	for e in state.active_events():
		var ed := catalog.dynamic_event(e.definition_id)
		if ed == null:
			continue
		if ed.effect_kind == DynamicEventDefinition.EFFECT_RESOURCE_RAIN:
			prod[METAL] = int(prod[METAL]) + ed.effect_value
		elif ed.effect_kind == DynamicEventDefinition.EFFECT_VOLCANIC_ACTIVITY and is_volcanic(catalog, planet):
			prod[METAL] = int(prod[METAL]) + ed.effect_value
	return prod


static func is_volcanic(catalog: ContentCatalog, planet: PlanetState) -> bool:
	var pdef := catalog.planet(planet.definition_id)
	return pdef != null and (pdef.composition == &"volcanic" or pdef.secondary_composition == &"volcanic")


## Atividade vulcânica ativa impede a recarga do escudo em planetas vulcânicos.
static func shield_recharge_blocked(catalog: ContentCatalog, state: MatchState, planet: PlanetState) -> bool:
	if not is_volcanic(catalog, planet):
		return false
	for e in state.active_events():
		var ed := catalog.dynamic_event(e.definition_id)
		if ed != null and ed.effect_kind == DynamicEventDefinition.EFFECT_VOLCANIC_ACTIVITY:
			return true
	return false


## Na economia unificada uma só reserva guarda o que antes eram três: capacidade em dobro.
const UNIFIED_CAPACITY_MULT: int = 2


static func base_capacity(scenario: ScenarioDefinition) -> int:
	return scenario.storage_capacity * (UNIFIED_CAPACITY_MULT if ResourceWalletState.UNIFIED else 1)


static func capacity_for(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> int:
	var cap := base_capacity(scenario)
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			cap += def.storage_bonus * (UNIFIED_CAPACITY_MULT if ResourceWalletState.UNIFIED else 1)
	return apply_pct(cap, mod(catalog, state, planet, FactionArchetype.MOD_STORAGE))


static func shield_max_for(catalog: ContentCatalog, planet: PlanetState, scenario: ScenarioDefinition) -> int:
	var v := scenario.shield_max + tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_SHIELD_MAX_BONUS)
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.shield_max_bonus
	return v


static func shield_recharge_for(catalog: ContentCatalog, planet: PlanetState, scenario: ScenarioDefinition) -> int:
	var v := scenario.shield_recharge_per_round
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.shield_recharge_bonus
	return v


static func shield_recharge_cost(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> Dictionary:
	return {ENERGY: apply_pct(scenario.shield_recharge_energy_cost, mod(catalog, state, planet, FactionArchetype.MOD_ACTIVE_ENERGY))}


static func repair_amount_for(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> int:
	var v := scenario.repair_amount
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.repair_bonus
	v = apply_pct(v, mod(catalog, state, planet, FactionArchetype.MOD_REPAIR))
	return mini(v, planet.combat.core_max - planet.combat.core)


static func intercept_charges_for(catalog: ContentCatalog, planet: PlanetState) -> int:
	var v := 0
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.intercept_charges_per_round
	if v > 0:
		v += tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_INTERCEPT_CHARGES)
	return v


static func decoy_charges_for(catalog: ContentCatalog, planet: PlanetState) -> int:
	var v := 0
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.decoy_charges_per_round
	return v


## Horizonte da prévia de mira do dono do planeta. A IA usa exatamente a mesma regra.
static func preview_horizon_for(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> int:
	if scenario.preview_horizon_ticks <= 0:
		return 0
	var v := scenario.preview_horizon_ticks + tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_PREVIEW_HORIZON)
	for s in planet.operational_structures():
		var def := catalog.structure(s.definition_id)
		if def != null:
			v += def.preview_horizon_bonus_ticks
	var pdef := catalog.planet(planet.definition_id)
	var protection := PlanetDefinition.magnetic_protection_pct(pdef.magnetic_field) if pdef != null else 0
	for e in state.active_events():
		var ed := catalog.dynamic_event(e.definition_id)
		if ed != null and ed.effect_kind == DynamicEventDefinition.EFFECT_PREVIEW_PENALTY:
			# Campo magnético reduz a interferência (FISICA_PLANETARIA §3).
			@warning_ignore("integer_division")
			v -= ed.effect_value * (100 - protection) / 100
	return maxi(MIN_PREVIEW_HORIZON_TICKS, v)


## Recalcula atributos derivados após construir/reciclar/pesquisar; aplica limites.
static func recompute_derived(catalog: ContentCatalog, state: MatchState, planet: PlanetState, scenario: ScenarioDefinition) -> void:
	planet.wallet.capacity = capacity_for(catalog, state, planet, scenario)
	for k in planet.wallet.balances.keys():
		planet.wallet.balances[k] = mini(int(planet.wallet.balances[k]), planet.wallet.capacity)
	planet.combat.shield_max = shield_max_for(catalog, planet, scenario)
	planet.combat.shield = mini(planet.combat.shield, planet.combat.shield_max)
	planet.combat.intercept_charges = mini(planet.combat.intercept_charges, intercept_charges_for(catalog, planet))


## Custo de disparo com munição (soma os extras da munição; Cristal só se houver).
static func fire_costs_with_ammo(catalog: ContentCatalog, state: MatchState, planet: PlanetState, wdef: WeaponDefinition, ammo: AmmoDefinition) -> Dictionary:
	if is_free_fire(catalog, state):
		return {METAL: 0, ENERGY: 0}
	var out := fire_costs(catalog, state, planet, wdef)
	if ammo != null:
		out[METAL] = int(out[METAL]) + ammo.extra_metal_cost
		if ammo.extra_crystal_cost > 0:
			out[CRYSTAL] = ammo.extra_crystal_cost
	return out


## Com o planeta, aplica o modificador de casco do arquétipo (Corsária).
static func ship_costs(sdef: ShipDefinition, catalog: ContentCatalog = null, state: MatchState = null, planet: PlanetState = null) -> Dictionary:
	var metal := sdef.metal_cost
	if catalog != null and planet != null:
		metal = apply_pct(metal, mod(catalog, state, planet, FactionArchetype.MOD_COST_SHIP_METAL))
	var out := {METAL: metal, ENERGY: sdef.energy_cost}
	if sdef.crystal_cost > 0:
		out[CRYSTAL] = sdef.crystal_cost
	return out


static func ship_speed(catalog: ContentCatalog, state: MatchState, planet: PlanetState, sdef: ShipDefinition) -> float:
	var pct := mod(catalog, state, planet, FactionArchetype.MOD_SHIP_SPEED) + tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_SHIP_SPEED)
	return sdef.speed_uw_per_round * float(100 + pct) / 100.0


static func structure_repair_costs(def: StructureDefinition) -> Dictionary:
	@warning_ignore("integer_division")
	return {METAL: maxi(5, def.metal_cost * STRUCTURE_REPAIR_METAL_PCT / 100), ENERGY: 5}


## Redução percentual do dano a estruturas (tecnologia de blindagem) e aumento por doutrina.
static func structure_damage_pct(catalog: ContentCatalog, state: MatchState, planet: PlanetState, def: StructureDefinition) -> int:
	var pct := -tech_bonus(catalog, planet, TechnologyDefinition.EFFECT_STRUCTURE_ARMOR)
	if def != null and def.produces_resource_id == ENERGY:
		pct += mod(catalog, state, planet, FactionArchetype.MOD_REACTOR_DAMAGE)
	return pct


## Motivo de bloqueio de construção (vazio = pode construir, ignorando slot e custo).
static func build_block_reason(catalog: ContentCatalog, state: MatchState, planet: PlanetState, def: StructureDefinition) -> StringName:
	if not def.buildable:
		return &"ERR_NOT_BUILDABLE"
	if not String(def.exclusive_archetype_id).is_empty() and def.exclusive_archetype_id != state.archetype_id_of_planet(planet.entity_id):
		return &"ERR_NOT_OWNER"
	if def.max_per_planet > 0 and planet.count_structure(def.definition_id) >= def.max_per_planet:
		return &"ERR_LIMIT_REACHED"
	if not String(def.required_structure_id).is_empty() and not planet.has_structure(def.required_structure_id):
		return &"ERR_REQUIREMENT_NOT_MET"
	if not String(def.required_technology_id).is_empty() and not planet.research.has_completed(def.required_technology_id):
		return &"ERR_REQUIREMENT_NOT_MET"
	return &""
