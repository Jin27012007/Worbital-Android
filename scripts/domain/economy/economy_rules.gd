class_name EconomyRules
extends RefCounted

const ENERGY: StringName = &"resource.energy"
const METAL: StringName = &"resource.metal"
const SCIENCE: StringName = &"resource.science_data"
const SLICE_RESOURCES: Array[StringName] = [ENERGY, METAL, SCIENCE]


## Produção bruta por recurso, em ordem estável.
static func production_for(planet: PlanetState, scenario: ScenarioDefinition, catalog: ContentCatalog) -> Dictionary:
	var prod := {ENERGY: scenario.base_energy_per_round, METAL: scenario.base_metal_per_round, SCIENCE: 0}
	for s in planet.structures:
		var def := catalog.structure(s.definition_id)
		if def != null and not String(def.produces_resource_id).is_empty():
			prod[def.produces_resource_id] = int(prod.get(def.produces_resource_id, 0)) + def.production_per_round
	return prod


static func structure_costs(def: StructureDefinition) -> Dictionary:
	return {METAL: def.metal_cost, ENERGY: def.energy_cost}


static func weapon_costs(def: WeaponDefinition) -> Dictionary:
	return {METAL: def.metal_cost, ENERGY: def.energy_cost}
