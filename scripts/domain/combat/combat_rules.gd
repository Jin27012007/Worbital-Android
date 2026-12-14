class_name CombatRules
extends RefCounted
## Regras de combate planetário: escudo primeiro, depois núcleo; reparo limitado.


## Aplica dano e retorna {"shield": dano absorvido, "shield_loss": pontos de escudo perdidos,
## "core": aplicado ao núcleo, "reduced": dano de núcleo evitado}.
## `absorb_pct`: cada ponto de escudo absorve (100+pct)% de dano (doutrina Fortificada).
## `core_reduction_pct`: redução do dano que passa do escudo (Bastião de Defesa).
static func apply_damage(combat: PlanetCombatState, amount: int, round_number: int,
		absorb_pct: int = 0, core_reduction_pct: int = 0) -> Dictionary:
	var shield_capacity := EconomyRules.apply_pct(combat.shield, absorb_pct)
	var absorbed := mini(shield_capacity, amount)
	var shield_loss := absorbed
	if absorb_pct != 0 and absorbed > 0:
		# perda = ceil(absorvido * 100 / (100 + pct)), limitada ao escudo existente
		@warning_ignore("integer_division")
		shield_loss = mini(combat.shield, (absorbed * 100 + 99 + absorb_pct) / (100 + absorb_pct))
	combat.shield -= shield_loss
	var through := amount - absorbed
	var reduced := 0
	if core_reduction_pct > 0 and through > 0:
		reduced = through - EconomyRules.apply_pct(through, -core_reduction_pct)
		through -= reduced
	var to_core := mini(combat.core, through)
	combat.core -= to_core
	combat.last_damaged_round = round_number
	return {"shield": absorbed, "shield_loss": shield_loss, "core": to_core, "reduced": reduced}


static func projectile_damage(weapon: WeaponDefinition, research: ResearchState, catalog: ContentCatalog) -> int:
	var dmg := weapon.base_damage
	for tech_id in research.completed:
		var tech := catalog.technology(tech_id)
		if tech == null:
			continue
		if weapon.damage_type == &"kinetic" and tech.effect_kind == TechnologyDefinition.EFFECT_KINETIC_DAMAGE_BONUS:
			dmg += tech.effect_value
		elif weapon.damage_type == &"energy" and tech.effect_kind == TechnologyDefinition.EFFECT_ENERGY_DAMAGE_BONUS:
			dmg += tech.effect_value
	return dmg


static func repair_costs(scenario: ScenarioDefinition) -> Dictionary:
	return {&"resource.metal": scenario.repair_metal_cost, &"resource.energy": scenario.repair_energy_cost}


## Escudo recarrega no fechamento da rodada R somente se não houve dano em R.
static func shield_recharge_eligible(combat: PlanetCombatState, round_number: int) -> bool:
	return combat.shield < combat.shield_max and combat.last_damaged_round < round_number
