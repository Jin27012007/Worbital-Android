class_name CombatRules
extends RefCounted
## Regras de combate planetário básico: escudo primeiro, depois núcleo; reparo limitado.


## Aplica dano e retorna {"shield": absorvido, "core": aplicado ao núcleo}.
static func apply_damage(combat: PlanetCombatState, amount: int, round_number: int) -> Dictionary:
	var to_shield := mini(combat.shield, amount)
	combat.shield -= to_shield
	var to_core := mini(combat.core, amount - to_shield)
	combat.core -= to_core
	combat.last_damaged_round = round_number
	return {"shield": to_shield, "core": to_core}


static func projectile_damage(weapon: WeaponDefinition, research: ResearchState, catalog: ContentCatalog) -> int:
	var dmg := weapon.base_damage
	if weapon.damage_type == &"kinetic":
		for tech_id in research.completed:
			var tech := catalog.technology(tech_id)
			if tech != null and tech.effect_kind == TechnologyDefinition.EFFECT_KINETIC_DAMAGE_BONUS:
				dmg += tech.effect_value
	return dmg


static func repair_amount(combat: PlanetCombatState, scenario: ScenarioDefinition) -> int:
	return mini(scenario.repair_amount, combat.core_max - combat.core)


static func repair_costs(scenario: ScenarioDefinition) -> Dictionary:
	return {&"resource.metal": scenario.repair_metal_cost, &"resource.energy": scenario.repair_energy_cost}


## Escudo recarrega no fechamento da rodada R somente se não houve dano em R.
static func shield_recharge_eligible(combat: PlanetCombatState, round_number: int) -> bool:
	return combat.shield < combat.shield_max and combat.last_damaged_round < round_number
