class_name ResourceWalletState
extends RefCounted
## Saldos inteiros por recurso (proprietário: Economy). Nunca negativos.

var entity_id: StringName
var holder_entity_id: StringName
var balances: Dictionary = {}  # StringName -> int
var capacity: int = 0

## Economia unificada: só a Energia é moeda. Metal e Cristal das regras e do conteúdo valem
## Energia (com peso); os Dados continuam à parte como progresso de pesquisa dos laboratórios.
const UNIFIED: bool = true
const ENERGY_ID: StringName = &"resource.energy"
const FOLD_WEIGHT: Dictionary = {&"resource.metal": 1, &"resource.crystal": 3}


## Converte um dicionário de custos/ganhos para a moeda única (soma ponderada em Energia).
static func fold(costs: Dictionary) -> Dictionary:
	if not UNIFIED:
		return costs
	var out := {}
	for k in costs:
		var id := StringName(k)
		var w := int(FOLD_WEIGHT.get(id, 0))
		if w > 0:
			out[ENERGY_ID] = int(out.get(ENERGY_ID, 0)) + int(costs[k]) * w
		else:
			out[id] = int(out.get(id, 0)) + int(costs[k])
	return out


static func folds(resource_id: StringName) -> bool:
	return UNIFIED and FOLD_WEIGHT.has(resource_id)


## Saldo; para Metal/Cristal na economia unificada, quanto a Energia compraria desse recurso.
func get_balance(resource_id: StringName) -> int:
	if folds(resource_id):
		@warning_ignore("integer_division")
		return int(balances.get(ENERGY_ID, 0)) / int(FOLD_WEIGHT[resource_id])
	return int(balances.get(resource_id, 0))


func can_afford(costs: Dictionary) -> bool:
	var c := fold(costs)
	for k in c:
		if int(balances.get(k, 0)) < int(c[k]):
			return false
	return true


func debit(costs: Dictionary) -> void:
	assert(can_afford(costs), "débito sem validação")
	var c := fold(costs)
	for k in c:
		balances[k] = int(balances.get(k, 0)) - int(c[k])


## Credita respeitando a capacidade; retorna quanto foi efetivamente creditado
## (na unidade do recurso pedido).
func credit(resource_id: StringName, amount: int) -> int:
	if folds(resource_id):
		var w := int(FOLD_WEIGHT[resource_id])
		var got := credit(ENERGY_ID, amount * w)
		@warning_ignore("integer_division")
		return got / w
	var before := int(balances.get(resource_id, 0))
	var after := mini(capacity, before + amount)
	balances[resource_id] = after
	return after - before


## Move saldos de Metal/Cristal (cenários, saves antigos) para a Energia.
func normalize() -> void:
	if not UNIFIED:
		return
	for id in FOLD_WEIGHT:
		if balances.has(id):
			var v := int(balances[id]) * int(FOLD_WEIGHT[id])
			balances.erase(id)
			balances[ENERGY_ID] = mini(capacity, int(balances.get(ENERGY_ID, 0)) + v)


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
	w.normalize()
	return w
