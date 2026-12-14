class_name ContentDefinition
extends Resource
## Base de toda definição de conteúdo. Imutável durante a partida:
## nenhum estado de instância (dano, saldo, progresso) é gravado aqui.

@export var definition_id: StringName
@export var schema_version: int = 1
@export var name_key: StringName
@export var description_key: StringName
@export var tags: PackedStringArray = PackedStringArray()


## Namespace obrigatório do definition_id (ex.: "star"). Sobrescrito pelas subclasses.
func expected_namespace() -> String:
	return ""


func validate_definition(result: ValidationResult, catalog: ContentCatalog) -> void:
	var p := String(definition_id)
	if not result.check_id(definition_id, p + ".definition_id"):
		return
	var ns := expected_namespace()
	if not ns.is_empty() and not p.begins_with(ns + "."):
		result.add_error(&"ERR_BAD_NAMESPACE", p + ".definition_id", "esperado %s.*" % ns)
	if schema_version < 1:
		result.add_error(&"ERR_BAD_SCHEMA_VERSION", p + ".schema_version")
	if String(name_key).is_empty():
		result.add_error(&"ERR_MISSING_NAME_KEY", p + ".name_key")
	var seen := {}
	for t in tags:
		if seen.has(t):
			result.add_error(&"ERR_DUPLICATE_TAG", p + ".tags", t)
		seen[t] = true
	_validate_specific(result, catalog, p)


func _validate_specific(_result: ValidationResult, _catalog: ContentCatalog, _p: String) -> void:
	pass


## Propriedades de script armazenadas, em ordem estável, para hash de conteúdo.
func to_canonical_dict() -> Dictionary:
	var out := {}
	for prop in get_property_list():
		var usage: int = prop["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			var v: Variant = get(prop["name"])
			if v is Resource:
				out[prop["name"]] = (v as Resource).resource_path
			elif v is Array:
				var arr := []
				for item in v:
					if item is Resource and (item as Resource).has_method("to_canonical_dict"):
						arr.append(item.to_canonical_dict())
					else:
						arr.append(var_to_str(item))
				out[prop["name"]] = arr
			else:
				out[prop["name"]] = var_to_str(v)
	return out
