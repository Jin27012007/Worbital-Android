class_name ContentCatalog
extends RefCounted
## Catálogo somente leitura, indexado por definition_id.

var manifest_id: StringName
var content_version: int = 0
var content_hash: String = ""
var _defs: Dictionary = {}  # StringName -> ContentDefinition
var _order: Array[StringName] = []


func load_manifest(path: String) -> ValidationResult:
	var result := ValidationResult.new()
	var manifest := load(path) as ContentManifest
	if manifest == null:
		result.add_error(&"ERR_MANIFEST_NOT_FOUND", path)
		return result
	var defs: Array[ContentDefinition] = []
	for def_path in manifest.definition_paths:
		var def := load(def_path) as ContentDefinition
		if def == null:
			result.add_error(&"ERR_DEFINITION_NOT_LOADABLE", def_path)
			continue
		defs.append(def)
	if not result.is_valid():
		return result
	return build(manifest.manifest_id, manifest.content_version, defs)


## Constrói o catálogo a partir de definições já carregadas (também usado por testes).
func build(p_manifest_id: StringName, p_version: int, defs: Array[ContentDefinition]) -> ValidationResult:
	var result := ValidationResult.new()
	_defs.clear()
	_order.clear()
	manifest_id = p_manifest_id
	content_version = p_version
	for def in defs:
		if _defs.has(def.definition_id):
			result.add_error(&"ERR_DUPLICATE_ID", String(def.definition_id))
			continue
		_defs[def.definition_id] = def
		_order.append(def.definition_id)
	for id in _order:
		(_defs[id] as ContentDefinition).validate_definition(result, self)
	var hash_input := []
	for id in _order:
		hash_input.append((_defs[id] as ContentDefinition).to_canonical_dict())
	content_hash = CanonicalJson.sha256_text(CanonicalJson.stringify({
		"manifest_id": String(manifest_id), "version": content_version, "definitions": hash_input}))
	return result


func has_definition(id: StringName) -> bool:
	return _defs.has(id)


func has_definition_of(id: StringName, script_type: Script) -> bool:
	if not _defs.has(id):
		return false
	return is_instance_of(_defs[id], script_type)


func get_definition(id: StringName) -> ContentDefinition:
	return _defs.get(id) as ContentDefinition


func ids_of(script_type: Script) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in _order:
		if is_instance_of(_defs[id], script_type):
			out.append(id)
	return out


func star(id: StringName) -> StarDefinition:
	return _defs.get(id) as StarDefinition


func planet(id: StringName) -> PlanetDefinition:
	return _defs.get(id) as PlanetDefinition


func weapon(id: StringName) -> WeaponDefinition:
	return _defs.get(id) as WeaponDefinition


func structure(id: StringName) -> StructureDefinition:
	return _defs.get(id) as StructureDefinition


func technology(id: StringName) -> TechnologyDefinition:
	return _defs.get(id) as TechnologyDefinition


func scenario(id: StringName) -> ScenarioDefinition:
	return _defs.get(id) as ScenarioDefinition


func ai_profile(id: StringName) -> AIProfileDefinition:
	return _defs.get(id) as AIProfileDefinition


func faction(id: StringName) -> FactionArchetype:
	return _defs.get(id) as FactionArchetype


func dynamic_event(id: StringName) -> DynamicEventDefinition:
	return _defs.get(id) as DynamicEventDefinition


func minor_body(id: StringName) -> MinorBodyDefinition:
	return _defs.get(id) as MinorBodyDefinition


func ammo(id: StringName) -> AmmoDefinition:
	return _defs.get(id) as AmmoDefinition


func ship(id: StringName) -> ShipDefinition:
	return _defs.get(id) as ShipDefinition


func objective(id: StringName) -> ObjectiveDefinition:
	return _defs.get(id) as ObjectiveDefinition


func mode(id: StringName) -> MatchModeDefinition:
	return _defs.get(id) as MatchModeDefinition


func mission(id: StringName) -> MissionDefinition:
	return _defs.get(id) as MissionDefinition


func campaign(id: StringName) -> CampaignDefinition:
	return _defs.get(id) as CampaignDefinition


func archetype_ids() -> Array[StringName]:
	return ids_of(FactionArchetype)
