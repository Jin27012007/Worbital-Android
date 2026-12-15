class_name CombatRules
extends RefCounted
## Regras de combate planetário (SISTEMA_DE_COMBATE §5.2): interceptação (na sessão) → escudo →
## estrutura no slot atingido (dano localizado) → núcleo. Reparo limitado.

## Parte do dano que passa do escudo e atinge a estrutura do slot, por tipo de dano.
## Térmico aquece módulos (mais à estrutura); eletromagnético quase não fere a estrutura;
## sísmico se propaga pela crosta (estrutura e vizinhas).
const STRUCTURE_SHARE_PCT := {&"kinetic": 50, &"explosive": 60, &"energy": 35, &"thermal": 70,
	&"electromagnetic": 20, &"seismic": 75}
## Dano adicional nas estruturas dos slots vizinhos, por tipo (não reduz o núcleo).
const EXPLOSIVE_SPLASH_PCT: int = 25
const SPLASH_PCT := {&"explosive": 25, &"seismic": 35}
## Multiplicador contra o escudo: o pulso eletromagnético drena o dobro.
const SHIELD_MULT := {&"electromagnetic": 2}
## % do dano que chega ao núcleo depois de escudo e estrutura.
const CORE_PCT := {&"electromagnetic": 50, &"seismic": 50}
## Tipos que não podem, sozinhos, zerar o núcleo (SISTEMA_DE_COMBATE §7.4: carga sísmica).
const NON_LETHAL_TYPES: Array[StringName] = [&"seismic"]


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


static func projectile_damage(weapon: WeaponDefinition, research: ResearchState, catalog: ContentCatalog, ammo: AmmoDefinition = null) -> int:
	var dmg := weapon.base_damage
	var dtype := damage_type_of(weapon, ammo)
	for tech_id in research.completed:
		var tech := catalog.technology(tech_id)
		if tech == null:
			continue
		if dtype == &"kinetic" and tech.effect_kind == TechnologyDefinition.EFFECT_KINETIC_DAMAGE_BONUS:
			dmg += tech.effect_value
		elif dtype == &"energy" and tech.effect_kind == TechnologyDefinition.EFFECT_ENERGY_DAMAGE_BONUS:
			dmg += tech.effect_value
		elif dtype == &"explosive" and tech.effect_kind == TechnologyDefinition.EFFECT_EXPLOSIVE_DAMAGE_BONUS:
			dmg += tech.effect_value
	if ammo != null:
		dmg = maxi(1, EconomyRules.apply_pct(dmg, ammo.damage_pct - 100))
	return dmg


static func damage_type_of(weapon: WeaponDefinition, ammo: AmmoDefinition) -> StringName:
	if ammo != null and not String(ammo.damage_type_override).is_empty():
		return ammo.damage_type_override
	return weapon.damage_type


