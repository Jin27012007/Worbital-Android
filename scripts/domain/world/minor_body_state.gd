class_name MinorBodyState
extends RefCounted
## Lua, asteroide ou planetoide em órbita controlada (pai: estrela ou planeta).
## O posto de extração pertence a um participante até ser destruído por impacto inimigo.

var entity_id: StringName
var definition_id: StringName
var kind: StringName
var orbit_id: StringName
var mass_um: float
var radius_uw: float
var owner_participant_id: StringName = &""
var outpost_integrity: int = 0
var claimed_round: int = 0
## Rodadas consecutivas sob o mesmo dono (modo de controle).
var control_streak: int = 0
## Rendimento extra temporário (descoberta de depósito).
var bonus_yield: int = 0
## Mina orbital instalada no corpo (dono); destrói a próxima nave inimiga que chegar.
var mine_owner_id: StringName = &""


func is_claimed() -> bool:
	return not String(owner_participant_id).is_empty()


func to_dict() -> Dictionary:
	var d := {"entity_id": String(entity_id), "definition_id": String(definition_id), "kind": String(kind),
		"orbit_id": String(orbit_id), "mass_um": mass_um, "radius_uw": radius_uw,
		"owner_participant_id": String(owner_participant_id), "outpost_integrity": outpost_integrity,
		"claimed_round": claimed_round, "control_streak": control_streak, "bonus_yield": bonus_yield}
	if not String(mine_owner_id).is_empty():
		d["mine_owner_id"] = String(mine_owner_id)
	return d


static func from_dict(d: Dictionary) -> MinorBodyState:
	var b := MinorBodyState.new()
	b.entity_id = StringName(d.get("entity_id", ""))
	b.definition_id = StringName(d.get("definition_id", ""))
	b.kind = StringName(d.get("kind", ""))
	b.orbit_id = StringName(d.get("orbit_id", ""))
	b.mass_um = float(d.get("mass_um", NAN))
	b.radius_uw = float(d.get("radius_uw", NAN))
	b.owner_participant_id = StringName(d.get("owner_participant_id", ""))
	b.mine_owner_id = StringName(d.get("mine_owner_id", ""))
	b.outpost_integrity = int(d.get("outpost_integrity", 0))
	b.claimed_round = int(d.get("claimed_round", 0))
	b.control_streak = int(d.get("control_streak", 0))
	b.bonus_yield = int(d.get("bonus_yield", 0))
	return b
