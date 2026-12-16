class_name CampaignDefinition
extends ContentDefinition
## Campanha roteirizada curta: grafo de missões por pré-requisitos (CAMPANHA §9, P0/P1).

@export var mission_ids: PackedStringArray = PackedStringArray()
@export var intro_key: StringName
@export var epilogue_key: StringName
## Limite dos bônus acumulados (anti-snowball entre missões).
@export var max_bonus_metal: int = 60
@export var max_bonus_crystal: int = 20


func expected_namespace() -> String:
	return "campaign"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if mission_ids.is_empty():
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".mission_ids")
	for m in mission_ids:
		if not c.has_definition_of(StringName(m), MissionDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".mission_ids", m)
	if r.is_valid():
		_validate_graph(r, c, p)


## Grafo de missões (CAMPANHA P2): pré-requisitos dentro da campanha, sem ciclos, toda missão
## alcançável, grupos de escolha com duas ou mais opções e ao menos um final.
func _validate_graph(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	var ids := {}
	for m in mission_ids:
		ids[String(m)] = true
	var groups := {}
	var endings := 0
	for m in mission_ids:
		var md := c.mission(StringName(m))
		for req in md.requires_mission_ids:
			if not ids.has(String(req)):
				r.add_error(&"ERR_RELATION", p + ".mission_ids", "%s exige missão fora da campanha" % m)
		if not String(md.branch_group).is_empty():
			groups[String(md.branch_group)] = int(groups.get(String(md.branch_group), 0)) + 1
		if not String(md.ending_key).is_empty():
			endings += 1
	for g in groups:
		if int(groups[g]) < 2:
			r.add_error(&"ERR_RELATION", p + ".branch_group", "grupo %s com uma só opção" % g)
	# Ordem topológica: tudo alcançável e sem ciclos.
	var done := {}
	var progress := true
	while progress:
		progress = false
		for m in mission_ids:
			if done.has(String(m)):
				continue
			var ok := true
			for req in c.mission(StringName(m)).requires_mission_ids:
				if not done.has(String(req)):
					ok = false
			if ok:
				done[String(m)] = true
				progress = true
	if done.size() != mission_ids.size():
		r.add_error(&"ERR_RELATION", p + ".mission_ids", "ciclo ou missão inalcançável")
	if endings == 0 and String(epilogue_key).is_empty():
		r.add_error(&"ERR_RELATION", p + ".ending", "campanha sem final")
