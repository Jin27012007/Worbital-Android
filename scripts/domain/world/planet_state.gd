class_name PlanetState
extends RefCounted
## Instância de planeta composta por componentes. Posição é derivada da órbita.

var entity_id: StringName
var definition_id: StringName
var system_id: StringName
var orbit_id: StringName
var mass_um: float
var radius_uw: float
var owner_faction_id: StringName
var build_slots: int = 3
var combat: PlanetCombatState = PlanetCombatState.new()
var wallet: ResourceWalletState = ResourceWalletState.new()
var research: ResearchState = ResearchState.new()
var structures: Array[StructureState] = []
## Crateras persistentes (apresentação e leitura): {"angle": rad no referencial do planeta, "size": int, "round": int}.
var craters: Array = []


## Planeta neutro: sem dono, sem economia; é obstáculo e fonte de gravidade (partidas customizadas).
func is_neutral() -> bool:
	return String(owner_faction_id).is_empty()


func free_slot_index() -> int:
	var used := {}
	for s in structures:
		used[s.slot_index] = true
	for i in build_slots:
		if not used.has(i):
			return i
	return -1


## Existe estrutura operacional com esta definição (requisitos de construção e pesquisa).
func has_structure(definition: StringName) -> bool:
	for s in structures:
		if s.definition_id == definition and s.is_operational():
			return true
	return false


func operational_structures() -> Array[StructureState]:
	var out: Array[StructureState] = []
	for s in structures:
		if s.is_operational():
			out.append(s)
	return out


func structure_at_slot(slot: int) -> StructureState:
	for s in structures:
		if s.slot_index == slot:
			return s
	return null


func count_structure(definition: StringName) -> int:
	var n := 0
	for s in structures:
		if s.definition_id == definition:
			n += 1
	return n


func get_structure(id: StringName) -> StructureState:
	for s in structures:
		if s.entity_id == id:
			return s
	return null


func to_dict() -> Dictionary:
	var st := []
	for s in structures:
		st.append(s.to_dict())
	return {
		"entity_id": String(entity_id), "definition_id": String(definition_id),
		"system_id": String(system_id), "orbit_id": String(orbit_id),
		"mass_um": mass_um, "radius_uw": radius_uw, "owner_faction_id": String(owner_faction_id),
		"build_slots": build_slots, "combat": combat.to_dict(), "wallet": wallet.to_dict(),
		"research": research.to_dict(), "structures": st, "craters": craters.duplicate(true),
	}


static func from_dict(d: Dictionary) -> PlanetState:
	var p := PlanetState.new()
	p.entity_id = StringName(d.get("entity_id", ""))
	p.definition_id = StringName(d.get("definition_id", ""))
	p.system_id = StringName(d.get("system_id", ""))
	p.orbit_id = StringName(d.get("orbit_id", ""))
	p.mass_um = float(d.get("mass_um", NAN))
	p.radius_uw = float(d.get("radius_uw", NAN))
	p.owner_faction_id = StringName(d.get("owner_faction_id", ""))
	p.build_slots = int(d.get("build_slots", 0))
	p.combat = PlanetCombatState.from_dict(d.get("combat", {}))
	p.wallet = ResourceWalletState.from_dict(d.get("wallet", {}))
	p.research = ResearchState.from_dict(d.get("research", {}))
	p.craters = (d.get("craters", []) as Array).duplicate(true)
	for sd in d.get("structures", []):
		p.structures.append(StructureState.from_dict(sd))
	return p