## Impacto completo num planeta. `slot` = slot sob o ponto de impacto.
## Retorna {"shield", "shield_loss", "core", "reduced", "structures": [{id, damage, destroyed}], "slot"}.
## `profile` (opcional) sobrescreve o perfil do tipo de dano: "structure_share_pct", "splash_pct"
## (-1 = o do tipo) e "splash_radius" (slots de cada lado).
static func resolve_planet_impact(catalog: ContentCatalog, state: MatchState, planet: PlanetState,
		damage: int, damage_type: StringName, shield_bypass_pct: int, slot: int,
		absorb_pct: int, core_reduction_pct: int, profile: Dictionary = {}) -> Dictionary:
	var c := planet.combat
	# 1. Escudo (parte perfurante ignora o escudo; o eletromagnético drena em dobro).
	@warning_ignore("integer_division")
	var bypass := damage * clampi(shield_bypass_pct, 0, 60) / 100
	var mult := int(SHIELD_MULT.get(damage_type, 1))
	var to_shield := (damage - bypass) * mult
	var shield_capacity := EconomyRules.apply_pct(c.shield, absorb_pct)
	var absorbed := mini(shield_capacity, to_shield)
	var shield_loss := absorbed
	if absorb_pct != 0 and absorbed > 0:
		@warning_ignore("integer_division")
		shield_loss = mini(c.shield, (absorbed * 100 + 99 + absorb_pct) / (100 + absorb_pct))
	c.shield -= shield_loss
	@warning_ignore("integer_division")
	var through := bypass + (to_shield - absorbed) / mult
	var report := {"shield": absorbed, "shield_loss": shield_loss, "core": 0, "reduced": 0, "structures": [], "slot": slot}
	c.last_damaged_round = state.round_number
	if through <= 0:
		return report
	# 2. Estrutura no slot atingido (inclusive em obra); destroços não protegem.
	var st := planet.structure_at_slot(slot)
	var to_core := through
	var share_pct := int(profile.get("structure_share_pct", -1))
	if share_pct < 0:
		share_pct = int(STRUCTURE_SHARE_PCT.get(damage_type, 50))
	if st != null and not st.is_destroyed():
		@warning_ignore("integer_division")
		var share := through * share_pct / 100
		var protected := mini(share, st.integrity)
		to_core -= protected
		_damage_structure(catalog, state, planet, st, share, report)
	# Estilhaços (explosivos, sísmicos, fragmentação) atingem também os vizinhos.
	var splash := int(profile.get("splash_pct", -1))
	if splash < 0:
		splash = int(SPLASH_PCT.get(damage_type, 0))
	if splash > 0:
		for n in PlanetSurface.slots_around(slot, planet.build_slots, int(profile.get("splash_radius", 1))):
			var ns := planet.structure_at_slot(n)
			if ns != null and not ns.is_destroyed():
				@warning_ignore("integer_division")
				_damage_structure(catalog, state, planet, ns, through * splash / 100, report)
	var core_pct := int(CORE_PCT.get(damage_type, 100))
	if core_pct != 100 and to_core > 0:
		to_core = EconomyRules.apply_pct(to_core, core_pct - 100)
	# 3. Núcleo: resistência da composição e redução de habilidade.
	var pdef := catalog.planet(planet.definition_id)
	if pdef != null and pdef.core_resistance_pct != 0:
		to_core = EconomyRules.apply_pct(to_core, -pdef.core_resistance_pct)
	if core_reduction_pct > 0 and to_core > 0:
		var reduced := to_core - EconomyRules.apply_pct(to_core, -core_reduction_pct)
		to_core -= reduced
		report["reduced"] = reduced
	var floor_core := 1 if NON_LETHAL_TYPES.has(damage_type) else 0
	report["core"] = clampi(to_core, 0, maxi(0, c.core - floor_core))
	c.core -= int(report["core"])
	return report


static func _damage_structure(catalog: ContentCatalog, state: MatchState, planet: PlanetState, st: StructureState,
		amount: int, report: Dictionary) -> void:
	var def := catalog.structure(st.definition_id)
	var dmg := EconomyRules.apply_pct(amount, EconomyRules.structure_damage_pct(catalog, state, planet, def))
	dmg = mini(st.integrity, maxi(0, dmg))
	if dmg <= 0:
		return
	st.integrity -= dmg
	(report["structures"] as Array).append({"id": String(st.entity_id), "definition_id": String(st.definition_id),
		"damage": dmg, "destroyed": st.is_destroyed()})


static func repair_costs(scenario: ScenarioDefinition) -> Dictionary:
	return {&"resource.metal": scenario.repair_metal_cost, &"resource.energy": scenario.repair_energy_cost}


## Escudo recarrega no fechamento da rodada R somente se não houve dano em R.
static func shield_recharge_eligible(combat: PlanetCombatState, round_number: int) -> bool:
	return combat.shield < combat.shield_max and combat.last_damaged_round < round_number
