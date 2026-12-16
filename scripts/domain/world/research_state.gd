class_name ResearchState
extends RefCounted
## Componente de pesquisa (proprietário: Research). Um projeto ativo por planeta.

var active_technology_id: StringName = &""
var progress: int = 0
var completed: Array[StringName] = []
## Pesquisa pausável (ECONOMIA_E_PROGRESSAO): pausada não consome Dados; ao trocar de projeto
## o progresso do pausado fica guardado e volta sem novo custo de início.
var paused: bool = false
var shelved: Dictionary = {}  # technology_id (String) -> progresso


func has_completed(id: StringName) -> bool:
	return completed.has(id)


func to_dict() -> Dictionary:
	var c := []
	for id in completed:
		c.append(String(id))
	var d := {"active_technology_id": String(active_technology_id), "progress": progress, "completed": c}
	if paused:
		d["paused"] = true
	if not shelved.is_empty():
		d["shelved"] = shelved.duplicate()
	return d


static func from_dict(d: Dictionary) -> ResearchState:
	var r := ResearchState.new()
	r.active_technology_id = StringName(d.get("active_technology_id", ""))
	r.progress = int(d.get("progress", 0))
	for id in d.get("completed", []):
		r.completed.append(StringName(id))
	r.paused = bool(d.get("paused", false))
	var sh: Dictionary = d.get("shelved", {})
	for k in sh:
		r.shelved[String(k)] = int(sh[k])
	return r
