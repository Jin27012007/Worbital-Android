class_name PlanetCombatState
extends RefCounted
## Componente de combate (proprietário: Combat).

var core: int
var core_max: int
var shield: int
var shield_max: int
var last_damaged_round: int = -1
var repair_ready_round: int = 0
## Cargas de interceptação restantes nesta rodada (defesas automáticas).
var intercept_charges: int = 0
## Última rodada sob efeito de pulso eletromagnético (-1 = nunca).
var emp_until_round: int = -1
## Iscas restantes nesta rodada (desviam mísseis e foguetes antes do impacto).
var decoy_charges: int = 0


func to_dict() -> Dictionary:
	var d := {"core": core, "core_max": core_max, "shield": shield, "shield_max": shield_max,
		"last_damaged_round": last_damaged_round, "repair_ready_round": repair_ready_round, "intercept_charges": intercept_charges}
	if emp_until_round >= 0:  # só quando houve EMP: saves/checksums antigos não mudam
		d["emp_until_round"] = emp_until_round
	if decoy_charges > 0:
		d["decoy_charges"] = decoy_charges
	return d


static func from_dict(d: Dictionary) -> PlanetCombatState:
	var c := PlanetCombatState.new()
	c.core = int(d.get("core", -1))
	c.core_max = int(d.get("core_max", 0))
	c.shield = int(d.get("shield", -1))
	c.shield_max = int(d.get("shield_max", -1))
	c.last_damaged_round = int(d.get("last_damaged_round", -1))
	c.repair_ready_round = int(d.get("repair_ready_round", 0))
	c.intercept_charges = int(d.get("intercept_charges", 0))
	c.emp_until_round = int(d.get("emp_until_round", -1))
	c.decoy_charges = int(d.get("decoy_charges", 0))
	return c
