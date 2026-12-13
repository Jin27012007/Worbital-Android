class_name ResourceWalletState
extends RefCounted
## Saldos inteiros por recurso (proprietário: Economy). Nunca negativos.

var entity_id: StringName
var holder_entity_id: StringName
var balances: Dictionary = {}  # StringName -> int
var capacity: int = 0


func get_balance(resource_id: StringName) -> int:
	return int(balances.get(resource_id, 0))


func can_afford(costs: Dictionary) -> bool:
	for k in costs:
		if get_balance(k) < int(costs[k]):
			return false
	return true


func debit(costs: Dictionary) -> void:
	assert(can_afford(costs), "débito sem validação")
	for k in costs:
		balances[k] = get_balance(k) - int(costs[k])


## Credita respeitando a capacidade; retorna quanto foi efetivamente creditado.
func credit(resource_id: StringName, amount: int) -> int:
	var before := get_balance(resource_id)
	var after := mini(capacity, before + amount)
	balances[resource_id] = after
	return after - before


func to_dict() -> Dictionary:
	var b := {}
	for k in balances:
		b[String(k)] = int(balances[k])
	return {"entity_id": String(entity_id), "holder_entity_id": String(holder_entity_id),
		"balances": b, "capacity": capacity}


static func from_dict(d: Dictionary) -> ResourceWalletState:
	var w := ResourceWalletState.new()
	w.entity_id = StringName(d.get("entity_id", ""))
	w.holder_entity_id = StringName(d.get("holder_entity_id", ""))
	w.capacity = int(d.get("capacity", 0))
	var b: Dictionary = d.get("balances", {})
	var keys := b.keys()
	keys.sort()
	for k in keys:
		w.balances[StringName(k)] = int(b[k])
	return w
