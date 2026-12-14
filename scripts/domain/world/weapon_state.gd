class_name WeaponState
extends RefCounted
## Instância de arma criada pela construção de uma estrutura de arma.

var entity_id: StringName
var definition_id: StringName
var planet_id: StringName
var structure_id: StringName
## Primeira rodada em que pode disparar novamente.
var ready_round: int = 0


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "definition_id": String(definition_id), "planet_id": String(planet_id),
		"structure_id": String(structure_id), "ready_round": ready_round}


static func from_dict(d: Dictionary) -> WeaponState:
	var w := WeaponState.new()
	w.entity_id = StringName(d.get("entity_id", ""))
	w.definition_id = StringName(d.get("definition_id", ""))
	w.planet_id = StringName(d.get("planet_id", ""))
	w.structure_id = StringName(d.get("structure_id", ""))
	w.ready_round = int(d.get("ready_round", 0))
	return w
