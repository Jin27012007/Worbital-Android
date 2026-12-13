class_name ResearchState
extends RefCounted
## Componente de pesquisa (proprietário: Research). Um projeto ativo por planeta.

var active_technology_id: StringName = &""
var progress: int = 0
var completed: Array[StringName] = []


func has_completed(id: StringName) -> bool:
	return completed.has(id)


func to_dict() -> Dictionary:
	var c := []
	for id in completed:
		c.append(String(id))
	return {"active_technology_id": String(active_technology_id), "progress": progress, "completed": c}


static func from_dict(d: Dictionary) -> ResearchState:
	var r := ResearchState.new()
	r.active_technology_id = StringName(d.get("active_technology_id", ""))
	r.progress = int(d.get("progress", 0))
	for id in d.get("completed", []):
		r.completed.append(StringName(id))
	return r
